pragma Singleton
import QtQuick
import Quickshell

// "Viper" palette — deep moss-black with jade + venom-amber accents.
Singleton {
    readonly property color base:      "#0d1210"
    readonly property color mantle:    "#121a17"
    readonly property color surface:   "#1a2420"
    readonly property color overlay:   "#25332d"
    readonly property color border:    "#2f4239"
    readonly property color text:      "#dfe9e2"
    readonly property color subtext:   "#8fa69a"
    readonly property color muted:     "#5b7065"

    readonly property color accent:    "#4fd6a0"   // jade
    readonly property color accent2:   "#e0b45c"   // venom amber
    readonly property color danger:    "#ef6f6c"
    readonly property color warn:      "#e8a14f"
    readonly property color ok:        "#7fd88f"
    readonly property color info:      "#6fb7e8"

    readonly property color glass:     Qt.rgba(0.05, 0.07, 0.065, 0.82)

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
