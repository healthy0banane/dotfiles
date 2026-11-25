import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.components

// Volume OSD — a small vertical "fang" on the right edge.
PanelWindow {
    id: root
    screen: Hypr.focusedScreen
    anchors { right: true }
    margins { right: 14 }
    implicitWidth: 48
    implicitHeight: 220
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "coil-osd"
    mask: Region {}

    property bool shown: false
    property bool armed: false   // don't pop on startup
    visible: shown || anim.running

    Timer { interval: 1500; running: true; onTriggered: root.armed = true }
    Timer { id: hide; interval: 1400; onTriggered: root.shown = false }

    Connections {
        target: Audio
        function onChanged() {
            if (!root.armed || Panels.open === "hub") return;
            root.shown = true;
            hide.restart();
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: Theme.glass
        border.color: Theme.border
        opacity: root.shown ? 1 : 0
        Behavior on opacity { NumberAnimation { id: anim; duration: Theme.anim } }

        Rectangle {
            id: track
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: 16
            width: 8
            height: parent.height - 64
            radius: 4
            color: Theme.overlay
            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                radius: 4
                height: parent.height * Audio.volume
                color: Audio.muted ? Theme.muted : Theme.accent
                Behavior on height { NumberAnimation { duration: Theme.animFast } }
            }
        }
        Txt {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 14
            text: Audio.glyph()
            font.family: Theme.symbols
            font.pixelSize: 16
        }
    }
}
