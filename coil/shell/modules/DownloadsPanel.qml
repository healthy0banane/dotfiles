import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.components

// Downloads (SUPER+D): what the sorter did (with undo), the folders, and old
// files to clean up. Nothing is deleted: "Move to Trash" is recoverable.
Overlay {
    id: root
    panel: "downloads"
    cardWidth: 780
    cardHeight: Math.min(720, (screen ? screen.height : 1000) * 0.8)

    property var picked: ({})                     // path → true
    readonly property var pickedPaths: Object.keys(picked).filter(p => picked[p])
    readonly property real pickedBytes: Downloads.old.filter(f => picked[f.path]).reduce((s, f) => s + f.size, 0)
    readonly property var glyphs: ({ Images: "▧", Videos: "▶", Audio: "♪", Documents: "▤", Archives: "▣",
                                     Programs: "⚙", Code: "⌘", Fonts: "A", Torrents: "⇅", Other: "•" })

    onShownChanged: { Downloads.watching = shown; if (shown) { picked = {}; Downloads.refresh(); } }

    component Btn: Rectangle {
        id: b
        property string text: ""
        property color tint: Theme.text
        property bool primary: false
        signal clicked()
        implicitWidth: bt.implicitWidth + 24
        implicitHeight: 30
        radius: 15
        opacity: enabled ? 1 : 0.4
        color: primary ? (bma.containsMouse ? Qt.lighter(tint, 1.1) : tint) : (bma.containsMouse ? Theme.overlay : Theme.surface)
        border.color: primary ? "transparent" : Theme.border
        Txt { id: bt; anchors.centerIn: parent; text: b.text; font.pixelSize: 12; font.bold: b.primary
              color: b.primary ? Theme.base : b.tint }
        MouseArea { id: bma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: b.clicked() }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 20
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Txt { text: "⇩"; font.family: Theme.symbols; font.pixelSize: 24; color: Theme.accent }
            Column {
                Layout.fillWidth: true
                Txt { text: "downloads"; font.pixelSize: 18; font.bold: true }
                Txt { text: (Downloads.status.dir || "").replace(Quickshell.env("HOME"), "~"); color: Theme.subtext; font.pixelSize: 11 }
            }
            Chip {
                label: (Downloads.status.auto ? "● " : "○ ") + "sort automatically"
                active: !!Downloads.status.auto
                tint: Downloads.status.auto ? Theme.accent : Theme.subtext
                onClicked: Downloads.setAuto(!Downloads.status.auto)
            }
            Btn { text: "Sort now"; onClicked: Downloads.sortNow() }
            Btn { text: "Open"; onClicked: { Panels.close(); Quickshell.execDetached(["xdg-open", Downloads.status.dir]); } }
        }

        // the service isn't running: sorting only happens with "Sort now"
        Rectangle {
            Layout.fillWidth: true
            visible: !Downloads.service && !!Downloads.status.auto
            implicitHeight: 40
            radius: 10
            color: Qt.alpha(Theme.warn, 0.12)
            border.color: Qt.alpha(Theme.warn, 0.5)
            RowLayout {
                anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 6
                Txt { text: "The sorter service isn't running, so nothing is sorted automatically."; color: Theme.warn; font.pixelSize: 12; Layout.fillWidth: true }
                Btn { text: "Start it"; primary: true; tint: Theme.warn; onClicked: Downloads.startService() }
            }
        }

        // folders
        Flow {
            Layout.fillWidth: true
            spacing: 8
            Repeater {
                model: Object.keys(Downloads.status.folders || {})
                delegate: Rectangle {
                    required property string modelData
                    width: fr.implicitWidth + 22; height: 32; radius: 16
                    color: fma.containsMouse ? Theme.overlay : Theme.surface
                    border.color: Theme.border
                    Row {
                        id: fr
                        anchors.centerIn: parent
                        spacing: 7
                        Txt { text: root.glyphs[parent.parent.modelData] || "•"; font.family: Theme.symbols; color: Theme.accent }
                        Txt { text: parent.parent.modelData; font.pixelSize: 12 }
                        Txt { text: String(Downloads.status.folders[parent.parent.modelData]); color: Theme.muted; font.pixelSize: 12 }
                    }
                    MouseArea { id: fma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: { Panels.close(); Quickshell.execDetached(["xdg-open", Downloads.status.dir + "/" + parent.modelData]); } }
                }
            }
            Txt {
                visible: (Downloads.status.loose || []).length > 0
                text: (Downloads.status.loose || []).length + " waiting to be sorted"
                color: Theme.subtext; font.pixelSize: 12; topPadding: 7
            }
        }

        // recently sorted
        Txt { text: "recently sorted"; font.bold: true; color: Theme.subtext; font.pixelSize: 12 }
        ListView {
            id: recentList
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(contentHeight, 230)
            clip: true
            model: Downloads.recent.slice(0, 30)
            boundsBehavior: Flickable.StopAtBounds
            delegate: Rectangle {
                id: rr
                required property var modelData
                width: recentList.width
                height: 32
                radius: 8
                color: rma.containsMouse ? Theme.surface : "transparent"
                HoverHandler { id: rma }
                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 4
                    spacing: 10
                    Txt { text: root.glyphs[rr.modelData.cat] || "•"; font.family: Theme.symbols; color: Theme.accent; Layout.preferredWidth: 16 }
                    Txt { text: rr.modelData.to.split("/").pop(); font.pixelSize: 12; Layout.fillWidth: true }
                    Txt { text: "→ " + rr.modelData.cat; color: Theme.subtext; font.pixelSize: 11 }
                    Txt { text: Downloads.ago(rr.modelData.time); color: Theme.muted; font.pixelSize: 11; Layout.preferredWidth: 80; horizontalAlignment: Text.AlignRight }
                    Chip { label: "undo"; tint: Theme.subtext; opacity: rma.hovered ? 1 : 0.3; onClicked: Downloads.undo(rr.modelData.to) }
                }
            }
            Txt { anchors.centerIn: parent; visible: !Downloads.recent.length; text: "nothing sorted yet"; color: Theme.muted }
        }

        // old files
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Txt { text: "not opened for"; font.bold: true; color: Theme.subtext; font.pixelSize: 12 }
            Repeater {
                model: [30, 90, 180, 365]
                Chip {
                    required property int modelData
                    label: modelData + " days"
                    active: Downloads.status.old_days === modelData
                    tint: active ? Theme.accent : Theme.subtext
                    onClicked: Downloads.setDays(modelData)
                }
            }
            Item { Layout.fillWidth: true }
            Txt { text: Downloads.old.length + " files · " + Downloads.size(Downloads.old.reduce((s, f) => s + f.size, 0))
                  color: Theme.muted; font.pixelSize: 11 }
        }
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 10
            color: Theme.mantle
            border.color: Theme.border
            clip: true
            ListView {
                id: oldList
                anchors.fill: parent; anchors.margins: 6
                model: Downloads.old
                boundsBehavior: Flickable.StopAtBounds
                delegate: Rectangle {
                    id: orow
                    required property var modelData
                    readonly property bool sel: !!root.picked[modelData.path]
                    width: oldList.width
                    height: 32
                    radius: 8
                    color: sel ? Qt.alpha(Theme.danger, 0.12) : oma.containsMouse ? Theme.surface : "transparent"
                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 10
                        spacing: 10
                        Rectangle {
                            width: 16; height: 16; radius: 4
                            color: orow.sel ? Theme.danger : "transparent"
                            border.color: orow.sel ? Theme.danger : Theme.muted
                            Txt { anchors.centerIn: parent; visible: orow.sel; text: "✓"; color: Theme.base; font.pixelSize: 11 }
                        }
                        Txt { text: orow.modelData.name; font.pixelSize: 12; Layout.fillWidth: true }
                        Txt { text: orow.modelData.cat; color: Theme.muted; font.pixelSize: 11 }
                        Txt { text: orow.modelData.days + " d"; color: Theme.subtext; font.pixelSize: 11; Layout.preferredWidth: 50; horizontalAlignment: Text.AlignRight }
                        Txt { text: Downloads.size(orow.modelData.size); font.pixelSize: 12; Layout.preferredWidth: 70; horizontalAlignment: Text.AlignRight }
                    }
                    MouseArea {
                        id: oma
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { const p = Object.assign({}, root.picked); p[orow.modelData.path] = !orow.sel; root.picked = p; }
                    }
                }
                Txt { anchors.centerIn: parent; visible: !Downloads.old.length
                      text: "✓ nothing old — every download was used in the last " + (Downloads.status.old_days || 30) + " days"
                      color: Theme.ok }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Btn { text: root.pickedPaths.length === Downloads.old.length && Downloads.old.length ? "Select none" : "Select all"
                  enabled: Downloads.old.length > 0
                  onClicked: {
                      const all = root.pickedPaths.length !== Downloads.old.length;
                      const p = {};
                      if (all) for (const f of Downloads.old) p[f.path] = true;
                      root.picked = p;
                  } }
            Item { Layout.fillWidth: true }
            Txt { text: "the Trash keeps them until you empty it"; color: Theme.muted; font.pixelSize: 10 }
            Btn {
                text: "Move " + root.pickedPaths.length + " to Trash" + (root.pickedPaths.length ? " (" + Downloads.size(root.pickedBytes) + ")" : "")
                primary: true; tint: Theme.danger
                enabled: root.pickedPaths.length > 0
                onClicked: { Downloads.trash(root.pickedPaths); root.picked = {}; }
            }
        }
    }
}
