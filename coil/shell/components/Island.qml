import QtQuick
import qs.services

// A rounded "scale" — the bar is made of these, threaded on a spine.
Rectangle {
    id: root
    default property alias content: row.data
    property alias spacing: row.spacing
    property int padding: 14

    implicitWidth: row.implicitWidth + padding * 2
    implicitHeight: Theme.barHeight - 8
    radius: height / 2
    color: Theme.glass
    border.width: 1
    border.color: Theme.border

    Behavior on implicitWidth { NumberAnimation { duration: Theme.anim; easing.type: Easing.OutCubic } }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 10
    }
}
