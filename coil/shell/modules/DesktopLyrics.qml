import QtQuick
import QtQuick.Effects
import qs.services
import qs.components

// The current lyric line on the desktop, behind every window (Fx.lyrics).
// Karaoke style: words light up as they're sung. lrclib times whole lines,
// so each line's time is spread over its words by length. Each new line
// fades and floats in; the next one waits faintly below.
Item {
    id: dl
    anchors.fill: parent
    readonly property real u: Math.min(width / 1600, height / 1000)
    readonly property bool live: Fx.lyrics && Music.playing && Music.lyricsState === "ready" && Music.lyricsSynced
    opacity: live ? 1 : 0
    visible: opacity > 0
    Behavior on opacity { NumberAnimation { duration: 900 } }

    readonly property int i: Music.lyricIndex
    readonly property string line: i >= 0 ? Music.lyrics[i].text : ""
    readonly property string next: i + 1 < Music.lyrics.length ? Music.lyrics[i + 1].text : ""

    // smooth playback time between Music's 200 ms position updates
    property real pos: 0
    property real stamp: 0
    Connections {
        target: Music
        function onPositionChanged() { dl.stamp = Date.now(); dl.pos = Music.position; }
    }
    FrameAnimation {
        running: dl.live
        onTriggered: dl.pos = Music.position + (Date.now() - dl.stamp) / 1000
    }
    // how far through the line the singing is (0..1)
    readonly property real start: i >= 0 ? Music.lyrics[i].t : 0
    readonly property real dur: {
        if (i < 0) return 1;
        const gap = i + 1 < Music.lyrics.length ? Music.lyrics[i + 1].t - start : 4;
        return Math.max(0.6, Math.min(gap * 0.92, line.length * 0.075 + 0.8));   // sung part, not the pause after
    }
    readonly property real prog: Math.max(0, Math.min(1, (pos - start) / dur))

    function mix(a, b, k) {
        return Qt.rgba(a.r + (b.r - a.r) * k, a.g + (b.g - a.g) * k, a.b + (b.b - a.b) * k, 1);
    }
    readonly property color unsung: mix(Theme.base, Theme.text, 0.42)
    readonly property color sung: mix(Theme.text, Theme.accent, 0.3)
    function esc(t) { return t.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;"); }
    readonly property string karaoke: {
        const words = line.split(/(\s+)/);
        const total = Math.max(1, line.replace(/\s+/g, "").length);
        let acc = 0, out = "";
        for (const w of words) {
            if (!w.trim()) { out += " "; continue; }
            const s0 = acc / total, s1 = (acc + w.length) / total;
            acc += w.length;
            const k = Math.max(0, Math.min(1, (prog - s0) / Math.max(0.001, s1 - s0)));
            const c = k >= 1 ? sung : k <= 0 ? unsung : mix(unsung, Theme.accent, 0.35 + 0.65 * k);
            out += '<font color="' + Theme.hex(c) + '">' + esc(w) + '</font>';
        }
        return out;
    }

    Column {
        id: col
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height * 0.6
        width: parent.width * 0.7
        spacing: 14 * dl.u

        Txt {
            id: cur
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            elide: Text.ElideNone
            maximumLineCount: 2
            text: dl.karaoke
            textFormat: Text.StyledText
            font.pixelSize: 46 * dl.u
            font.bold: true
            color: Theme.text
            renderType: Text.QtRendering
            Connections {
                target: dl
                function onLineChanged() { lineIn.restart(); }
            }
            transform: Translate { id: lift }
            ParallelAnimation {
                id: lineIn
                NumberAnimation { target: cur; property: "opacity"; from: 0; to: 1; duration: 450; easing.type: Easing.OutQuad }
                NumberAnimation { target: lift; property: "y"; from: 18 * dl.u; to: 0; duration: 600; easing.type: Easing.OutCubic }
            }
        }
        Txt {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: dl.next
            font.pixelSize: 22 * dl.u
            color: Qt.alpha(Theme.subtext, 0.6)
            renderType: Text.QtRendering
        }
        layer.enabled: true
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: Qt.alpha(Theme.accent, 0.55)
            shadowBlur: 1.0
            shadowScale: 1.02
            shadowVerticalOffset: 0
        }
    }
}
