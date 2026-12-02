pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// Music and desktop effects, each switchable (Hub → Effects, or
// `quickshell -c coil ipc call fx toggle <name>`):
//   songColors – while music plays the whole theme follows the cover (Theme.qml)
//   visualizer – bars rising from the bottom of the wallpaper (Visualizer.qml)
//   pulse      – focused-window border flashes on the kick and turns with the beat
//   lyrics     – the current lyric line on the desktop (DesktopLyrics.qml)
//   crossfade  – SoundCloud fades out at the end of a track and in on the next (bin/coil-fade)
//   drops      – a small zoom bump when the music suddenly gets loud
//   daylight   – the wallpaper warms at sunset and dims at night (Daylight.qml)
//   living     – grain + drifting dust on black-and-white wallpapers (Living.qml)
//   history    – every cover played goes into a collage wallpaper (bin/coil-cover-log)
//   flash      – new windows open with an accent-coloured border flash
//   bounce     – the bar's workspace dots bounce with the music
//   parallax   – the wallpaper drifts slightly with the mouse (Cursor.qml)
//   pet        – a little creature living on your windows (Pet.qml)
//   intro      – animated logo when you log in (Intro.qml)
// Audio levels come from cava (share/cava-raw.conf), run only while music plays.
Singleton {
    id: root

    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/coil"
    readonly property string bin: Quickshell.shellDir + "/../bin/"
    property alias songColors: cfg.songColors
    property alias visualizer: cfg.visualizer
    property alias pulse: cfg.pulse
    property alias lyrics: cfg.lyrics
    property alias crossfade: cfg.crossfade
    property alias drops: cfg.drops
    property alias daylight: cfg.daylight
    property alias living: cfg.living
    property alias history: cfg.history
    property alias flash: cfg.flash
    property alias bounce: cfg.bounce
    property alias parallax: cfg.parallax
    property alias pet: cfg.pet
    property alias intro: cfg.intro

    // for the Hub: [name, label]
    readonly property var names: [
        ["songColors", "Song colours"], ["visualizer", "Visualizer"], ["pulse", "Beat borders"],
        ["lyrics", "Desktop lyrics"], ["crossfade", "Crossfade"], ["drops", "Drop zoom"],
        ["daylight", "Daylight"], ["living", "Living wallpaper"], ["history", "Cover history"],
        ["flash", "Window flash"], ["bounce", "Bar bounce"], ["parallax", "Parallax"],
        ["pet", "Desktop pet"], ["intro", "Login intro"]
    ]
    readonly property var aliases: ({ song: "songColors", viz: "visualizer" })
    function toggle(name) {
        name = aliases[name] ?? name;
        if (names.some(n => n[0] === name)) cfg[name] = !cfg[name];
    }

    FileView {
        path: root.stateDir + "/fx.json"
        blockLoading: true
        onAdapterUpdated: writeAdapter()
        onLoadFailed: (err) => { if (err === FileViewError.FileNotFound) writeAdapter(); }
        JsonAdapter {
            id: cfg
            property bool songColors: true
            property bool visualizer: true
            property bool pulse: true
            property bool lyrics: true
            property bool crossfade: true
            property bool drops: true
            property bool daylight: true
            property bool living: true
            property bool history: true
            property bool flash: true
            property bool bounce: true
            property bool parallax: true
            property bool pet: true
            property bool intro: true
        }
    }

    // ── audio levels ──────────────────────────────────────
    readonly property int count: 36          // bars in share/cava-raw.conf
    property var bars: []                    // 0..1, bass → treble
    property real bass: 0                    // 0..1
    property real kick: 0                    // jumps to 1 on a beat, then decays
    property int beats: 0                    // counts beats
    property int dropCount: 0
    readonly property bool listening: Music.playing && (cfg.visualizer || cfg.pulse || cfg.drops || cfg.bounce)

    property real bassAvg: 0
    property real lastBeat: 0
    property real energy: 0                  // mean of all bars
    property real energyAvg: 0               // slow average (~3 s)
    property real lastDrop: 0

    function frame(line) {
        const v = line.split(";");
        const b = new Array(count);
        let sum = 0;
        for (let i = 0; i < count; i++) { b[i] = Math.min(1, (parseInt(v[i]) || 0) / 1000); sum += b[i]; }
        bars = b;

        const now = Date.now();
        const prev = bass;
        bass = (b[0] + b[1] + b[2] + b[3] + b[4] + b[5]) / 6;
        bassAvg = bassAvg * 0.95 + bass * 0.05;
        if (bass > 0.08 && bass > bassAvg * 1.25 && bass - prev > 0.03 && now - lastBeat > 220) {
            kick = 1;
            beats++;
            lastBeat = now;
        } else {
            kick *= 0.9;
        }

        // a drop: everything suddenly much louder than the last few seconds
        energy = sum / count;
        if (cfg.drops && energy > 0.3 && energy > energyAvg * 1.8 && now - lastDrop > 6000 && energyAvg > 0.02) {
            zoom = 1;
            dropCount++;
            lastDrop = now;
        }
        energyAvg = energyAvg * 0.985 + energy * 0.015;
    }

    Process {
        id: cava
        running: root.listening
        command: ["cava", "-p", Quickshell.shellDir + "/../share/cava-raw.conf"]
        stdout: SplitParser { onRead: (line) => root.frame(line) }
        onRunningChanged: if (!running) { root.bars = []; root.bass = 0; root.kick = 0; root.bassAvg = 0; root.energy = 0; root.energyAvg = 0; }
    }

    // ── window flash on open ──────────────────────────────
    property real flashLevel: 0
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (cfg.flash && event.name === "openwindow") root.flashLevel = 1;
        }
    }

    // ── Hyprland: pulsing borders, flash, drop zoom ───────
    // Sent straight to Hyprland's socket ("eval <lua>") ~25×/s; hyprctl
    // would mean a process per frame. At rest the borders are exactly what
    // bin/coil-theme sets.
    property real spin: 0                    // gradient angle offset, turned by beats
    property real zoom: 0                    // 0..1 drop envelope
    property bool zoomed: false
    readonly property bool pulsing: cfg.pulse && cava.running
    readonly property bool animating: pulsing || flashLevel > 0 || zoom > 0

    function borderLua(k, angle) {
        const lit = c => Theme.hex(Qt.hsla(Math.max(0, c.hslHue), c.hslSaturation,
                                           c.hslLightness + (0.96 - c.hslLightness) * k, 1)).slice(1);
        return 'hl.config({ general = { col = { active_border = { colors = { "rgba(' +
               lit(Theme.accentTarget) + 'ee)", "rgba(' + lit(Theme.accent2Target) +
               'ee)" }, angle = ' + Math.round(angle) % 360 + ' } } } })';
    }
    readonly property string restLua: borderLua(0, 45)
    property string sent: ""
    property string outbox: ""
    property int stuck: 0

    Timer {
        interval: 40
        repeat: true
        running: root.animating || (root.sent !== "" && root.sent !== root.restLua)
        onTriggered: {
            if (root.pulsing) root.spin = (root.spin + root.kick * 5) % 360;
            else if (!root.animating) root.spin = 0;
            root.flashLevel = root.flashLevel > 0.03 ? root.flashLevel * 0.8 : 0;
            root.zoom = root.zoom > 0.01 ? root.zoom * 0.8 : 0;

            // rounded so near-identical frames aren't sent again
            const k = Math.max(root.pulsing ? root.kick * 0.75 : 0, root.flashLevel * 0.9);
            let lua = root.animating ? root.borderLua(Math.round(k * 16) / 16, 45 + Math.round(root.spin / 3) * 3) : root.restLua;
            if (root.zoom > 0 || root.zoomed) {
                lua += " hl.config({ cursor = { zoom_factor = " + (1 + 0.04 * root.zoom).toFixed(3) + " } })";
                root.zoomed = root.zoom > 0;
            }
            if (hypr.connected) {                              // last one still in flight
                if (++root.stuck > 12) { hypr.connected = false; root.stuck = 0; }
                return;
            }
            root.stuck = 0;
            if (lua === root.sent) return;
            root.sent = lua;
            root.outbox = "eval " + lua;
            hypr.connected = true;
        }
    }
    Socket {
        id: hypr
        path: Quickshell.env("XDG_RUNTIME_DIR") + "/hypr/" + Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") + "/.socket.sock"
        onConnectedChanged: {
            if (connected && root.outbox) {
                write(root.outbox);
                flush();
                root.outbox = "";
                connected = false;          // hang up ourselves; the reply isn't needed
            }
        }
    }

    // ── crossfade ─────────────────────────────────────────
    // SoundCloud plays one track at a time, so this fades its audio stream
    // down over the last seconds and back up when the next track starts.
    property bool fadedOut: false
    readonly property bool watchEnd: cfg.crossfade && Music.playing && Music.length > 20
    Connections {
        target: Music
        function onPositionChanged() {
            const left = Music.length - Music.position;
            if (root.watchEnd && !root.fadedOut && left < 2.4 && left > 0.4) {
                root.fadedOut = true;
                Quickshell.execDetached([root.bin + "coil-fade", "out", "2"]);
                fadeGuard.restart();
            }
        }
        function onTrackKeyChanged() { root.fadeIn(1.6); }
        function onPlayingChanged() { if (!Music.playing) root.fadeIn(0.2); }
    }
    function fadeIn(seconds) {
        if (!fadedOut) return;
        fadedOut = false;
        fadeGuard.stop();
        Quickshell.execDetached([bin + "coil-fade", "in", String(seconds)]);
    }
    // seeked back, or nothing came next: never leave the volume down
    Timer { id: fadeGuard; interval: 5000; onTriggered: root.fadeIn(0.5) }

    // ── cover history ─────────────────────────────────────
    Connections {
        target: Music
        function onArtChanged() { historyLater.restart(); }
    }
    Timer {
        id: historyLater
        interval: 3000               // only covers that stay on screen a moment
        onTriggered: if (cfg.history && Music.playing && Music.art !== "")
            Quickshell.execDetached([root.bin + "coil-cover-log", Music.art])
    }

    IpcHandler {
        target: "fx"
        function toggle(name: string): void { root.toggle(name); }
        function status(): string {
            const s = {};
            for (const n of root.names) s[n[0]] = cfg[n[0]];
            s.listening = cava.running; s.bass = root.bass; s.beats = root.beats;
            s.energy = root.energy; s.energyAvg = root.energyAvg; s.dropCount = root.dropCount;
            return JSON.stringify(s);
        }
        function drop(): void { root.zoom = 1; }           // try the zoom bump
        function flash(): void { root.flashLevel = 1; }
    }
}
