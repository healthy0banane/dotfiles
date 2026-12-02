import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.services
import qs.components

// Workspaces drawn as coil segments: the active one stretches into a
// jade "head", occupied ones are filled scales, empty ones are rings.
Item {
    id: root
    property var screen
    property int count: 8

    readonly property var monitor: Hyprland.monitorFor(screen)
    readonly property int active: monitor && monitor.activeWorkspace ? monitor.activeWorkspace.id : 1

    implicitWidth: row.implicitWidth
    implicitHeight: 32

    function occupied(id) {
        for (const ws of Hyprland.workspaces.values)
            if (ws.id === id) return (ws.toplevels ? ws.toplevels.values.length > 0 : true);
        return false;
    }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 7

        Repeater {
            model: root.count
            delegate: Rectangle {
                id: seg
                required property int index
                readonly property int wsId: index + 1
                readonly property bool isActive: root.active === wsId
                readonly property bool isOcc: root.occupied(wsId)

                anchors.verticalCenter: parent.verticalCenter
                width: isActive ? 42 : 16
                height: 16
                radius: 8
                color: isActive ? Theme.accent : isOcc ? Theme.subtext : "transparent"
                border.width: isActive || isOcc ? 0 : 1.5
                border.color: Theme.muted
                Behavior on width { NumberAnimation { duration: Theme.anim; easing.type: Easing.OutBack } }
                Behavior on color { ColorAnimation { duration: Theme.animSlow } }

                // bounce with the music (Fx.bounce): the head hops on the kick,
                // the other dots each follow their own slice of the spectrum
                readonly property real level: !Fx.bounce || !Fx.bars.length ? 0
                    : isActive ? Fx.kick : (Fx.bars[(index * 5 + 2) % Fx.count] ?? 0)
                scale: 1 + level * (isActive ? 0.14 : 0.3)
                transform: Translate { y: -seg.level * (seg.isActive ? 3 : 2) }

                // fang / eye on the head
                Rectangle {
                    visible: seg.isActive
                    width: 6; height: 6; radius: 3
                    color: Theme.base
                    anchors.right: parent.right
                    anchors.rightMargin: 7
                    anchors.verticalCenter: parent.verticalCenter
                }

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -3
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Hypr.gotoWs(seg.wsId)
                }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        onWheel: (w) => Hypr.relWs(w.angleDelta.y > 0 ? -1 : 1)
    }
}
