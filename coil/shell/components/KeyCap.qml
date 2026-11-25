import QtQuick
import qs.services

// A 3D-ish keyboard key.
Item {
    id: root
    property string label: ""
    property color tint: Theme.accent
    property bool lit: false

    readonly property bool isMod: ["SUPER", "CTRL", "ALT", "SHIFT"].includes(label)
    implicitWidth: Math.max(26, t.implicitWidth + 14)
    implicitHeight: 26

    // key "depth"
    Rectangle {
        anchors.fill: parent
        anchors.topMargin: 3
        radius: 6
        color: root.lit ? Qt.darker(root.tint, 2.2) : Theme.base
    }
    // key face
    Rectangle {
        anchors.fill: parent
        anchors.bottomMargin: 3
        radius: 6
        color: root.lit ? Qt.alpha(root.tint, 0.22) : Theme.overlay
        border.width: 1
        border.color: root.lit ? root.tint : Theme.border
        Behavior on color { ColorAnimation { duration: Theme.animFast } }

        Txt {
            id: t
            anchors.centerIn: parent
            text: root.label === "SUPER" ? "◆ SUPER" : root.label
            font.pixelSize: root.isMod ? 10 : 12
            font.bold: true
            color: root.lit ? root.tint : (root.isMod ? Theme.subtext : Theme.text)
        }
    }
}
