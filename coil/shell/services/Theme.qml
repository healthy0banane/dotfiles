pragma Singleton
import QtQuick
import Quickshell

// Monochrome palette — black, greys and white.
Singleton {
    readonly property color base:      "#0a0a0a"
    readonly property color mantle:    "#111111"
    readonly property color surface:   "#1a1a1a"
    readonly property color overlay:   "#262626"
    readonly property color border:    "#333333"
    readonly property color text:      "#eeeeee"
    readonly property color subtext:   "#a0a0a0"
    readonly property color muted:     "#666666"

    readonly property color accent:    "#ffffff"
    readonly property color accent2:   "#bbbbbb"
    readonly property color danger:    "#ef6f6c"
    readonly property color warn:      "#cccccc"
    readonly property color ok:        "#dddddd"
    readonly property color info:      "#cccccc"

    readonly property color glass:     Qt.rgba(0, 0, 0, 0.85)

    readonly property string font:     "JetBrains Mono"
    readonly property string symbols:  "Noto Sans Symbols 2"
    readonly property int    fontSize: 14
    readonly property int    radius:   14
    readonly property int    gap:      8
    readonly property int    barHeight: 50

    readonly property int    animFast: 140
    readonly property int    anim:     240
    readonly property int    animSlow: 420
}
