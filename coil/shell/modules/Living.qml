import QtQuick
import qs.services

// Grain and drifting dust over black-and-white wallpapers (Fx.living),
// drawn on the GPU at 30 fps.
ShaderEffect {
    id: fx
    anchors.fill: parent
    readonly property bool want: Fx.living && Theme.wallColors.length > 0 && !Theme.wallColorful
    property real strength: want ? 1 : 0
    Behavior on strength { NumberAnimation { duration: 1500 } }
    visible: strength > 0.01

    property real time: 0
    property size res: Qt.size(width, height)
    property color tint: Theme.accent
    Timer {
        interval: 33
        repeat: true
        running: fx.visible
        onTriggered: fx.time += 0.033
    }
    fragmentShader: Qt.resolvedUrl("../shaders/living.frag.qsb")
}
