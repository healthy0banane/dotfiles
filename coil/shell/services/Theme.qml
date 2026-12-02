pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Colours follow the wallpaper.
//   colourful wallpaper       → its colours as accents, dark surfaces tinted to match
//   black-and-white wallpaper → the monochrome palette (black, greys, white)
// The palette is also pushed to Hyprland borders, kitty, Wofi and cava
// (bin/coil-theme) whenever it changes.
Singleton {
    id: root

    // ── wallpaper analysis ────────────────────────────────
    readonly property var wallColors: wallQ.colors
    ColorQuantizer {
        id: wallQ
        source: Walls.current ? "file://" + Walls.current : ""
        depth: 3            // 8 colours
        rescaleSize: 96
    }
    // { accent, accent2 } from the wallpaper, or null for a black-and-white one
    readonly property var scheme: deriveScheme(wallQ.colors)
    readonly property bool colorful: scheme !== null
    readonly property real hue: colorful ? scheme.accent.hslHue : 0

    // ── palette ───────────────────────────────────────────
    property color base:     colorful ? tint(0.055, 0.28) : "#0a0a0a"
    property color mantle:   colorful ? tint(0.075, 0.25) : "#111111"
    property color surface:  colorful ? tint(0.11, 0.22)  : "#1a1a1a"
    property color overlay:  colorful ? tint(0.16, 0.20)  : "#262626"
    property color border:   colorful ? tint(0.23, 0.20)  : "#333333"
    property color text:     colorful ? tint(0.93, 0.18)  : "#eeeeee"
    property color subtext:  colorful ? tint(0.68, 0.14)  : "#a0a0a0"
    property color muted:    colorful ? tint(0.45, 0.12)  : "#666666"

    property color accent:   colorful ? scheme.accent  : "#ffffff"
    property color accent2:  colorful ? scheme.accent2 : "#bbbbbb"
    property color danger:   "#ef6f6c"
    property color warn:     colorful ? "#e8b45c" : "#cccccc"
    property color ok:       colorful ? "#7fd88f" : "#dddddd"
    property color info:     colorful ? "#6fb7e8" : "#cccccc"

    property color glass:    Qt.alpha(base, 0.85)

    // fade between palettes when the wallpaper changes
    Behavior on base     { ColorAnimation { duration: root.animSlow * 2 } }
    Behavior on mantle   { ColorAnimation { duration: root.animSlow * 2 } }
    Behavior on surface  { ColorAnimation { duration: root.animSlow * 2 } }
    Behavior on overlay  { ColorAnimation { duration: root.animSlow * 2 } }
    Behavior on border   { ColorAnimation { duration: root.animSlow * 2 } }
    Behavior on text     { ColorAnimation { duration: root.animSlow * 2 } }
    Behavior on subtext  { ColorAnimation { duration: root.animSlow * 2 } }
    Behavior on muted    { ColorAnimation { duration: root.animSlow * 2 } }
    Behavior on accent   { ColorAnimation { duration: root.animSlow * 2 } }
    Behavior on accent2  { ColorAnimation { duration: root.animSlow * 2 } }
    Behavior on warn     { ColorAnimation { duration: root.animSlow * 2 } }
    Behavior on ok       { ColorAnimation { duration: root.animSlow * 2 } }
    Behavior on info     { ColorAnimation { duration: root.animSlow * 2 } }

    readonly property string font:     "JetBrains Mono"
    readonly property string symbols:  "Noto Sans Symbols 2"
    readonly property int    fontSize: 14
    readonly property int    radius:   14
    readonly property int    gap:      8
    readonly property int    barHeight: 50

    readonly property int    animFast: 140
    readonly property int    anim:     240
    readonly property int    animSlow: 420

    // ── helpers ───────────────────────────────────────────
    function tint(l, s) { return Qt.hsla(root.hue, s, l, 1); }

    function deriveScheme(colors) {
        const vivid = (colors || []).filter(c => c.hslSaturation > 0.25 && c.hslLightness > 0.12 && c.hslLightness < 0.95);
        if (!vivid.length) return null;
        const score = c => c.hslSaturation * (1 - Math.abs(c.hslLightness - 0.55));
        vivid.sort((a, b) => score(b) - score(a));
        const a = vivid[0];
        const hueDist = (x, y) => { const d = Math.abs(x - y); return Math.min(d, 1 - d); };
        const second = vivid.find(c => hueDist(c.hslHue, a.hslHue) > 0.08);
        const lift = (c) => Qt.hsla(c.hslHue, Math.max(0.45, Math.min(1, c.hslSaturation * 1.1)),
                                    Math.max(0.62, Math.min(0.75, c.hslLightness)), 1);
        return {
            accent: lift(a),
            accent2: second ? lift(second) : Qt.hsla((a.hslHue + 0.08) % 1, Math.max(0.45, a.hslSaturation), 0.7, 1)
        };
    }

    // cava bars: shades of the accent, dark at the bottom → light at the top,
    // so they match the rest of the theme (grey → white for black-and-white wallpapers)
    function cavaGradient(accent) {
        const h = Math.max(0, accent.hslHue), s = accent.hslSaturation;
        return [0.28, 0.42, 0.58, 0.74, 0.86].map(l => hex(Qt.hsla(h, s, l, 1)));
    }
    function hex(c) {
        if (typeof c === "string") c = Qt.color(c);
        const h = v => ("0" + Math.round(v * 255).toString(16)).slice(-2);
        return "#" + h(c.r) + h(c.g) + h(c.b);
    }

    // ── push to the rest of the system ────────────────────
    // computed from the targets (not the animated values) so apps get the final colours
    readonly property string exported: !wallQ.colors.length ? "" : JSON.stringify({
        colorful: colorful,
        base:    hex(colorful ? tint(0.055, 0.28) : "#0a0a0a"),
        surface: hex(colorful ? tint(0.11, 0.22)  : "#1a1a1a"),
        border:  hex(colorful ? tint(0.23, 0.20)  : "#333333"),
        text:    hex(colorful ? tint(0.93, 0.18)  : "#eeeeee"),
        subtext: hex(colorful ? tint(0.68, 0.14)  : "#a0a0a0"),
        accent:  hex(colorful ? scheme.accent  : "#ffffff"),
        accent2: hex(colorful ? scheme.accent2 : "#bbbbbb"),
        cava:    cavaGradient(colorful ? scheme.accent : Qt.color("#ffffff"))
    })
    onExportedChanged: if (exported) pushLater.restart()
    Component.onCompleted: if (exported) pushLater.restart()
    Timer {
        id: pushLater
        interval: 400
        onTriggered: {
            push.command = [Quickshell.shellDir + "/../bin/coil-theme", root.exported];
            push.running = true;
        }
    }
    Process {
        id: push
        stderr: StdioCollector { onStreamFinished: if (text.trim()) console.warn("coil-theme:", text.trim()) }
    }
}
