import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.services
import qs.components
import Quickshell.Widgets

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
                    hoverEnabled: true
                    onClicked: { root.hoverItem = null; Hypr.gotoWs(seg.wsId); }
                    onEntered: { root.hoverWs = seg.wsId; root.hoverItem = seg; showTimer.restart(); hideTimer.stop(); }
                    onExited: hideTimer.restart()
                }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        onWheel: (w) => Hypr.relWs(w.angleDelta.y > 0 ? -1 : 1)
    }

    // ── hover a dot: preview of that workspace ────────────
    property int hoverWs: 0
    property var hoverItem: null
    property bool previewOn: false
    Timer { id: showTimer; interval: 280; onTriggered: { Hyprland.refreshToplevels(); root.previewOn = root.hoverItem !== null; } }
    Timer { id: hideTimer; interval: 160; onTriggered: { root.previewOn = false; root.hoverItem = null; showTimer.stop(); } }

    readonly property var hoverWorkspace: Hyprland.workspaces.values.find(w => w.id === hoverWs) ?? null
    readonly property var mon: hoverWorkspace && hoverWorkspace.monitor ? hoverWorkspace.monitor : root.monitor

    PopupWindow {
        id: pop
        visible: root.previewOn && root.hoverItem !== null
        anchor.item: root.hoverItem
        anchor.edges: Edges.Bottom
        anchor.gravity: Edges.Bottom
        anchor.rect.y: 14
        color: "transparent"
        implicitWidth: 360
        implicitHeight: shot.height + 44

        Rectangle {
            anchors.fill: parent
            radius: 16
            color: Theme.base
            border.color: Qt.alpha(Theme.accent, 0.35)
            opacity: pop.visible ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.animFast } }

            Txt {
                x: 14; y: 9
                text: "Workspace " + root.hoverWs + (root.hoverWs === root.active ? "  · here" : "")
                font.pixelSize: 12
                font.bold: true
                color: Theme.accent
            }
            Txt {
                anchors.right: parent.right; anchors.rightMargin: 14
                y: 9
                text: wins.count + (wins.count === 1 ? " window" : " windows")
                font.pixelSize: 11
                color: Theme.subtext
            }

            // the monitor in miniature: wallpaper + every window where it sits
            ClippingRectangle {
                id: shot
                x: 10; y: 32
                width: parent.width - 20
                readonly property real mw: root.mon ? root.mon.width / (root.mon.scale || 1) : 1920
                readonly property real mh: root.mon ? root.mon.height / (root.mon.scale || 1) : 1080
                readonly property real k: width / mw
                height: mh * k
                radius: 10
                color: Theme.mantle

                Image {
                    anchors.fill: parent
                    source: Walls.current ? "file://" + Walls.current : ""
                    fillMode: Image.PreserveAspectCrop
                    sourceSize: Qt.size(400, 240)
                    opacity: 0.55
                }
                Repeater {
                    id: wins
                    model: root.hoverWorkspace && root.previewOn ? root.hoverWorkspace.toplevels.values : []
                    delegate: Rectangle {
                        id: w
                        required property var modelData
                        readonly property var ipc: modelData.lastIpcObject || {}
                        x: ((ipc.at ? ipc.at[0] : 0) - (root.mon ? root.mon.x : 0)) * shot.k
                        y: ((ipc.at ? ipc.at[1] : 0) - (root.mon ? root.mon.y : 0)) * shot.k
                        width: (ipc.size ? ipc.size[0] : 100) * shot.k
                        height: (ipc.size ? ipc.size[1] : 100) * shot.k
                        radius: 4
                        color: Theme.surface
                        border.color: Hyprland.activeToplevel === modelData ? Theme.accent : Qt.alpha(Theme.text, 0.25)
                        clip: true
                        WindowThumb {
                            anchors.fill: parent
                            anchors.margins: 1
                            toplevel: w.modelData
                        }
                    }
                }
                Txt {
                    anchors.centerIn: parent
                    visible: wins.count === 0
                    text: "empty"
                    color: Theme.subtext
                    font.pixelSize: 12
                }
            }
        }
    }
}
