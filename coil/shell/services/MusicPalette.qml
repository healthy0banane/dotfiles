pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Colours for the music windows, pulled from the wallpaper and the album
// cover. Surfaces and text stay with Theme (the system look); accents adapt.
Singleton {
    id: root

    // ── from the wallpaper ────────────────────────────────
    readonly property color accent: pick(wallQ.colors, Theme.accent)
    readonly property color bg: Qt.alpha(dark(darkest(wallQ.colors, Theme.base)), 0.93)
    readonly property color edge: Qt.alpha(root.accent, 0.35)

    // ── from the album cover (falls back to the wallpaper) ─
    readonly property color cover: pick(coverQ.colors, root.accent)
    readonly property color coverDeep: dark(darkest(coverQ.colors, Theme.base))

    // ── cava: bar gradient from the wallpaper (bottom → top) ─
    readonly property var cavaColors: gradient(wallQ.colors, root.accent)
    onCavaColorsChanged: if (wallQ.colors.length) cavaLater.restart()
    Timer {
        id: cavaLater
        interval: 300
        onTriggered: {
            cavaProc.command = [Quickshell.shellDir + "/../bin/coil-cava-theme"].concat(root.cavaColors);
            cavaProc.running = true;
        }
    }
    Process { id: cavaProc }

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

    // most colourful usable colour, lifted so it reads on a dark surface
    function pick(colors, fallback) {
        let best = null, bestScore = -1;
        for (const c of colors || []) {
            const s = c.hslSaturation, l = c.hslLightness;
            if (l < 0.08 || l > 0.95) continue;
            const score = s * (1 - Math.abs(l - 0.55));
            if (score > bestScore) { best = c; bestScore = score; }
        }
        if (!best || best.hslSaturation < 0.12) return fallback;
        return Qt.hsla(best.hslHue, Math.min(1, best.hslSaturation * 1.15), Math.max(0.6, Math.min(0.75, best.hslLightness)), 1);
    }
    // 2–4 wallpaper colours, dark → light, bright enough to read as bars.
    // Colourful wallpapers use their colours; grey ones get a ramp of the accent.
    function gradient(colors, accent) {
        let cs = (colors || []).filter(c => c.hslLightness > 0.12 && c.hslLightness < 0.97);
        const vivid = cs.filter(c => c.hslSaturation > 0.25);
        if (vivid.length >= 2) cs = vivid;
        cs = cs.map(c => Qt.hsla(Math.max(0, c.hslHue), c.hslSaturation,
                                 Math.max(0.4, Math.min(0.85, c.hslLightness)), 1));
        cs.sort((a, b) => a.hslLightness - b.hslLightness);
        const out = [];
        for (const c of cs) {
            const near = out.some(o => Math.abs(o.r - c.r) + Math.abs(o.g - c.g) + Math.abs(o.b - c.b) < 0.18);
            if (!near) out.push(c);
        }
        let pickd = out;
        const spread = out.length ? out[out.length - 1].hslLightness - out[0].hslLightness : 0;
        if (out.length < 2 || (vivid.length < 2 && spread < 0.3)) {
            const h = Math.max(0, accent.hslHue), s = accent.hslSaturation;
            pickd = [Qt.hsla(h, s, 0.38, 1), Qt.hsla(h, s, 0.62, 1), Qt.hsla(h, s, Math.max(0.85, accent.hslLightness), 1)];
        } else if (out.length > 4) {
            pickd = [0, 1, 2, 3].map(i => out[Math.round(i * (out.length - 1) / 3)]);
        }
        return pickd.map(c => hex(c));
    }
    function hex(c) {
        const h = v => ("0" + Math.round(v * 255).toString(16)).slice(-2);
        return "#" + h(c.r) + h(c.g) + h(c.b);
    }
    function darkest(colors, fallback) {
        let best = null;
        for (const c of colors || []) if (!best || c.hslLightness < best.hslLightness) best = c;
        return best ?? fallback;
    }
    function dark(c) {
        return Qt.hsla(Math.max(0, c.hslHue), Math.min(0.35, c.hslSaturation), 0.07, 1);
    }
}
