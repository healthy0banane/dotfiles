import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.components

// Steam deals worth buying, free games, patch notes of your games (SUPER+SHIFT+G).
Overlay {
    id: root
    panel: "deals"
    cardWidth: Math.min(1500, (screen ? screen.width : 1600) * 0.76)
    cardHeight: Math.min(980, (screen ? screen.height : 1000) * 0.86)
    dim: 0.5

    property string filter: "all"            // all | lowest | cheap | top
    property string query: ""
    readonly property var shown_: {
        let d = Deals.deals;
        if (filter === "lowest") d = d.filter(x => x.lowest);
        else if (filter === "cheap") d = d.filter(x => x.price < 5);
        else if (filter === "top") d = d.filter(x => x.rating >= 95);
        if (query) d = d.filter(x => x.title.toLowerCase().includes(query.toLowerCase()));
        return d;
    }
    onShownChanged: if (shown) {
        if (!Deals.deals.length) Deals.refresh(false);
        if (!Deals.free.length && !Deals.patches.length) Deals.refreshNews(false);
        search.text = ""; search.forceActiveFocus();
    } else Deals.tab = "deals"
    readonly property bool onDeals: Deals.tab === "deals"
    function until(iso) {
        if (!iso) return "";
        const d = new Date(iso);
        return Qt.formatDateTime(d, "ddd d MMM, HH:mm");
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 22
        spacing: 14

        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Repeater {
                model: [["deals", "Deals"], ["free", "Free games" + (Deals.freeNow.length ? " · " + Deals.freeNow.length : "")], ["patches", "Patch notes"]]
                Rectangle {
                    required property var modelData
                    readonly property bool on: Deals.tab === modelData[0]
                    implicitWidth: tl.implicitWidth + 26; implicitHeight: 36; radius: 18
                    color: on ? Qt.alpha(Theme.accent, 0.2) : tma.containsMouse ? Theme.surface : "transparent"
                    border.color: on ? Theme.accent : Theme.border
                    Txt { id: tl; anchors.centerIn: parent; text: modelData[1]; font.pixelSize: 14; font.bold: parent.on }
                    MouseArea { id: tma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Deals.tab = modelData[0] }
                }
            }
            Item { width: 8 }
            Column {
                visible: root.onDeals
                Txt { text: "Steam deals worth it"; font.pixelSize: 18; font.bold: true }
                Txt {
                    text: Deals.deals.length + " games · loved on Steam (85 %+) · 50 %+ off, or 33 %+ at the lowest price ever"
                        + (Deals.fetched ? " · updated " + Qt.formatTime(new Date(Deals.fetched * 1000), "HH:mm") : "")
                    color: Theme.muted; font.pixelSize: 12
                }
            }
            Item { Layout.fillWidth: true }
            Rectangle {
                visible: root.onDeals
                Layout.preferredWidth: 240; Layout.preferredHeight: 34
                radius: 17; color: Theme.surface
                border.color: search.activeFocus ? Theme.accent : Theme.border
                TextInput {
                    id: search
                    anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14
                    verticalAlignment: TextInput.AlignVCenter
                    color: Theme.text; font.family: Theme.font; font.pixelSize: 13; selectionColor: Theme.accent; clip: true
                    onTextChanged: root.query = text
                    Txt { visible: !search.text; anchors.verticalCenter: parent.verticalCenter; text: "search…"; color: Theme.muted; font.pixelSize: 13 }
                }
            }
            Repeater {
                model: root.onDeals ? [["all", "all"], ["lowest", "lowest ever"], ["cheap", "under 5 €"], ["top", "95 %+ rated"]] : []
                Chip {
                    required property var modelData
                    label: modelData[1]
                    active: root.filter === modelData[0]
                    tint: active ? Theme.accent : Theme.subtext
                    onClicked: root.filter = modelData[0]
                }
            }
            Chip { label: Deals.loading ? "…" : "↻"; onClicked: root.onDeals ? Deals.refresh(true) : Deals.refreshNews(true) }
        }

        GridView {
            id: grid
            visible: root.onDeals
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            model: root.shown_
            readonly property int cols: Math.max(2, Math.floor(width / 280))
            cellWidth: width / cols
            cellHeight: (cellWidth - 12) * 215 / 460 + 92
            boundsBehavior: Flickable.StopAtBounds
            Txt {
                anchors.centerIn: parent
                visible: !root.shown_.length
                color: Theme.muted
                text: Deals.loading ? "Looking through the Steam sales… (takes ~20 s)" : Deals.error ? "⚠ " + Deals.error : "Nothing here with this filter"
            }
            delegate: Item {
                id: cell
                required property var modelData
                width: grid.cellWidth
                height: grid.cellHeight
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 6
                    radius: Theme.radius + 2
                    color: ma.containsMouse ? Theme.surface : Theme.mantle
                    border.color: ma.containsMouse ? Theme.accent : Theme.border
                    opacity: cell.modelData.owned ? 0.55 : 1
                    clip: true
                    Image {
                        id: img
                        width: parent.width
                        height: width * 215 / 460
                        source: cell.modelData.image
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        sourceSize.width: 460
                    }
                    Rectangle {                               // the discount
                        anchors.top: parent.top; anchors.right: parent.right; anchors.margins: 8
                        width: off.implicitWidth + 14; height: 24; radius: 6
                        color: Theme.ok
                        Txt { id: off; anchors.centerIn: parent; text: "−" + cell.modelData.off + "%"; color: Theme.base; font.bold: true; font.pixelSize: 13 }
                    }
                    Column {
                        anchors.top: img.bottom
                        anchors.left: parent.left; anchors.right: parent.right
                        anchors.margins: 10
                        spacing: 4
                        Txt { text: cell.modelData.title; font.pixelSize: 14; font.bold: true; width: parent.width; elide: Text.ElideRight }
                        Row {
                            spacing: 8
                            Txt { text: Deals.euro(cell.modelData.price); font.pixelSize: 15; font.bold: true; color: Theme.ok }
                            Txt { text: Deals.euro(cell.modelData.normal); font.pixelSize: 12; font.strikeout: true; color: Theme.muted; anchors.baseline: parent.children[0].baseline }
                            Txt { visible: cell.modelData.lowest; text: "★ lowest ever"; font.pixelSize: 11; color: Theme.warn; anchors.baseline: parent.children[0].baseline }
                        }
                        Txt {
                            text: cell.modelData.rating + "% of " + (cell.modelData.reviews >= 1000 ? Math.round(cell.modelData.reviews / 1000) + "k" : cell.modelData.reviews)
                                + " reviews" + (cell.modelData.metacritic ? " · metacritic " + cell.modelData.metacritic : "")
                                + (cell.modelData.owned ? " · you own it" : "")
                            color: Theme.subtext; font.pixelSize: 11; width: parent.width; elide: Text.ElideRight
                        }
                    }
                    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Deals.open(cell.modelData) }
                }
            }
        }
        // ── free to keep ─────────────────────────────────
        GridView {
            id: freeGrid
            visible: Deals.tab === "free"
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            model: Deals.free
            readonly property int cols: Math.max(2, Math.floor(width / 340))
            cellWidth: width / cols
            cellHeight: (cellWidth - 12) * 9 / 16 + 84
            boundsBehavior: Flickable.StopAtBounds
            Txt { anchors.centerIn: parent; visible: !Deals.free.length; color: Theme.muted; text: "No games are free to keep right now" }
            delegate: Item {
                id: fc
                required property var modelData
                width: freeGrid.cellWidth; height: freeGrid.cellHeight
                Rectangle {
                    anchors.fill: parent; anchors.margins: 6
                    radius: Theme.radius + 2; clip: true
                    color: fma.containsMouse ? Theme.surface : Theme.mantle
                    border.color: fma.containsMouse ? Theme.accent : Theme.border
                    opacity: fc.modelData.when === "now" ? 1 : 0.6
                    Image {
                        id: fimg
                        width: parent.width; height: width * 9 / 16
                        source: fc.modelData.image || ""
                        fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize.width: 560
                    }
                    Rectangle {
                        anchors.top: parent.top; anchors.left: parent.left; anchors.margins: 8
                        width: fb.implicitWidth + 14; height: 24; radius: 6
                        color: fc.modelData.when === "now" ? Theme.ok : Theme.overlay
                        Txt { id: fb; anchors.centerIn: parent; font.bold: true; font.pixelSize: 12
                              text: (fc.modelData.when === "now" ? "FREE · " : "SOON · ") + fc.modelData.store
                              color: fc.modelData.when === "now" ? Theme.base : Theme.text }
                    }
                    Column {
                        anchors.top: fimg.bottom; anchors.left: parent.left; anchors.right: parent.right; anchors.margins: 10
                        spacing: 4
                        Txt { text: fc.modelData.title; font.pixelSize: 14; font.bold: true; width: parent.width; elide: Text.ElideRight }
                        Txt {
                            width: parent.width; elide: Text.ElideRight; color: Theme.subtext; font.pixelSize: 11
                            text: (fc.modelData.when === "now" ? (fc.modelData.until ? "free until " + root.until(fc.modelData.until) : "free right now")
                                                               : "free from " + root.until(fc.modelData.from))
                                + (fc.modelData.worth ? "  ·  worth " + Deals.euro(fc.modelData.worth) : "")
                        }
                    }
                    MouseArea { id: fma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Deals.openUrl(fc.modelData.url) }
                }
            }
        }

        // ── patch notes of the games you play ────────────
        ListView {
            visible: Deals.tab === "patches"
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 12
            model: Deals.patches
            boundsBehavior: Flickable.StopAtBounds
            Txt { anchors.centerIn: parent; visible: !Deals.patches.length; color: Theme.muted
                  text: "No updates in the last 30 days for the Steam games you've played this month" }
            delegate: Rectangle {
                id: pc
                required property var modelData
                width: ListView.view.width
                height: pcol.implicitHeight + 28
                radius: Theme.radius + 2
                color: Theme.mantle
                border.color: Theme.border
                Row {
                    x: 14; y: 14
                    spacing: 16
                    Image {
                        width: 184; height: 86
                        source: "https://shared.fastly.steamstatic.com/store_item_assets/steam/apps/" + pc.modelData.appid + "/header.jpg"
                        fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize.width: 368
                    }
                    Column {
                        id: pcol
                        width: pc.width - 184 - 16 - 28
                        spacing: 6
                        RowLayout {
                            width: parent.width
                            Txt { text: pc.modelData.game + "  ·  " + pc.modelData.title; font.pixelSize: 15; font.bold: true; Layout.fillWidth: true; elide: Text.ElideRight }
                            Txt { text: Qt.formatDate(new Date(pc.modelData.date * 1000), "d MMM"); color: Theme.muted; font.pixelSize: 12 }
                        }
                        Txt { text: pc.modelData.headline; color: Theme.accent; font.pixelSize: 13; width: parent.width; wrapMode: Text.WordWrap }
                        Repeater {
                            model: pc.modelData.points
                            Txt { required property string modelData; text: "•  " + modelData; font.pixelSize: 12; color: Theme.subtext; width: pcol.width; wrapMode: Text.WordWrap }
                        }
                        Txt {
                            text: "full patch notes →"; color: Theme.accent; font.pixelSize: 11
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Deals.openUrl(pc.modelData.url) }
                        }
                    }
                }
            }
        }

        Txt {
            text: root.onDeals ? "click a game to open it in the Steam store · data: CheapShark + Steam (prices for Austria)"
                : Deals.tab === "free" ? "click to open the store page and claim it · Epic + CheapShark giveaways · a notification when a new one is free"
                : "Steam updates of the games you played this month, summed up by Claude · a notification for new ones"
            color: Theme.muted; font.pixelSize: 11
        }
    }
}
