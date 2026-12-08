pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Download sorter state for the Downloads window (SUPER+D), from
// bin/coil-downloads. The sorting itself runs in the coil-downloads OpenRC
// user service; this only reads and sends commands.
Singleton {
    id: root

    readonly property string tool: Quickshell.shellDir + "/../bin/coil-downloads"
    property var status: ({})
    property var recent: []
    property var old: []
    property bool service: false
    property bool watching: false

    function refresh() { st.running = true; rc.running = true; oldP.running = true; recentP.running = true; }
    function run(args) {
        Quickshell.execDetached([tool].concat(args));
        later.restart();
    }
    function setAuto(on) { run(["set", "auto", on ? "on" : "off"]); }
    function setDays(n) { run(["set", "old_days", String(n)]); }
    function sortNow() { run(["sort"]); }
    function undo(path) { run(["undo", path]); }
    function trash(paths) { if (paths.length) run(["trash"].concat(paths)); }
    function startService() {
        Quickshell.execDetached(["sh", "-c", "rc-update --user add coil-downloads default; rc-service --user coil-downloads start"]);
        later.restart();
    }

    function size(b) {
        if (b >= 1e9) return (b / 1e9).toFixed(1) + " GB";
        if (b >= 1e6) return (b / 1e6).toFixed(1) + " MB";
        if (b >= 1e3) return Math.round(b / 1e3) + " KB";
        return b + " B";
    }
    function ago(t) {
        const s = Date.now() / 1000 - t;
        return s < 90 ? "just now" : s < 5400 ? Math.round(s / 60) + " min ago"
             : s < 129600 ? Math.round(s / 3600) + " h ago" : Math.round(s / 86400) + " days ago";
    }

    Process { id: st; command: [root.tool, "status"]
              stdout: StdioCollector { onStreamFinished: { try { root.status = JSON.parse(text); } catch (e) {} } } }
    Process { id: recentP; command: [root.tool, "recent"]
              stdout: StdioCollector { onStreamFinished: { try { root.recent = JSON.parse(text); } catch (e) {} } } }
    Process { id: oldP; command: [root.tool, "old"]
              stdout: StdioCollector { onStreamFinished: { try { root.old = JSON.parse(text); } catch (e) {} } } }
    Process { id: rc; command: ["rc-service", "--user", "coil-downloads", "status"]
              onExited: (code) => root.service = code === 0 }

    Timer { id: later; interval: 900; onTriggered: root.refresh() }
    Timer { interval: 4000; running: root.watching; repeat: true; onTriggered: root.refresh() }
}
