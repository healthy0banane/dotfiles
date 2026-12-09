pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Game library for the launcher (SUPER+G), from bin/coil-games.
// Game mode: while a game runs, the effects that cost GPU/CPU time are
// switched off, notifications go quiet and the "hey coil" wake word sleeps
// (SUPER+Y still works); all of it comes back when it closes.
Singleton {
    id: root

    readonly property string tool: Quickshell.shellDir + "/../bin/coil-games"
    property var games: []
    property var running: []                 // keys
    readonly property bool playing: running.length > 0
    property alias gameMode: cfg.gameMode
    property alias couch: cfg.couch

    readonly property int totalMinutes: games.reduce((s, g) => s + g.playtime, 0)
    readonly property int recentMinutes: games.reduce((s, g) => s + (g.recent || 0), 0)

    function refresh() { lister.running = true; poll.running = true; }
    function launch(g) {
        if (!g) return;
        Quickshell.execDetached([tool, "launch", g.key]);
        launched = g.key;
        Panels.close();
        soon.restart();
    }
    property string launched: ""

    function hours(min) {
        if (!min) return "never played";
        if (min < 60) return min + " min";
        const h = min / 60;
        return (h < 10 ? h.toFixed(1) : Math.round(h)) + " h";
    }
    function ago(ts) {
        if (!ts) return "";
        const d = Math.floor((Date.now() / 1000 - ts) / 86400);
        if (d <= 0) return "today";
        if (d === 1) return "yesterday";
        if (d < 30) return d + " days ago";
        if (d < 365) return Math.round(d / 30) + " months ago";
        return Math.round(d / 365) + " years ago";
    }

    // ── game mode ─────────────────────────────────────────
    readonly property var heavy: ["visualizer", "pulse", "living", "pet", "lyrics", "bounce", "drops", "flash"]
    property var saved: null                 // Fx states + dnd from before the game
    onPlayingChanged: {
        if (playing && cfg.gameMode && !saved) {
            const s = { dnd: Notifs.dnd };
            for (const n of heavy) s[n] = Fx[n];
            saved = s;
            pending = heavy.map(n => [n, false]);
            Notifs.dnd = true;
            Voice.setGaming(true);
            stepper.start();
        } else if (!playing && saved) {
            pending = heavy.map(n => [n, saved[n]]);
            Notifs.dnd = saved.dnd;
            Voice.setGaming(false);
            saved = null;
            stepper.start();
            refresh();                       // playtime changed
        }
    }
    // one effect at a time: Fx saves fx.json on every change, and a burst of
    // saves can let an older write land last and undo some of the switches
    property var pending: []
    Timer {
        id: stepper
        interval: 150
        repeat: true
        onTriggered: {
            if (!root.pending.length) { stop(); return; }
            const [n, want] = root.pending[0];
            root.pending = root.pending.slice(1);
            if (Fx[n] !== want) Fx.toggle(n);
        }
    }

    FileView {
        path: Fx.stateDir + "/launcher.json"
        blockLoading: true
        onAdapterUpdated: writeAdapter()
        onLoadFailed: (err) => { if (err === FileViewError.FileNotFound) writeAdapter(); }
        JsonAdapter {
            id: cfg
            property bool gameMode: true
            property bool couch: false
        }
    }

    Process {
        id: lister
        command: [root.tool, "list"]
        stdout: StdioCollector { onStreamFinished: { try { root.games = JSON.parse(text); } catch (e) {} } }
    }
    Process {
        id: poll
        command: [root.tool, "running"]
        stdout: StdioCollector { onStreamFinished: { try { root.running = JSON.parse(text); } catch (e) {} } }
    }
    // after a launch, look again soon (Steam takes a while to start the game)
    Timer { id: soon; interval: 8000; onTriggered: poll.running = true }
    Timer {
        interval: root.playing ? 10000 : 20000
        running: true; repeat: true; triggeredOnStart: true
        onTriggered: poll.running = true
    }
    // a shell restart forgets the game; the next poll pauses "hey coil" again if one runs
    Component.onCompleted: { lister.running = true; Voice.setGaming(false); }

    IpcHandler {
        target: "games"
        function play(key: string): void { root.launch(root.games.find(g => g.key === key)); }
        function games(): string { return JSON.stringify(root.games.map(g => [g.key, g.name])); }
        function status(): string { return JSON.stringify({ running: root.running, gameMode: cfg.gameMode, saved: root.saved }); }
        function couch(): void { cfg.couch = !cfg.couch; Panels.show("games"); }
    }
}
