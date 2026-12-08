pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Trading bot dashboard data (SUPER+T, and the P/L badge in the bar).
// Reads `bot.cli dashboard` (JSON) from the bot's folder: $TRADING_BOT_DIR, or
// ~/trading-bot. Nothing happens if that folder doesn't exist.
Singleton {
    id: root

    readonly property string dir: Quickshell.env("TRADING_BOT_DIR") || (Quickshell.env("HOME") + "/trading-bot")
    readonly property string python: dir + "/.venv/bin/python"
    property bool available: false
    property var data: ({})
    property bool loading: false
    property bool watching: false                  // dashboard open → poll every minute
    property bool badge: cfg.badge                 // show P/L in the bar

    readonly property bool ok: available && !!data.account && !data.error
    readonly property real equity: ok ? data.account.equity : 0
    readonly property real dayPl: ok ? data.day_pl : 0
    readonly property real dayPct: ok ? data.day_pct : 0
    readonly property var history: data.history || []
    readonly property real startEquity: history.length ? history[0][1] : equity
    readonly property real totalPct: startEquity ? equity / startEquity - 1 : 0
    readonly property bool live: data.mode === "live"
    readonly property bool halted: !!data.halted
    readonly property bool alert: halted || (!!data.report && (data.report.alerts || []).length > 0)

    function refresh() { if (available && !proc.running) { loading = true; proc.running = true; } }
    function cli(args) {
        Quickshell.execDetached(["sh", "-c", 'cd "$1" && shift && "$@"', "sh", dir, python, "-m", "bot.cli"].concat(args));
        later.restart();
    }
    function service(action) {
        Quickshell.execDetached(["rc-service", "--user", "trading-bot", action]);
        later.restart();
    }
    function money(v, sign) {
        const s = Math.abs(v).toLocaleString(Qt.locale("en_US"), "f", 2);
        return (v < 0 ? "−" : sign ? "+" : "") + "$" + s;
    }
    function pct(v, sign) { return (v < 0 ? "−" : sign ? "+" : "") + Math.abs(v * 100).toFixed(2) + "%"; }

    // does the bot exist?
    Process {
        id: probe
        command: ["test", "-x", root.python]
        onExited: (code) => { root.available = code === 0; if (root.available) root.refresh(); }
    }
    Process {
        id: proc
        command: [root.python, "-m", "bot.cli", "dashboard"]
        workingDirectory: root.dir
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.data = JSON.parse(text); } catch (e) { root.data = { error: "bad answer from the bot" }; }
                root.loading = false;
            }
        }
        onExited: root.loading = false
    }
    Timer { id: later; interval: 2500; onTriggered: root.refresh() }
    Timer {
        interval: root.watching ? 60000 : 300000
        running: root.available
        repeat: true
        onTriggered: root.refresh()
    }

    FileView {
        path: Fx.stateDir + "/trading.json"
        blockLoading: true
        onAdapterUpdated: writeAdapter()
        onLoadFailed: (err) => { if (err === FileViewError.FileNotFound) writeAdapter(); }
        JsonAdapter {
            id: cfg
            property bool badge: true
        }
    }
    function toggleBadge() { cfg.badge = !cfg.badge; }

    Component.onCompleted: probe.running = true

    IpcHandler {
        target: "trading"
        function refresh(): void { root.refresh(); }
        function badge(): void { root.toggleBadge(); }
        function status(): string { return JSON.stringify({ available: root.available, ok: root.ok, equity: root.equity, dayPl: root.dayPl, error: root.data.error || "" }); }
    }
}
