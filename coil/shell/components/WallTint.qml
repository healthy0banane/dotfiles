import QtQuick
import qs.services

// Colours a black-and-white wallpaper with the playing song (Theme.wallTint).
// Use as `layer.effect`, or give it a `source` texture.
ShaderEffect {
    property var source
    property real amount: Theme.wallTint
    property color dark: Theme.tintDark
    property color mid: Theme.tintMid
    property color light: Theme.tintLight
    fragmentShader: Qt.resolvedUrl("../shaders/tint.frag.qsb")
}
