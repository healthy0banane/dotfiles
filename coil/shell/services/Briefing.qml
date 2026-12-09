pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Daily briefing (SUPER+U, "hey coil, good morning"): weather, school plan,
// trading bot, new manga chapters, system and music, in one window. Pops up
// once each morning (5–12 h) unless a game is running; can be read out loud.
Singleton {
    id: root

    readonly property string tool: Quickshell.shellDir + "/../bin/coil-briefing"
    property var data: ({})
    property bool loading: false
    readonly property var weather: data.weather || ({})
    readonly property var school: data.school || null
    property alias auto: cfg.auto
    property alias lastShown: cfg.lastShown

    function refresh() { if (!proc.running) { loading = true; proc.running = true; } }
    function show(andSpeak) {
        refresh();
        Panels.show("briefing");
        cfg.lastShown = today();
        if (andSpeak) speakAfterLoad = true;
    }
    property bool speakAfterLoad: false
    function today() { return Qt.formatDate(new Date(), "yyyy-MM-dd"); }

    function greeting() {
        const h = new Date().getHours();
        return h < 5 ? "Good night" : h < 12 ? "Good morning" : h < 18 ? "Good afternoon" : "Good evening";
    }

    // new chapters of followed manga
    readonly property var newManga: Manga.follows.filter(f => f.latest && f.latest !== f.seenLatest)

    // everything as one spoken paragraph
    function spoken() {
        const p = [greeting() + ". It's " + Qt.formatDate(new Date(), "dddd, MMMM d") + "."];
        const w = weather;
        if (w.temp !== undefined)
            p.push(`In ${w.city} it's ${w.temp} degrees and ${w.words}, up to ${w.high} today` + (w.rain >= 50 ? `, with a ${w.rain} percent chance of rain.` : "."));
        if (school && school.exam && school.exam.days >= 0)
            p.push(school.exam.days === 0 ? `The ${school.exam.what} is today. Good luck!` : `The ${school.exam.what} is in ${school.exam.days} ${school.exam.days === 1 ? "day" : "days"}.`);
        if (school && school.today && !school.today.done)
            p.push("Today's study topic is " + school.today.text.replace(/\(.*\)/, "").replace(/:.*/, "") + ".");
        if (Trading.ok) {
            const r = Trading.data.report || {};
            const n = (r.orders || []).length;
            p.push(n ? `The trading bot placed ${n} ${n === 1 ? "order" : "orders"} for today's open.` : "The trading bot has nothing to do today.");
            if (Trading.halted) p.push("Careful: the trading bot is halted.");
        }
        if (newManga.length)
            p.push(newManga.length === 1 ? `There's a new chapter of ${newManga[0].title}.` : `${newManga.length} manga have new chapters.`);
        const ov = Portage.overview || {};
        if (OpenRC.crashedCount) p.push(`${OpenRC.crashedCount} system ${OpenRC.crashedCount === 1 ? "service has" : "services have"} crashed.`);
        if (ov.newsUnread) p.push(`There ${ov.newsUnread === 1 ? "is one " + (Distro.arch ? "Arch" : "Gentoo") + " news item" : "are " + ov.newsUnread + " " + (Distro.arch ? "Arch" : "Gentoo") + " news items"} to read.`);
        const today = Assistant.reminders.filter(r => new Date(r.due * 1000).toDateString() === new Date().toDateString());
        if (today.length) p.push("Reminders today: " + today.map(r => Qt.formatTime(new Date(r.due * 1000), "H:mm") + ", " + r.text).join("; ") + ".");
        if (Listening.streak > 1) p.push(`You're on a ${Listening.streak} day music streak.`);
        return p.join(" ");
    }
    function speak() {
        Quickshell.execDetached(["sh", "-c", "pkill -x espeak-ng; exec espeak-ng -v en-us+f3 -s 160 \"$1\"", "sh", spoken()]);
    }
    function stopSpeaking() { Quickshell.execDetached(["pkill", "-x", "espeak-ng"]); }

    Process {
        id: proc
        command: [root.tool]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.data = JSON.parse(text); } catch (e) {}
                root.loading = false;
                if (root.speakAfterLoad) { root.speakAfterLoad = false; root.speak(); }
            }
        }
        onExited: root.loading = false
    }

    // once a morning: show it the first time the PC is in use after 5:00
    Timer {
        interval: 60000
        running: true
        repeat: true
        triggeredOnStart: false
        onTriggered: {
            const h = new Date().getHours();
            if (!cfg.auto || cfg.lastShown === root.today() || h < 5 || h >= 12) return;
            if (Games.playing || Panels.open !== "") return;
            root.show(false);
        }
    }

    FileView {
        path: Fx.stateDir + "/briefing-ui.json"
        blockLoading: true
        onAdapterUpdated: writeAdapter()
        onLoadFailed: (err) => { if (err === FileViewError.FileNotFound) writeAdapter(); }
        JsonAdapter {
            id: cfg
            property bool auto: true
            property string lastShown: ""
        }
    }

    IpcHandler {
        target: "briefing"
        function open(): void { root.show(false); }   // "show" clashes with the qs CLI
        function read(): void { root.show(true); }
        function text(): string { return root.spoken(); }
    }
}
