import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

PanelWindow {
    id: root
    screen: Hypr.focusedScreen
    visible: Notifs.popups.length > 0
    anchors { top: true; right: true }
    margins { top: Theme.barHeight + 6; right: 10 }
    implicitWidth: 380
    implicitHeight: Math.max(1, col.implicitHeight)
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "coil-notifications"

    Column {
        id: col
        width: parent.width
        spacing: 8

        Repeater {
            model: Notifs.popups
            delegate: NotifCard {
                id: card
                required property var modelData
                notif: modelData
                width: col.width
                onClosed: Notifs.hidePopup(modelData)

                // slide in
                x: 0
                opacity: 0
                Component.onCompleted: opacity = 1
                Behavior on opacity { NumberAnimation { duration: Theme.anim } }

                Timer {
                    running: !card.critical
                    // expireTimeout is in seconds; clamp so popups never linger
                    interval: card.modelData.expireTimeout > 0 ? Math.min(card.modelData.expireTimeout * 1000, 30000) : 6000
                    onTriggered: Notifs.hidePopup(card.modelData)
                }
                Connections {
                    target: card.modelData
                    function onClosed() { Notifs.hidePopup(card.modelData); }
                }
                MouseArea {
                    anchors.fill: parent
                    z: -1
                    acceptedButtons: Qt.MiddleButton | Qt.RightButton
                    onClicked: Notifs.hidePopup(card.modelData)
                }
            }
        }
    }
}
