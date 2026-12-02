pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Wallpaper state, persisted under ~/.local/state/coil/
//   wallpaper      – current image path
//   walls.json     – transition style + auto-rotate interval
//   wallcolors.json – each wallpaper's colour, for sorting (cache)
// `files` is in colour order: red → orange → yellow → green → cyan → blue →
// purple → pink, then black-and-white ones from light to dark. The colour is
// the accent Theme would pick for that wallpaper, so the order matches the look.
Singleton {
    id: root

    readonly property string dir: Quickshell.env("COIL_WALLPAPERS") || (Quickshell.env("HOME") + "/Pictures/Wallpapers")
    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/coil"
    property var files: []          // colour-sorted
    property var found: []          // what the last scan found
    property var colorInfo: ({})    // path → { vivid, h, l }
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
                root.found = text.split("\n").filter(s => s.length).sort();
                if (!root.files.length) root.files = root.found;   // show something right away
                root.resort();
                if (!root.analysing) root.analyseNext();
                if (!root.current && root.files.length) root.set(root.files[0]);
            }
        }
    }

    // ── colour sorting ────────────────────────────────────
    function sortKey(p) {
        const c = colorInfo[p];
        if (!c) return [2, 0];                          // not analysed yet: at the end
        if (c.vivid) return [0, (c.h + 0.05) % 1];      // start just before red so pinks end the run
        return [1, -c.l];                               // black-and-white: light → dark
    }
    function resort() {
        const sorted = found.slice().sort((a, b) => {
            const x = sortKey(a), y = sortKey(b);
            return x[0] - y[0] || x[1] - y[1] || (a < b ? -1 : a > b ? 1 : 0);
        });
        if (JSON.stringify(sorted) !== JSON.stringify(files)) files = sorted;
    }

    // analyse one uncached wallpaper at a time with the same quantizer Theme uses
    // A fresh quantizer per image: reusing one reports the previous image's
    // colours when its source changes, which shifts every result by one.
    property string analysing: ""
    function analyseNext() {
        quantizer.active = false;
        analysing = found.find(p => !colorInfo[p]) ?? "";
        if (analysing) Qt.callLater(() => { quantizer.active = true; });
        else resort();                                  // all done
    }
    function record(path, info) {
        if (path !== analysing) return;                 // late answer for an old image
        const all = Object.assign({}, colorInfo);
        all[path] = info;
        colorInfo = all;
        saveColors.restart();
        analyseNext();
    }
    LazyLoader {
        id: quantizer
        active: false
        ColorQuantizer {
            id: q
            property string path: ""                    // fixed at creation, not bound:
            Component.onCompleted: path = root.analysing  // a binding would follow the queue
            source: path ? "file://" + path : ""
            depth: 3
            rescaleSize: 96
            onColorsChanged: {
                if (!colors.length) return;
                const scheme = Theme.deriveScheme(colors);
                let l = 0;
                for (const c of colors) l += c.hslLightness;
                root.record(q.path, scheme
                    ? { vivid: true, h: scheme.accent.hslHue, l: scheme.accent.hslLightness }
                    : { vivid: false, h: 0, l: l / colors.length });
            }
        }
    }
    // an unreadable image never reports colours: skip it after a while
    Timer {
        interval: 4000
        running: root.analysing !== ""
        onTriggered: root.record(root.analysing, { vivid: false, h: 0, l: 0.5 })
    }
    FileView {
        id: colorStore
        path: root.stateDir + "/wallcolors.json"
        blockLoading: true
        onLoaded: { try { root.colorInfo = JSON.parse(text()); } catch (e) {} }
    }
    Timer { id: saveColors; interval: 1000; onTriggered: colorStore.setText(JSON.stringify(root.colorInfo)) }

    IpcHandler {
        target: "wallpaper"
        function set(path: string): void { root.set(path); }
        function next(): void { root.step(1); }
        function prev(): void { root.step(-1); }
        function random(): void { root.random(); }
        function rescan(): void { root.rescan(); }
        // forget cached colours and analyse every wallpaper again
        function recolor(): void { root.colorInfo = ({}); root.analysing = ""; root.analyseNext(); }
        function transition(name: string): void { if (root.transitions.includes(name)) cfg.transition = name; }
    }
}
