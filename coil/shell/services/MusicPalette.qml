pragma Singleton
import QtQuick
import Quickshell

// Colours for the music windows. The wallpaper side comes from Theme (which
// also themes cava and the rest of the system); the disc glow follows the
// album cover.
Singleton {
    id: root

    // ── from the wallpaper (via Theme) ────────────────────
    readonly property color accent: Theme.accent
    readonly property color bg: Qt.alpha(Theme.base, 0.93)
    readonly property color edge: Qt.alpha(Theme.accent, 0.35)

    // ── from the album cover (falls back to the wallpaper) ─
    readonly property color cover: pick(coverQ.colors, root.accent)
    readonly property color coverDeep: dark(darkest(coverQ.colors, Theme.base))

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
    function darkest(colors, fallback) {
        let best = null;
        for (const c of colors || []) if (!best || c.hslLightness < best.hslLightness) best = c;
        return best ?? fallback;
    }
    function dark(c) {
        return Qt.hsla(Math.max(0, c.hslHue), Math.min(0.35, c.hslSaturation), 0.07, 1);
    }
}
