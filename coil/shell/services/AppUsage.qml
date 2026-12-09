pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland

// Screen time: which app has focus, counted every 15 s while you're actually
// there (Wayland idle after 3 min; games / videos keep it awake through their
// idle inhibitors). Kept per day in ~/.local/state/coil/usage.json (60 days).
//   quickshell -c coil ipc call usage summary
Singleton {
    id: root

    readonly property int tick: 15
    property var days: ({})             // "2026-12-09" → { key: seconds }
    property bool dirty: false

    // the app in focus → a stable key ("firefox", "steam:2073850", "soundcloud")
    readonly property string current: {
        const t = Hyprland.activeToplevel;
        if (!t) return "";
        const o = t.lastIpcObject || {};
        let c = String((t.wayland && t.wayland.appId) || o.class || "").toLowerCase();
        const steam = c.match(/^steam_app_(\d+)$/);
        if (steam) return "steam:" + steam[1];
        const web = c.match(/^(?:brave|chrome|chromium)-([a-z0-9.-]+?)\.(?:com|net|org|io|tv|gg|app)__/);
        if (web) return web[1].replace(/^(www|open|web|app)\./, "");
        return c.replace(/-bin$/, "");
    }
    readonly property bool away: idle.isIdle

    function dayKey(d) { return Qt.formatDate(d || new Date(), "yyyy-MM-dd"); }

    IdleMonitor {
        id: idle
        timeout: 180
        respectInhibitors: true
    }
    Timer {
        interval: root.tick * 1000
        running: true
        repeat: true
        onTriggered: {
            if (root.away || !root.current) return;
            const k = root.dayKey();
            const all = root.days;
            const day = all[k] || {};
            day[root.current] = (day[root.current] || 0) + root.tick;
            all[k] = day;
            root.days = all;
            root.dirty = true;
            root.daysChanged();
        }
    }
    Timer {                              // write once a minute, not every tick
        interval: 60000
        running: root.dirty
        repeat: true
        onTriggered: root.save()
    }
    Component.onDestruction: if (dirty) save()
    function save() {
        const keep = Object.keys(days).sort().slice(-60);
        const out = {};
        for (const k of keep) out[k] = days[k];
        file.setText(JSON.stringify(out));
        dirty = false;
    }
    FileView {
        id: file
        path: Fx.stateDir + "/usage.json"
        blockLoading: true
        printErrors: false
        onLoaded: { try { root.days = JSON.parse(text()); } catch (e) {} }
    }

    // ── names + icons ────────────────────────────────────
    function gameName(key) {
        const g = (Games.games || []).find(g => g.key === key);
        return g ? g.name : "";
    }
    function name(key) {
        if (key.startsWith("steam:")) return gameName(key) || "Steam game " + key.slice(6);
        const e = DesktopEntries.heuristicLookup(key);
        if (e && e.name) return e.name;
        const pretty = { soundcloud: "SoundCloud", kitty: "Terminal", firefox: "Firefox", "org.quickshell": "coil" };
        return pretty[key] || key.charAt(0).toUpperCase() + key.slice(1);
    }
    function icon(key) {
        const e = key.startsWith("steam:") ? null : DesktopEntries.heuristicLookup(key);
        return e && e.icon ? Quickshell.iconPath(e.icon, true) : "";
    }
    function isGame(key) { return key.startsWith("steam:") || !!gameName(key); }

    // ── summaries ───────────────────────────────────────
    // apps for one day, or summed over the last n days → [{ key, name, secs }]
    function apps(n) {
        const sum = {};
        const now = new Date();
        for (let i = 0; i < (n || 1); i++) {
            const d = days[dayKey(new Date(now.getFullYear(), now.getMonth(), now.getDate() - i))] || {};
            for (const k in d) sum[k] = (sum[k] || 0) + d[k];
        }
        return Object.keys(sum).map(k => ({ key: k, name: name(k), secs: sum[k], game: isGame(k) }))
            .sort((a, b) => b.secs - a.secs);
    }
    function total(dayOffset) {
        const now = new Date();
        const d = days[dayKey(new Date(now.getFullYear(), now.getMonth(), now.getDate() - (dayOffset || 0)))] || {};
        let s = 0;
        for (const k in d) s += d[k];
        return s;
    }
    // the last 7 days, oldest first → [{ label, date, secs, parts: { key: secs } }]
    function week() {
        const out = [];
        const now = new Date();
        for (let i = 6; i >= 0; i--) {
            const date = new Date(now.getFullYear(), now.getMonth(), now.getDate() - i);
            const d = days[dayKey(date)] || {};
            let s = 0;
            for (const k in d) s += d[k];
            out.push({ label: i === 0 ? "today" : Qt.formatDate(date, "ddd"), date: date, secs: s, parts: d });
        }
        return out;
    }
    function fmt(secs) {
        const m = Math.round(secs / 60);
        if (m < 60) return m + " min";
        return Math.floor(m / 60) + " h" + (m % 60 ? " " + (m % 60) + " min" : "");
    }
    function summary() {
        const t = total(0);
        if (t < 60) return "I haven't counted any screen time today yet.";
        const a = apps(1);
        const games = a.filter(x => x.game).reduce((s, x) => s + x.secs, 0);
        let s = `Today you've been at the PC for ${fmt(t)}, mostly ${a[0].name} (${fmt(a[0].secs)})`;
        if (a[1] && a[1].secs >= 300) s += ` and ${a[1].name} (${fmt(a[1].secs)})`;
        s += ".";
        if (games >= 300) s += ` ${fmt(games)} of it was games.`;
        const y = total(1);
        if (y >= 600) s += ` Yesterday it was ${fmt(y)}.`;
        return s;
    }

    IpcHandler {
        target: "usage"
        function summary(): string { return root.summary(); }
        function today(): string { return JSON.stringify(root.apps(1).map(a => [a.name, Math.round(a.secs / 60)])); }
    }
}
