import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.components

// Steam deals worth buying (SUPER+SHIFT+G).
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
    onShownChanged: if (shown) { if (!Deals.deals.length) Deals.refresh(false); search.text = ""; search.forceActiveFocus(); }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 22
        spacing: 14

        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Column {
                Txt { text: "Steam deals worth it"; font.pixelSize: 24; font.bold: true }
                Txt {
                    text: Deals.deals.length + " games · loved on Steam (85 %+) · 50 %+ off, or 33 %+ at the lowest price ever"
                        + (Deals.fetched ? " · updated " + Qt.formatTime(new Date(Deals.fetched * 1000), "HH:mm") : "")
                    color: Theme.muted; font.pixelSize: 12
                }
            }
            Item { Layout.fillWidth: true }
            Rectangle {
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
                model: [["all", "all"], ["lowest", "lowest ever"], ["cheap", "under 5 €"], ["top", "95 %+ rated"]]
                Chip {
                    required property var modelData
                    label: modelData[1]
                    active: root.filter === modelData[0]
                    tint: active ? Theme.accent : Theme.subtext
                    onClicked: root.filter = modelData[0]
                }
            }
            Chip { label: Deals.loading ? "…" : "↻"; onClicked: Deals.refresh(true) }
        }

        GridView {
            id: grid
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
        Txt { text: "click a game to open it in the Steam store · data: CheapShark + Steam (prices for Austria)"; color: Theme.muted; font.pixelSize: 11 }
    }
}
