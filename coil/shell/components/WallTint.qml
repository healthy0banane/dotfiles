import QtQuick
import qs.services

// Wallpaper grading (shaders/tint.frag): song colours on black-and-white
// wallpapers (Theme.wallTint) and the time-of-day grade (Daylight).
// Use as `layer.effect`, or give it a `source` texture.
ShaderEffect {
    property var source
    property real amount: Theme.wallTint
    property real dim: Daylight.dim
    property color dark: Theme.tintDark
    property color mid: Theme.tintMid
    property color light: Theme.tintLight
    property color grade: Daylight.grade
    fragmentShader: Qt.resolvedUrl("../shaders/tint.frag.qsb")
}
