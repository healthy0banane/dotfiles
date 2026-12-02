pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Colours follow the wallpaper — or, while music plays, the song's cover
// (Fx.songColors; switches back a few seconds after the music stops).
//   colourful image       → its colours as accents, dark surfaces tinted to match
//   black-and-white image → the monochrome palette (black, greys, white)
// The palette is also pushed to Hyprland borders, kitty, Wofi and cava
// (bin/coil-theme) whenever it changes.
Singleton {
    id: root

    // ── image analysis ────────────────────────────────────
    ColorQuantizer {
        id: wallQ
        source: Walls.current ? "file://" + Walls.current : ""
        depth: 3            // 8 colours
        rescaleSize: 96
    }
    ColorQuantizer {
        id: coverQ
        source: Music.art
        depth: 3
        rescaleSize: 64
    }
    readonly property var coverColors: coverQ.colors

    // follow the song while it plays; hold it briefly so pauses and track
    // changes don't flash back to the wallpaper
    readonly property bool songWanted: Fx.songColors && Music.playing && Music.art !== ""
    property bool fromSong: false
    onSongWantedChanged: {
        if (songWanted) { songRelease.stop(); fromSong = true; }
        else songRelease.restart();
    }
    Timer { id: songRelease; interval: 4000; onTriggered: root.fromSong = root.songWanted }

    readonly property var sourceColors: fromSong && coverQ.colors.length ? coverQ.colors : wallQ.colors
    readonly property var wallColors: wallQ.colors

    // { accent, accent2 }, or null for a black-and-white source
    readonly property var scheme: deriveScheme(sourceColors)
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

    // final values (accent/accent2 below animate towards these)
    readonly property color accentTarget:  colorful ? scheme.accent  : "#ffffff"
    readonly property color accent2Target: colorful ? scheme.accent2 : "#bbbbbb"
    property color accent:   accentTarget
    property color accent2:  accent2Target
    property color danger:   "#ef6f6c"
    property color warn:     colorful ? "#e8b45c" : "#cccccc"
    property color ok:       colorful ? "#7fd88f" : "#dddddd"
    property color info:     colorful ? "#6fb7e8" : "#cccccc"

    property color glass:    Qt.alpha(base, 0.85)

    // black-and-white wallpaper + colourful song → recolour the wallpaper
    // itself with the song (components/WallTint.qml, a gradient map)
    readonly property bool wallColorful: deriveScheme(wallQ.colors) !== null
    readonly property bool tintWall: fromSong && colorful && wallQ.colors.length > 0 && !wallColorful
    property real wallTint: tintWall ? 1 : 0
    Behavior on wallTint { NumberAnimation { duration: root.animSlow * 3; easing.type: Easing.InOutQuad } }
    readonly property color tintDark:  Qt.hsla(Math.max(0, accent.hslHue), 0.55, 0.045, 1)
    readonly property color tintMid:   Qt.hsla(Math.max(0, accent2.hslHue), Math.min(0.8, accent2.hslSaturation), 0.36, 1)
    readonly property color tintLight: Qt.hsla(Math.max(0, accent.hslHue), 0.6, 0.9, 1)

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
    readonly property string exported: !sourceColors.length ? "" : JSON.stringify({
        colorful: colorful,
        base:    hex(colorful ? tint(0.055, 0.28) : "#0a0a0a"),
        surface: hex(colorful ? tint(0.11, 0.22)  : "#1a1a1a"),
        border:  hex(colorful ? tint(0.23, 0.20)  : "#333333"),
        text:    hex(colorful ? tint(0.93, 0.18)  : "#eeeeee"),
        subtext: hex(colorful ? tint(0.68, 0.14)  : "#a0a0a0"),
        accent:  hex(accentTarget),
        accent2: hex(accent2Target),
        cava:    cavaGradient(accentTarget)
    })
    onExportedChanged: if (exported) pushLater.restart()
    Component.onCompleted: { fromSong = songWanted; if (exported) pushLater.restart(); }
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
