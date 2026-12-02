import QtQuick
import qs.services

// Audio bars rising from the bottom of the wallpaper, behind every window.
// Bass in the middle, mirrored out to the treble at the edges; coloured with
// the theme accent and faded out when the music stops (Fx.visualizer).
Item {
    id: viz
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.bottom: parent.bottom
    height: parent.height * 0.24

    readonly property bool live: Fx.visualizer && Fx.bars.length > 0
    opacity: live ? 1 : 0
    visible: opacity > 0
    Behavior on opacity { NumberAnimation { duration: 900; easing.type: Easing.InOutQuad } }

    // last frame stays up while fading out
    property var shown: []
    Connections {
        target: Fx
        function onBarsChanged() { if (Fx.bars.length) viz.shown = Fx.bars; }
    }

    // soft floor glow under the bars
    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: parent.height * 0.6
        gradient: Gradient {
            GradientStop { position: 0.0; color: "transparent" }
            GradientStop { position: 1.0; color: Qt.alpha(Theme.accent, 0.10 + Fx.bass * 0.12) }
        }
    }

    readonly property int n: Fx.count * 2
    readonly property real slot: width / n
    Repeater {
        model: viz.n
        Rectangle {
            required property int index
            readonly property int band: index < Fx.count ? Fx.count - 1 - index : index - Fx.count
            readonly property real v: Math.pow(viz.shown[band] ?? 0, 0.7)   // lift quiet parts a bit
            width: viz.slot * 0.62
            x: index * viz.slot + (viz.slot - width) / 2
            height: width + v * (viz.height - width)
            y: viz.height - height + width / 2          // round top, flat into the screen edge
            radius: width / 2
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.alpha(Theme.accent, 0.80) }
                GradientStop { position: 0.6; color: Qt.alpha(Theme.accent2, 0.35) }
                GradientStop { position: 1.0; color: Qt.alpha(Theme.accent2, 0.05) }
            }
        }
    }
}
