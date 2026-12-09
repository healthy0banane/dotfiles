pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Package-manager state for Settings: bin/coil-portage (Gentoo) or bin/coil-pacman (Arch), JSON.
// Reading needs no privileges. Anything that changes the system opens kitty
// with `coil-portage run …`, which shows the exact command and lets sudo ask
// for the password there; its output is logged so `job` can show progress.
Singleton {
    id: root

    // Portage on Gentoo, pacman on Arch / CachyOS (bin/coil-pacman speaks the same JSON)
    readonly property string tool: Distro.pkgTool

    property var overview: ({})
    property var news: []
    property var updates: null          // { time, items: [{ cpv, kind, old, binary }], blocked }
    property bool checking: false       // updates being computed (~10 s)
    property var job: ({})              // { label, status, current, total, done, package, last, waiting }
    property var results: []
    property bool searching: false
    property var info: null
    property bool loadingInfo: false

    property bool watching: false       // Settings is open → poll faster
    readonly property bool jobRunning: job.status === "running"
    readonly property int cfgCount: (overview.cfg || []).length
    readonly property int newsUnread: overview.newsUnread || 0
    readonly property int updateCount: updates ? updates.items.length : -1

    function refresh() { ov.running = true; nw.running = true; jb.running = true; }
    function checkUpdates() { if (!checking) { checking = true; up.running = true; } }
    function search(term) {
        srch.running = false;
        if (term.trim().length < 2) { results = []; return; }
        srch.command = [tool, "search", term];
        searching = true;
        srch.running = true;
    }
    function load(atom) {
        inf.running = false;
        info = null;
        if (!atom) return;
        inf.command = [tool, "info", atom.split(":")[0]];
        loadingInfo = true;
        inf.running = true;
    }

    // run a root action in a terminal; true if it was started
    function run(args, title) {
        if (jobRunning) return false;
        Quickshell.execDetached(["kitty", "--class", "coil-portage", "--title", "Coil · " + (title || args[0]),
                                 tool, "run"].concat(args));
        Panels.close();          // so the terminal gets the keyboard
        later.restart();
        return true;
    }

    function ago(ts) {
        if (!ts) return "never";
        const s = Math.max(0, Date.now() / 1000 - ts);
        if (s < 90) return "just now";
        if (s < 5400) return Math.round(s / 60) + " min ago";
        if (s < 129600) return Math.round(s / 3600) + " h ago";
        return Math.round(s / 86400) + " days ago";
    }

    function parse(text, fallback) {
        try { return JSON.parse(text); } catch (e) { return fallback; }
    }

    Process {
        id: ov
        command: [root.tool, "overview"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.overview = root.parse(text, root.overview);
                if (root.overview.updates && !root.checking) root.updates = root.overview.updates;
                else if (!root.overview.updates && !root.checking) root.updates = null;
            }
        }
    }
    Process {
        id: nw
        command: [root.tool, "news"]
        stdout: StdioCollector { onStreamFinished: root.news = root.parse(text, root.news) }
    }
    Process {
        id: up
        command: [root.tool, "updates"]
        stdout: StdioCollector { onStreamFinished: { root.updates = root.parse(text, null); root.checking = false; } }
        onExited: root.checking = false
    }
    Process {
        id: jb
        command: [root.tool, "job"]
        stdout: StdioCollector {
            onStreamFinished: {
                const was = root.jobRunning;
                root.job = root.parse(text, root.job);
                if (was && !root.jobRunning) root.refresh();     // finished: counts changed
            }
        }
    }
    Process {
        id: srch
        stdout: StdioCollector { onStreamFinished: { root.results = root.parse(text, []); root.searching = false; } }
    }
    Process {
        id: inf
        stdout: StdioCollector { onStreamFinished: { root.info = root.parse(text, null); root.loadingInfo = false; } }
    }

    Timer { id: later; interval: 1500; onTriggered: jb.running = true }
    // job progress: every 1.5 s while it runs, otherwise rarely
    Timer {
        interval: root.jobRunning ? 1500 : (root.watching ? 5000 : 30000)
        running: true; repeat: true
        onTriggered: jb.running = true
    }
    // counts (config files, news, last sync): every few minutes
    Timer {
        interval: root.watching ? 20000 : 300000
        running: true; repeat: true; triggeredOnStart: true
        onTriggered: ov.running = true
    }
}
