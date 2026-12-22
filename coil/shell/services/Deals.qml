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

    // free games (Epic + giveaways) and patch notes of the games you play (bin/coil-gamenews)
    readonly property string news: Quickshell.shellDir + "/../bin/coil-gamenews"
    property var free: []
    property var patches: []
    property string tab: "deals"                 // deals | free | patches
    readonly property var freeNow: free.filter(f => f.when === "now")
    function refreshNews(fresh) {
        if (!freeProc.running) { freeProc.command = [news, "free"].concat(fresh ? ["--fresh"] : []); freeProc.running = true; }
        if (!patchProc.running) { patchProc.command = [news, "patches"].concat(fresh ? ["--fresh"] : []); patchProc.running = true; }
    }
    function openUrl(u) { Panels.close(); Safe.openUrl(u); }
    Process {
        id: freeProc
        stdout: StdioCollector { onStreamFinished: { try { root.free = JSON.parse(text).items || []; root.announceNews(); } catch (e) {} } }
    }
    Process {
        id: patchProc
        stdout: StdioCollector { onStreamFinished: { try { root.patches = JSON.parse(text).items || []; root.announceNews(); } catch (e) {} } }
    }
    Timer { interval: 3 * 3600 * 1000 + 30000; running: true; repeat: true; onTriggered: root.refreshNews(false) }
    Timer { interval: 120000; running: true; onTriggered: root.refreshNews(false) }
    function announceNews() {
        const known = seen.news || [];
        // the first time each kind is seen, just remember what's there (no notification flood)
        const firstFree = !known.some(k => k.startsWith("free:")), firstPatch = !known.some(k => k.startsWith("patch:"));
        let newFree = freeNow.filter(f => !known.includes("free:" + f.title));
        const week = Date.now() / 1000 - 7 * 86400;
        let newPatch = patches.filter(p => p.date > week && !known.includes("patch:" + p.id));
        if (firstPatch && patches.length) newPatch = patches;
        if (!newFree.length && !newPatch.length) return;
        seen.news = known.concat(newFree.map(f => "free:" + f.title), newPatch.map(p => "patch:" + p.id)).slice(-400);
        seenFile.writeAdapter();
        if (firstFree) newFree = [];
        if (firstPatch) newPatch = [];
        if (newFree.length)
            Quickshell.execDetached(["notify-send", "-a", "Free games", "-i", "applications-games",
                newFree.length === 1 ? "Free to keep: " + newFree[0].title : newFree.length + " games free to keep",
                newFree.map(f => f.title + " (" + f.store + ")").join(", ") + "\nSUPER+SHIFT+G"]);
        for (const p of newPatch.slice(0, 3))
            Quickshell.execDetached(["notify-send", "-a", p.game, "-i", "software-update-available",
                p.game + ": " + p.title, p.headline || ""]);
    }

    function refresh(fresh) {
        if (proc.running) return;
        loading = true;
        proc.command = fresh ? [tool, "--fresh"] : [tool];
        proc.running = true;
    }
    function open(d) {
        Panels.close();
        if (!/^\d+$/.test(d.appid)) { Safe.openUrl(d.url); return; }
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
        JsonAdapter { id: seen; property var ids: []; property var news: [] }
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
        function refresh(): void { root.refresh(true); root.refreshNews(true); }
        function open(tab: string): void { root.tab = tab || "deals"; Panels.show("deals"); }
        function freeSummary(): string {
            const f = root.freeNow;
            const soon = root.free.filter(x => x.when === "soon");
            if (!f.length) return "No games are free right now." + (soon.length ? " Coming on Epic: " + soon.map(x => x.title).join(", ") + "." : "");
            return "Free to keep right now: " + f.map(x => x.title + " on " + x.store).join(", ") + "." +
                   (soon.length ? " Next on Epic: " + soon.map(x => x.title).join(", ") + "." : "");
        }
        function patchSummary(game: string): string {
            const g = game.toLowerCase().replace(/[^a-z0-9]/g, "");
            const p = root.patches.filter(x => !g || x.game.toLowerCase().replace(/[^a-z0-9]/g, "").includes(g) || g.includes(x.game.toLowerCase().replace(/[^a-z0-9]/g, "")));
            if (!p.length) return game ? "I have no recent patch notes for " + game : "No new patch notes for your games";
            const x = p[0];
            return x.game + ", " + x.title + ": " + x.headline + ". " + x.points.slice(0, 3).join(". ") + ".";
        }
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
