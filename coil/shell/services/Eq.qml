pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Equalizer state. The audio side is bin/coil-eq (a PipeWire filter that
// becomes the default output while the EQ is on). Saved in
// ~/.local/state/coil/eq.json.
Singleton {
    id: root

    readonly property var freqs: ["32", "64", "125", "250", "500", "1k", "2k", "4k", "8k", "16k"]
    readonly property var presets: [
        { name: "Flat",       gains: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] },
        { name: "Bass Boost", gains: [7, 6, 5, 3, 1, 0, 0, 0, 0, 0] },
        { name: "Slowed",     gains: [5, 5, 3, 1, 0, -1, -2, -3, -4, -5] },
        { name: "Vocal",      gains: [-2, -2, -1, 0, 2, 4, 4, 3, 1, 0] },
        { name: "Treble",     gains: [0, 0, 0, 0, 0, 1, 2, 4, 5, 6] },
        { name: "V-Shape",    gains: [5, 4, 2, 0, -2, -2, 0, 2, 4, 5] },
        { name: "Lo-Fi",      gains: [-6, -3, 0, 2, 3, 2, 0, -4, -8, -12] },
        { name: "Club",       gains: [4, 5, 3, 0, -1, 0, 2, 3, 2, 1] }
    ]

    property alias enabled: cfg.enabled
    property alias preset: cfg.preset          // preset name, or "Custom"
    property alias gains: cfg.gains

    readonly property string bin: Quickshell.shellDir + "/../bin/coil-eq"

    function applyPreset(name) {
        const p = presets.find(x => x.name === name);
        if (!p) return;
        cfg.gains = p.gains.slice();
        cfg.preset = name;
        push();
    }
    function setBand(i, db) {
        const g = cfg.gains.slice();
        g[i] = Math.round(Math.max(-12, Math.min(12, db)));
        if (g[i] === cfg.gains[i]) return;
        cfg.gains = g;
        cfg.preset = "Custom";
        pushLater.restart();
    }
    function setEnabled(on) {
        cfg.enabled = on;
        run([on ? "start" : "stop"].concat(on ? cfg.gains.map(String) : []));
    }
    function push() { if (cfg.enabled) run(["set"].concat(cfg.gains.map(String))); }

    Timer { id: saveLater; interval: 150; onTriggered: store.writeAdapter() }

    // dragging a band sends many updates; batch them
    Timer { id: pushLater; interval: 60; onTriggered: root.push() }

    function run(args) {
        // queue so a quick start → set doesn't race
        queue.push([bin].concat(args));
        if (!proc.running) next();
    }
    property var queue: []
    function next() {
        if (!queue.length) return;
        proc.command = queue.shift();
        proc.running = true;
    }
    Process {
        id: proc
        onExited: (code) => {
            if (code !== 0 && command[1] !== "stop") console.warn("coil-eq failed:", command.join(" "));
            root.next();
        }
    }

    // quickshell -c coil ipc call eq on|off|toggle|preset <name>
    IpcHandler {
        target: "eq"
        function on(): void { root.setEnabled(true); }
        function off(): void { root.setEnabled(false); }
        function toggle(): void { root.setEnabled(!root.enabled); }
        function preset(name: string): void { root.applyPreset(name); if (!root.enabled) root.setEnabled(true); }
    }

    FileView {
        path: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/coil/eq.json"
        id: store
        blockLoading: true
        onAdapterUpdated: saveLater.restart()      // several fields change at once
        onLoadFailed: (err) => { if (err === FileViewError.FileNotFound) writeAdapter(); }
        onLoaded: if (cfg.enabled) root.run(["start"].concat(cfg.gains.map(String)))
        JsonAdapter {
            id: cfg
            property bool enabled: false
            property string preset: "Flat"
            property var gains: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
        }
    }
}
