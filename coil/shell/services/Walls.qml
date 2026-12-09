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
    property alias byTime: cfg.byTime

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
        const pool = byTime ? fitting() : files.filter(f => f !== current);
        set(pool[Math.floor(Math.random() * pool.length)]);
    }
    // wallpapers that suit the hour (and the weather): the darkest third at night,
    // the brightest half by day; ones named after rain / snow when it's raining / snowing
    function fitting() {
        const others = files.filter(f => f !== current);
        const h = new Date().getHours();
        const code = (Briefing.weather || {}).code ?? -1;
        const wet = (code >= 51 && code <= 67) || (code >= 80 && code <= 82) || code >= 95;
        const snow = (code >= 71 && code <= 77) || code === 85 || code === 86;
        const word = snow ? /snow|winter/i : wet ? /rain|storm/i : null;
        const named = word ? others.filter(f => word.test(f.split("/").pop())) : [];
        if (named.length) return named;
        const lit = f => (colorInfo[f] || {}).avg ?? 0.5;
        const sorted = others.slice().sort((a, b) => lit(a) - lit(b));
        const night = h >= 20 || h < 7, dusk = h >= 17 || h < 9;
        const pool = night ? sorted.slice(0, Math.ceil(sorted.length / 3))
                   : dusk ? sorted.slice(Math.floor(sorted.length / 4), Math.ceil(sorted.length * 3 / 4))
                   : sorted.slice(Math.floor(sorted.length / 2));
        return pool.length ? pool : others;
    }

    // ── new ones from Wallhaven (bin/coil-wallhaven) ──────
    readonly property string wh: Quickshell.shellDir + "/../bin/coil-wallhaven"
    property string query: ""
    property var hits: []
    property int page: 1
    property int lastPage: 1
    property bool searching: false
    property string searchError: ""
    property string fetching: ""            // id being downloaded
    property bool studio: false             // the picker shows the Wallhaven grid
    function search(q, more) {
        if (!q.trim()) return;
        if (!more) { hits = []; page = 1; }
        query = q.trim();
        searching = true;
        searchError = "";
        searchProc.command = [wh, "search", query, String(more ? page + 1 : 1), q.trim() === "*" ? "toplist" : "relevance"];
        searchProc.running = true;
    }
    function download(hit) {
        if (fetching) return;
        fetching = hit.id;
        getProc.command = [wh, "get", hit.id, query === "*" ? "wallhaven" : query];
        getProc.running = true;
    }
    Process {
        id: searchProc
        stdout: StdioCollector {
            onStreamFinished: {
                root.searching = false;
                try {
                    const d = JSON.parse(text);
                    if (d.error) { root.searchError = d.error; return; }
                    root.page = d.page; root.lastPage = d.last;
                    root.hits = (d.page > 1 ? root.hits : []).concat(d.results);
                    if (!root.hits.length) root.searchError = "nothing found";
                } catch (e) { root.searchError = "Wallhaven didn't answer"; }
            }
        }
    }
    Process {
        id: getProc
        stdout: StdioCollector {
            onStreamFinished: {
                const path = text.trim();
                const id = root.fetching;
                root.fetching = "";
                if (!path.startsWith("/")) return;
                root.hits = root.hits.map(h => h.id === id ? Object.assign({}, h, { have: true }) : h);
                root.rescan();
                root.set(path);
            }
        }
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
            property bool byTime: false     // rotation picks dark ones at night, bright ones by day, rainy ones when it rains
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
        analysing = found.find(p => !colorInfo[p] || colorInfo[p].avg === undefined) ?? "";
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
                const avg = l / colors.length;           // how bright the picture is overall
                root.record(q.path, scheme
                    ? { vivid: true, h: scheme.accent.hslHue, l: scheme.accent.hslLightness, avg: avg }
                    : { vivid: false, h: 0, l: avg, avg: avg });
            }
        }
    }
    // an unreadable image never reports colours: skip it after a while
    Timer {
        interval: 4000
        running: root.analysing !== ""
        onTriggered: root.record(root.analysing, { vivid: false, h: 0, l: 0.5, avg: 0.5 })
    }
    FileView {
        id: colorStore
        path: root.stateDir + "/wallcolors.json"
        blockLoading: true
        onLoaded: { try { root.colorInfo = JSON.parse(text()); } catch (e) {} }
    }
    Timer { id: saveColors; interval: 1000; onTriggered: colorStore.setText(JSON.stringify(root.colorInfo)) }

    Process {
        id: pickProc
        stdout: StdioCollector { onStreamFinished: { const p = text.trim(); if (p.startsWith("/")) { root.rescan(); root.set(p); } } }
    }

    IpcHandler {
        target: "wallpaper"
        function set(path: string): void { root.set(path); }
        function next(): void { root.step(1); }
        function prev(): void { root.step(-1); }
        // a new one from Wallhaven for these words (the voice command uses this)
        function studio(): void { Panels.show("walls"); root.studio = true; }
        function fresh(query: string): void { pickProc.command = [root.wh, "pick", query]; pickProc.running = true; }
        function random(): void { root.random(); }
        function rescan(): void { root.rescan(); }
        // forget cached colours and analyse every wallpaper again
        function recolor(): void { root.colorInfo = ({}); root.analysing = ""; root.analyseNext(); }
        function transition(name: string): void { if (root.transitions.includes(name)) cfg.transition = name; }
    }
}
