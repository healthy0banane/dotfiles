import QtQuick
import qs.services

// A small keyboard key for the shortcut list. Modifiers are drawn quieter
// than the key they modify; `lit` glows it in `tint`.
Item {
    id: root
    property string label: ""
    property color tint: Theme.accent
    property bool lit: false

    readonly property bool isMod: ["SUPER", "CTRL", "ALT", "SHIFT"].includes(label)
    readonly property string shown: ({ SUPER: "◆ Super", CTRL: "Ctrl", ALT: "Alt", SHIFT: "Shift" })[label] ?? label
    implicitWidth: Math.max(24, t.implicitWidth + 14)
    implicitHeight: 24

    Rectangle {
        anchors.fill: parent
        radius: 7
        color: root.lit ? Qt.alpha(root.tint, root.isMod ? 0.16 : 0.26)
                        : root.isMod ? "transparent" : Theme.surface
        border.width: 1
        border.color: root.lit ? Qt.alpha(root.tint, 0.8) : root.isMod ? Theme.border : Theme.overlay
        Behavior on color { ColorAnimation { duration: Theme.animFast } }
        Behavior on border.color { ColorAnimation { duration: Theme.animFast } }

        // key "lip" along the bottom
        Rectangle {
            visible: !root.isMod
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 1 }
            height: 2
            radius: 1
            color: root.lit ? Qt.alpha(root.tint, 0.6) : Qt.alpha(Theme.text, 0.06)
        }
    }
    Txt {
        id: t
        anchors.centerIn: parent
        anchors.verticalCenterOffset: root.isMod ? 0 : -1
        text: root.shown
        font.pixelSize: root.isMod ? 10 : 12
        font.bold: !root.isMod
        color: root.lit ? root.tint : root.isMod ? Theme.subtext : Theme.text
        Behavior on color { ColorAnimation { duration: Theme.animFast } }
    }
}
