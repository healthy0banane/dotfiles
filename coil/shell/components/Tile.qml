import QtQuick
import qs.services

// Quick-toggle tile for the Hub.
Rectangle {
    id: root
    property string glyph: ""
    property string title: ""
    property string sub: ""
    property bool on: false
    signal clicked()
    signal rightClicked()

    implicitHeight: 58
    radius: Theme.radius
    color: on ? Qt.alpha(Theme.accent, 0.16) : (ma.containsMouse ? Theme.overlay : Theme.surface)
    border.width: 1
    border.color: on ? Qt.alpha(Theme.accent, 0.55) : Theme.border
    Behavior on color { ColorAnimation { duration: Theme.animFast } }

    Row {
        anchors.fill: parent
        anchors.margins: 10
        spacing: 10
        Rectangle {
            width: 36; height: 36; radius: 18
            anchors.verticalCenter: parent.verticalCenter
            color: root.on ? Theme.accent : Theme.overlay
            Txt {
                anchors.centerIn: parent
                text: root.glyph
                font.family: Theme.symbols
                font.pixelSize: 16
                color: root.on ? Theme.base : Theme.text
            }
        }
        Column {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 56
            Txt { text: root.title; font.bold: true; width: parent.width }
            Txt { text: root.sub; color: Theme.subtext; font.pixelSize: 11; width: parent.width; visible: text !== "" }
        }
    }
    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: (m) => m.button === Qt.RightButton ? root.rightClicked() : root.clicked()
    }
}
