pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Steam sales worth buying (bin/coil-deals): well-liked games, real discounts,
// prices in euros. Refreshed every 6 hours; a notification when a loved game
// (93 %+) hits its lowest price ever, once per game.
Singleton {
    id: root

    readonly property string tool: Quickshell.shellDir + "/../bin/coil-deals"
    property var deals: []
    property real fetched: 0
    property string error: ""
    property bool loading: false
    readonly property var lows: deals.filter(d => d.lowest && !d.owned)

    function refresh(fresh) {
        if (proc.running) return;
        loading = true;
        proc.command = fresh ? [tool, "--fresh"] : [tool];
        proc.running = true;
    }
    function open(d) {
        Panels.close();
        // the Steam client's store page if Steam is there, the website otherwise
        Quickshell.execDetached(["sh", "-c", 'command -v steam >/dev/null && exec xdg-open "steam://store/$1" || exec xdg-open "$2"', "sh", d.appid, d.url]);
    }
    function euro(x) { return x.toFixed(2).replace(".", ",") + " €"; }

    Process {
        id: proc
        stdout: StdioCollector {
            onStreamFinished: {
                root.loading = false;
                try {
                    const d = JSON.parse(text);
                    root.deals = d.deals || [];
                    root.fetched = d.time || 0;
                    root.error = d.error || "";
                    root.announce();
                } catch (e) { root.error = "couldn't read the deals"; }
            }
        }
    }
    Timer { interval: 6 * 3600 * 1000 + 60000; running: true; repeat: true; onTriggered: root.refresh(false) }
    Timer { interval: 90000; running: true; onTriggered: root.refresh(false) }      // a bit after login

    // notify once per game about the best all-time lows
    FileView {
        id: seenFile
        path: Fx.stateDir + "/deals-seen.json"
        blockLoading: true
        printErrors: false
        onLoadFailed: (err) => { if (err === FileViewError.FileNotFound) writeAdapter(); }
        JsonAdapter { id: seen; property var ids: [] }
    }
    function announce() {
        const known = seen.ids || [];
        const first = known.length === 0;           // first run: remember them, don't spam
        const hot = deals.filter(d => d.lowest && !d.owned && d.rating >= 93 && d.reviews >= 5000 && !known.includes(d.appid));
        if (!hot.length) return;
        seen.ids = known.concat(hot.map(d => d.appid)).slice(-500);
        seenFile.writeAdapter();
        if (first) return;
        const names = hot.slice(0, 3).map(d => `${d.title} ${euro(d.price)} (−${d.off}%)`).join(", ");
        Quickshell.execDetached(["notify-send", "-a", "Steam deals", "-i", "steam",
            hot.length === 1 ? "Lowest price ever" : hot.length + " games at their lowest price ever",
            names + (hot.length > 3 ? ", …" : "") + "\nSUPER+SHIFT+G"]);
    }

    IpcHandler {
        target: "deals"
        function refresh(): void { root.refresh(true); }
        // for the voice assistant: a short sentence about the best few
        function summary(): string {
            const d = root.deals.filter(x => !x.owned);
            if (!d.length) return root.loading ? "Still looking for deals" : "I couldn't find any good Steam deals right now";
            const top = d.slice(0, 3).map(x => `${x.title} for ${x.price.toFixed(2)} euros, ${x.off} percent off`);
            return `${d.length} good Steam deals right now. The best: ${top.join("; ")}.` +
                   (root.lows.length ? ` ${root.lows.length} are at their lowest price ever.` : "");
        }
    }
}
