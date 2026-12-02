pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Minutes of music per day (~/.local/state/coil/listening.json), for the
// streak graph in the Hub. Counts a minute for every minute something plays.
Singleton {
    id: root
    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/coil"
    property var days: ({})          // "yyyy-MM-dd" → minutes
    property int version: 0          // bumps on every change, for bindings

    function key(d) { return Qt.formatDate(d, "yyyy-MM-dd"); }
    function minutes(d) { return days[key(d)] || 0; }

    Timer {
        interval: 60000
        repeat: true
        running: Music.playing
        onTriggered: {
            const k = root.key(new Date());
            const all = Object.assign({}, root.days);
            all[k] = (all[k] || 0) + 1;
            root.days = all;
            root.version++;
            store.setText(JSON.stringify(all));
        }
    }
    FileView {
        id: store
        path: root.stateDir + "/listening.json"
        blockLoading: true
        onLoaded: { try { root.days = JSON.parse(text()); root.version++; } catch (e) {} }
    }

    // days in a row with at least 5 minutes, up to today (today may still be in progress)
    readonly property int streak: {
        version;
        let n = 0;
        const d = new Date();
        if (minutes(d) < 5) d.setDate(d.getDate() - 1);
        while (minutes(d) >= 5) { n++; d.setDate(d.getDate() - 1); }
        return n;
    }
    readonly property int weekMinutes: {
        version;
        let m = 0;
        const d = new Date();
        for (let i = 0; i < 7; i++) { m += minutes(d); d.setDate(d.getDate() - 1); }
        return m;
    }
    readonly property int best: { version; let b = 0; for (const k in days) b = Math.max(b, days[k]); return b; }
}
