import QtQuick
import qs.services

// Small clickable glyph + optional label used inside islands.
Item {
    id: root
    property string glyph: ""
    property string label: ""
    property color tint: Theme.text
    property bool active: false
    signal clicked(var mouse)
    signal wheel(int delta)

    implicitWidth: r.implicitWidth + 16
    implicitHeight: 34

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: root.active ? Qt.alpha(Theme.accent, 0.18) : mouse.containsMouse ? Theme.overlay : "transparent"
        Behavior on color { ColorAnimation { duration: Theme.animFast } }
    }
    Row {
        id: r
        anchors.centerIn: parent
        spacing: 7
        Txt {
            visible: root.glyph !== ""
            text: root.glyph
            color: root.active ? Theme.accent : root.tint
            font.family: Theme.symbols
            font.pixelSize: 19
        }
        Txt {
            visible: root.label !== ""
            text: root.label
            color: root.tint
        }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor
        onClicked: (m) => root.clicked(m)
        onWheel: (w) => root.wheel(w.angleDelta.y)
    }
}
