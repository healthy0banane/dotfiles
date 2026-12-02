pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Music effects, each switchable (Hub tiles, or `coil ipc call fx toggle <name>`):
//   songColors – while music plays the whole theme follows the cover (Theme.qml)
//   visualizer – bars rising from the bottom of the wallpaper (Visualizer.qml)
//   pulse      – focused-window border flashes on the kick and turns with the beat
// Audio levels come from cava (share/cava-raw.conf), run only while music plays.
Singleton {
    id: root

    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/coil"
    property alias songColors: cfg.songColors
    property alias visualizer: cfg.visualizer
    property alias pulse: cfg.pulse

    function toggle(name) {
        if (name === "songColors" || name === "song") cfg.songColors = !cfg.songColors;
        else if (name === "visualizer" || name === "viz") cfg.visualizer = !cfg.visualizer;
        else if (name === "pulse") cfg.pulse = !cfg.pulse;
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
        }
    }

    // ── audio levels ──────────────────────────────────────
    readonly property int count: 36          // bars in share/cava-raw.conf
    property var bars: []                    // 0..1, bass → treble
    property real bass: 0                    // 0..1
    property real kick: 0                    // jumps to 1 on a beat, then decays
    property int beats: 0                    // counts beats
    readonly property bool listening: Music.playing && (cfg.visualizer || cfg.pulse)

    property real bassAvg: 0
    property real lastBeat: 0

    function frame(line) {
        const v = line.split(";");
        const b = new Array(count);
        for (let i = 0; i < count; i++) b[i] = Math.min(1, (parseInt(v[i]) || 0) / 1000);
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
    }

    Process {
        id: cava
        running: root.listening
        command: ["cava", "-p", Quickshell.shellDir + "/../share/cava-raw.conf"]
        stdout: SplitParser { onRead: (line) => root.frame(line) }
        onRunningChanged: if (!running) { root.bars = []; root.bass = 0; root.kick = 0; root.bassAvg = 0; }
    }

    // ── pulsing window borders ────────────────────────────
    // Sent straight to Hyprland's socket ("eval <lua>") ~25×/s; hyprctl
    // would mean a process per frame. At rest the borders are exactly what
    // bin/coil-theme sets.
    property real spin: 0                    // gradient angle offset, turned by beats
    readonly property bool pulsing: cfg.pulse && cava.running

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
        running: root.pulsing || (root.sent !== "" && root.sent !== root.restLua)
        onTriggered: {
            if (root.pulsing) root.spin = (root.spin + root.kick * 5) % 360;
            else root.spin = 0;
            // rounded so near-identical frames aren't sent again
            const k = Math.round(root.kick * 12) / 16;
            const lua = root.pulsing ? root.borderLua(k, 45 + Math.round(root.spin / 3) * 3) : root.restLua;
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

    IpcHandler {
        target: "fx"
        function toggle(name: string): void { root.toggle(name); }
        function status(): string {
            return JSON.stringify({ songColors: cfg.songColors, visualizer: cfg.visualizer, pulse: cfg.pulse, listening: cava.running, bass: root.bass, avg: root.bassAvg, beats: root.beats, sent: root.sent.slice(-80) });
        }
    }
}
