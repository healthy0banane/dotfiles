import QtQuick
import qs.services

Item {
    id: root
    property real value: 0          // 0..1
    property string glyph: ""
    property color fill: Theme.accent
    signal moved(real v)
    signal glyphClicked()

    implicitHeight: 34
    implicitWidth: 260

    Rectangle {
        id: track
        anchors.fill: parent
        radius: height / 2
        color: Theme.surface
        border.color: Theme.border

        Rectangle {
            width: Math.max(height, parent.width * root.value)
            height: parent.height
            radius: height / 2
            color: root.fill
            opacity: 0.85
            Behavior on width { NumberAnimation { duration: Theme.animFast } }
        }
    }
    Txt {
        anchors.left: parent.left
        anchors.leftMargin: 11
        anchors.verticalCenter: parent.verticalCenter
        text: root.glyph
        font.family: Theme.symbols
        font.pixelSize: 15
        color: Theme.base
        MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: root.glyphClicked() }
    }
    Txt {
        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        text: Math.round(root.value * 100) + "%"
        color: Theme.subtext
    }
    MouseArea {
        anchors.fill: parent
        anchors.leftMargin: 34
        function apply(x) { root.moved(Math.max(0, Math.min(1, (x + 34) / root.width))); }
        onPressed: (m) => apply(m.x)
        onPositionChanged: (m) => { if (pressed) apply(m.x); }
        onWheel: (w) => root.moved(Math.max(0, Math.min(1, root.value + (w.angleDelta.y > 0 ? 0.05 : -0.05))))
    }
}
