pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Wallpaper state, persisted under ~/.local/state/coil/
//   wallpaper      – current image path
//   walls.json     – transition style + auto-rotate interval
Singleton {
    id: root

    readonly property string dir: Quickshell.env("COIL_WALLPAPERS") || (Quickshell.env("HOME") + "/Pictures/Wallpapers")
    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/coil"
    property var files: []
    property string current: ""

    // transition used when the wallpaper changes
    readonly property var transitions: ["random", "fade", "wipe", "grow", "slide", "zoom"]
    property alias transition: cfg.transition
    // auto-rotate interval in minutes (0 = off)
    property alias rotateMinutes: cfg.rotateMinutes

    function set(path) {
        if (!path || path === current) return;
        current = path;
        store.setText(path);
    }
    function step(d) {
        if (!files.length) return;
        const i = files.indexOf(current);
        set(files[(i + d + files.length) % files.length]);
    }
    function random() {
        if (files.length < 2) return;
        let p;
        do { p = files[Math.floor(Math.random() * files.length)]; } while (p === current);
        set(p);
    }
    function rescan() { scan.running = true; }
    function name(path) { return (path || "").split("/").pop().replace(/\.[^.]+$/, "").replace(/^coil-/, "").replace(/[-_]/g, " "); }

    // pick a concrete transition for one change
    function pickTransition() {
        if (cfg.transition !== "random") return cfg.transition;
        const t = transitions.slice(1);
        return t[Math.floor(Math.random() * t.length)];
    }

    FileView {
        id: store
        path: root.stateDir + "/wallpaper"
        blockLoading: true
        onLoaded: root.current = text().trim()
        onLoadFailed: root.current = ""
    }

    FileView {
        id: cfgFile
        path: root.stateDir + "/walls.json"
        blockLoading: true
        onAdapterUpdated: writeAdapter()
        onLoadFailed: (err) => { if (err === FileViewError.FileNotFound) writeAdapter(); }
        JsonAdapter {
            id: cfg
            property string transition: "random"
            property int rotateMinutes: 0
        }
    }

    Timer {
        interval: Math.max(1, cfg.rotateMinutes) * 60000
        running: cfg.rotateMinutes > 0
        repeat: true
        onTriggered: root.random()
    }

    Process {
        id: scan
        running: true
        command: ["find", root.dir, "-maxdepth", "2", "-type", "f",
                  "(", "-iname", "*.jpg", "-o", "-iname", "*.jpeg", "-o", "-iname", "*.png", "-o", "-iname", "*.webp", ")"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.files = text.split("\n").filter(s => s.length).sort();
                if (!root.current && root.files.length) root.set(root.files[0]);
            }
        }
    }

    IpcHandler {
        target: "wallpaper"
        function set(path: string): void { root.set(path); }
        function next(): void { root.step(1); }
        function prev(): void { root.step(-1); }
        function random(): void { root.random(); }
        function rescan(): void { root.rescan(); }
        function transition(name: string): void { if (root.transitions.includes(name)) cfg.transition = name; }
    }
}
