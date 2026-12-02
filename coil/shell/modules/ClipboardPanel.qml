import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.services
import qs.components

// Clipboard history (SUPER+SHIFT+V): everything you copied, text and images.
//   type to search   ↑↓ pick   Enter copy it back (then Ctrl+V)   Del forget   Esc close
Overlay {
    id: root
    panel: "clips"
    cardWidth: 620
    cardHeight: Math.min(720, (screen ? screen.height : 900) - 160)
    dim: 0.4

    property string search: ""
    property int sel: 0
    readonly property var shown_: {
        const q = search.toLowerCase();
        return Clipboard.entries.filter(e => !q || (e.kind === "text" && e.text.toLowerCase().includes(q)) || (q === "image" && e.kind === "image"));
    }
    onShown_Changed: sel = Math.max(0, Math.min(sel, shown_.length - 1))

    onShownChanged: if (shown) {
        Clipboard.refresh();
        search = ""; field.text = ""; sel = 0;
        field.forceActiveFocus();
    }
    function pick(e) {
        if (!e) return;
        Clipboard.copy(e.file);
        Panels.close();
    }
    function ago(t) {
        const s = Math.max(0, Date.now() / 1000 - t);
        return s < 60 ? "now" : s < 3600 ? Math.floor(s / 60) + " min" : s < 86400 ? Math.floor(s / 3600) + " h" : Math.floor(s / 86400) + " d";
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 20
        spacing: 14

        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Txt { text: "⎘"; font.family: Theme.symbols; font.pixelSize: 20; color: Theme.accent }
            Txt { text: "Clipboard"; font.pixelSize: 18; font.bold: true }
            Txt { text: Clipboard.entries.length + " saved"; color: Theme.subtext; font.pixelSize: 12; Layout.alignment: Qt.AlignBottom; bottomPadding: 2 }
            Item { Layout.fillWidth: true }
            Rectangle {
                Layout.preferredHeight: 28; Layout.preferredWidth: clr.implicitWidth + 22
                radius: 14
                color: ch.hovered ? Qt.alpha(Theme.danger, 0.15) : "transparent"
                border.color: Qt.alpha(Theme.danger, 0.4)
                Txt { id: clr; anchors.centerIn: parent; text: "clear all"; font.pixelSize: 11; color: Theme.danger }
                HoverHandler { id: ch; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: Clipboard.clear() }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 40
            radius: 20
            color: Theme.surface
            border.color: field.activeFocus ? Qt.alpha(Theme.accent, 0.6) : Theme.border
            TextInput {
                id: field
                anchors.fill: parent
                anchors.leftMargin: 18; anchors.rightMargin: 18
                verticalAlignment: TextInput.AlignVCenter
                color: Theme.text
                font.family: Theme.font
                font.pixelSize: 14
                clip: true
                onTextEdited: root.search = text
                Keys.onDownPressed: { root.sel = Math.min(root.shown_.length - 1, root.sel + 1); list.positionViewAtIndex(root.sel, ListView.Contain); }
                Keys.onUpPressed: { root.sel = Math.max(0, root.sel - 1); list.positionViewAtIndex(root.sel, ListView.Contain); }
                Keys.onReturnPressed: root.pick(root.shown_[root.sel])
                Keys.onEnterPressed: root.pick(root.shown_[root.sel])
                Keys.onDeletePressed: if (root.shown_[root.sel]) Clipboard.remove(root.shown_[root.sel].file)
                Txt { visible: !field.text; text: "search… (\"image\" for pictures)"; color: Theme.muted; anchors.verticalCenter: parent.verticalCenter }
            }
        }

        ListView {
            id: list
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 6
            model: root.shown_
            boundsBehavior: Flickable.StopAtBounds
            delegate: Rectangle {
                id: item
                required property var modelData
                required property int index
                readonly property bool picked: root.sel === index
                width: list.width
                height: modelData.kind === "image" ? 120 : Math.min(84, body.implicitHeight + 26)
                radius: 12
                color: picked ? Qt.alpha(Theme.accent, 0.13) : ih.hovered ? Theme.surface : Qt.alpha(Theme.surface, 0.45)
                border.color: picked ? Qt.alpha(Theme.accent, 0.55) : "transparent"
                Behavior on color { ColorAnimation { duration: Theme.animFast } }

                Txt {
                    id: body
                    visible: item.modelData.kind === "text"
                    anchors.left: parent.left; anchors.leftMargin: 14
                    anchors.right: meta.left; anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    text: item.modelData.text.replace(/\s+/g, " ").trim()
                    wrapMode: Text.Wrap
                    maximumLineCount: 3
                    elide: Text.ElideRight
                    font.pixelSize: 13
                    color: item.picked ? Theme.text : Qt.tint(Theme.subtext, Qt.alpha(Theme.text, 0.5))
                }
                ClippingRectangle {
                    visible: item.modelData.kind === "image"
                    anchors.left: parent.left; anchors.leftMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(parent.width - 120, img.implicitWidth > 0 ? 100 * img.implicitWidth / img.implicitHeight : 160)
                    height: 100
                    radius: 8
                    color: Theme.mantle
                    Image {
                        id: img
                        anchors.fill: parent
                        source: item.modelData.kind === "image" ? "file://" + item.modelData.file : ""
                        fillMode: Image.PreserveAspectFit
                        sourceSize.height: 200
                        asynchronous: true
                    }
                }
                Column {
                    id: meta
                    anchors.right: parent.right; anchors.rightMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4
                    Txt { anchors.right: parent.right; text: root.ago(item.modelData.time); font.pixelSize: 11; color: Theme.muted }
                    Txt {
                        anchors.right: parent.right
                        text: item.modelData.kind === "image" ? "image" : item.modelData.text.length + " chars"
                        font.pixelSize: 10
                        color: Theme.muted
                    }
                }
                HoverHandler { id: ih; onHoveredChanged: if (hovered) root.sel = item.index }
                TapHandler { onTapped: root.pick(item.modelData) }
            }

            Txt {
                anchors.centerIn: parent
                visible: root.shown_.length === 0
                text: Clipboard.entries.length ? "nothing matches" : "copy something and it shows up here"
                color: Theme.subtext
            }
        }

        Txt {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: "Enter copies it back, then Ctrl+V · Del forgets one · password-manager copies are never saved"
            font.pixelSize: 11
            color: Theme.muted
        }
    }
}
