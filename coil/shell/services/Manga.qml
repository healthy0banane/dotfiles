pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Manga app state (SUPER+B): local series in ~/Manga plus MangaDex, follows,
// reading progress and reader settings. The work is done by bin/coil-manga;
// this keeps state in ~/.local/state/coil/manga.json.
Singleton {
    id: root

    readonly property string tool: Quickshell.shellDir + "/../bin/coil-manga"

    // ── library / browsing ───────────────────────────────
    property var local: []
    property var results: []          // search results or popular
    property string query: ""
    property bool searching: false
    property var detail: null         // the open series (with chapters)
    property bool detailLoading: false
    property string error: ""

    // ── reader ───────────────────────────────────────────
    property bool readerOpen: false
    property var series: null         // series being read (summary + chapters)
    property int chapterIndex: -1
    property var pages: []
    property int page: 0
    property bool pagesLoading: false
    property string readerError: ""
    readonly property var chapter: series && chapterIndex >= 0 ? series.chapters[chapterIndex] : null
    readonly property bool hasNext: series && chapterIndex >= 0 && chapterIndex < series.chapters.length - 1
    readonly property bool hasPrev: chapterIndex > 0

    // ── persisted state ──────────────────────────────────
    property alias follows: st.follows          // [{id, title, cover, latest, latestNum, seenLatest}]
    property alias progress: st.progress        // {seriesId: {title, cover, source, chapter, chapterIndex, num, page, pages, time}}
    property alias read: st.read                // {seriesId: [chapterId, …]}
    property alias lang: st.lang
    property alias mode: st.mode                // "rtl" | "ltr" | "scroll"
    property alias spread: st.spread          // two pages side by side

    readonly property var continueList: Object.keys(progress).map(k => Object.assign({ id: k }, progress[k]))
                                              .sort((a, b) => b.time - a.time)
    readonly property int newCount: follows.filter(f => f.latest && f.latest !== f.seenLatest).length

    function fileUrl(p) {
        if (!p) return "";
        if (p.startsWith("http")) return p;
        return "file://" + p.split("/").map(encodeURIComponent).join("/");
    }
    function chapterLabel(c) {
        if (!c) return "";
        const n = c.num !== "" ? "Ch. " + c.num : (c.title || "Oneshot");
        return c.num !== "" && c.title && c.source !== "local" ? n + " · " + c.title : n;
    }
    function isFollowed(id) { return follows.some(f => f.id === id); }
    function isRead(sid, cid) { return (read[sid] || []).indexOf(cid) >= 0; }

    // ── actions ──────────────────────────────────────────
    function refreshLocal() { localP.running = true; }
    function search(q) {
        query = q;
        searchP.running = false;
        searchP.command = q.trim() ? [tool, "search", q.trim(), lang] : [tool, "popular", lang];
        searching = true;
        searchP.running = true;
    }
    function openSeries(id) {
        seriesP.running = false;
        detail = null;
        detailLoading = true;
        error = "";
        seriesP.command = [tool, "series", id, lang];
        seriesP.running = true;
    }
    function closeSeries() { seriesP.running = false; detail = null; detailLoading = false; }

    function follow(s) {
        if (isFollowed(s.id)) {
            st.follows = follows.filter(f => f.id !== s.id);
            return;
        }
        const last = s.chapters && s.chapters.length ? s.chapters[s.chapters.length - 1] : null;
        st.follows = follows.concat([{ id: s.id, title: s.title, cover: s.cover,
                                       latest: last ? last.id : "", latestNum: last ? last.num : "",
                                       seenLatest: last ? last.id : "" }]);
    }

    // start reading series `s` at chapter index `ci`, page `pg`
    function readAt(s, ci, pg) {
        if (!s || !s.chapters || ci < 0 || ci >= s.chapters.length) return;
        const c = s.chapters[ci];
        if (c.external) { Quickshell.execDetached(["xdg-open", c.external]); return; }
        Panels.close();
        series = s;
        chapterIndex = ci;
        page = 0;
        pendingPage = pg || 0;
        pages = [];
        readerError = "";
        pagesLoading = true;
        readerOpen = true;
        pagesP.running = false;
        pagesP.command = [tool, "pages", c.id];
        pagesP.running = true;
        // opening a followed series clears its "new" badge
        if (isFollowed(s.id))
            st.follows = follows.map(f => f.id === s.id ? Object.assign({}, f, { seenLatest: f.latest }) : f);
    }
    property int pendingPage: 0
    signal keyRequest(string name)     // lets `ipc call manga key …` drive the reader (testing, remotes)

    // continue where you left off (or start at the first chapter)
    function resume(s) {
        const p = progress[s.id];
        if (p && s.chapters) {
            let ci = s.chapters.findIndex(c => c.id === p.chapter);
            if (ci < 0) ci = Math.min(p.chapterIndex || 0, s.chapters.length - 1);
            // finished that chapter → go on to the next one
            if (p.pages && p.page >= p.pages - 1 && ci < s.chapters.length - 1) readAt(s, ci + 1, 0);
            else readAt(s, ci, p.page || 0);
        } else {
            const first = s.chapters ? s.chapters.findIndex(c => !c.external) : -1;
            readAt(s, Math.max(first, 0), 0);
        }
    }
    // resume from the "continue reading" row: needs the chapter list first
    property string resumeAfterLoad: ""
    function resumeId(id) { resumeAfterLoad = id; openSeries(id); }

    function setPage(i) {
        if (!pages.length) return;
        page = Math.max(0, Math.min(i, pages.length - 1));
        saveProgress();
    }
    function saveProgress() {
        if (!series || !chapter) return;
        const p = Object.assign({}, progress);
        p[series.id] = { title: series.title, cover: series.cover, source: series.source || "",
                         chapter: chapter.id, chapterIndex: chapterIndex, num: chapter.num,
                         chapterTitle: chapter.title || "", page: page, pages: pages.length,
                         chapters: series.chapters.length, time: Date.now() };
        st.progress = p;
        if (page >= pages.length - 1 && !isRead(series.id, chapter.id)) {
            const r = Object.assign({}, read);
            r[series.id] = (r[series.id] || []).concat([chapter.id]);
            st.read = r;
        }
        // nearly done: fetch the next chapter in the background
        if (page >= pages.length - 4 && hasNext && !series.chapters[chapterIndex + 1].external && !prefetchP.running) {
            prefetchP.command = [tool, "pages", series.chapters[chapterIndex + 1].id];
            prefetchP.running = true;
        }
    }
    function next(step) {
        step = step || 1;
        if (page + step <= pages.length - 1) setPage(page + step);
        else if (hasNext) readAt(series, nextReadable(1), 0);
    }
    function prev(step) {
        step = step || 1;
        if (page > 0) setPage(page - step);
        else if (hasPrev) readAt(series, nextReadable(-1), 1e6);   // last page of the previous chapter
    }
    function nextReadable(dir) {
        let i = chapterIndex + dir;
        while (i >= 0 && i < series.chapters.length && series.chapters[i].external) i += dir;
        return i;
    }
    function nextChapter() { const i = nextReadable(1); if (i < series.chapters.length) readAt(series, i, 0); }
    function prevChapter() { const i = nextReadable(-1); if (i >= 0) readAt(series, i, 0); }
    function closeReader() {
        readerOpen = false;
        pagesP.running = false;
        if (series && (!detail || detail.id !== series.id) && series.chapters) detail = series;
        Panels.show("manga");          // back to the series page
    }
    function forget(id) { const p = Object.assign({}, progress); delete p[id]; st.progress = p; }

    function checkUpdates() {
        const ids = follows.filter(f => f.id.startsWith("md:")).map(f => f.id);
        if (!ids.length || updatesP.running) return;
        updatesP.command = [tool, "updates", lang].concat(ids);
        updatesP.running = true;
    }

    // ── processes ────────────────────────────────────────
    function parse(text) { try { return JSON.parse(text); } catch (e) { return { error: "no answer from coil-manga" }; } }

    Process {
        id: localP
        command: [root.tool, "local"]
        stdout: StdioCollector { onStreamFinished: { const d = root.parse(text); if (Array.isArray(d)) root.local = d; } }
    }
    Process {
        id: searchP
        stdout: StdioCollector {
            onStreamFinished: {
                const d = root.parse(text);
                root.searching = false;
                if (Array.isArray(d)) { root.results = d; root.error = ""; }
                else root.error = d.error || "search failed";
            }
        }
        onExited: root.searching = false
    }
    Process {
        id: seriesP
        stdout: StdioCollector {
            onStreamFinished: {
                const d = root.parse(text);
                root.detailLoading = false;
                if (d.error) { root.error = d.error; root.resumeAfterLoad = ""; return; }
                root.detail = d;
                // keep a followed series' newest chapter current
                const last = d.chapters.length ? d.chapters[d.chapters.length - 1] : null;
                if (last && root.isFollowed(d.id))
                    st.follows = root.follows.map(f => f.id === d.id ? Object.assign({}, f, { latest: last.id, latestNum: last.num, cover: d.cover }) : f);
                if (root.resumeAfterLoad === d.id) { root.resumeAfterLoad = ""; root.resume(d); }
            }
        }
        onExited: root.detailLoading = false
    }
    Process {
        id: pagesP
        stdout: StdioCollector {
            onStreamFinished: {
                const d = root.parse(text);
                root.pagesLoading = false;
                if (d.error) { root.readerError = d.error; return; }
                if (root.chapter && d.chapter !== root.chapter.id) return;   // an older request
                root.pages = d.pages;
                root.setPage(root.pendingPage);
            }
        }
        onExited: root.pagesLoading = false
    }
    Process { id: prefetchP }
    Process {
        id: updatesP
        stdout: StdioCollector {
            onStreamFinished: {
                const d = root.parse(text);
                if (d.error) return;
                const fresh = [];
                st.follows = root.follows.map(f => {
                    const u = d[f.id];
                    if (!u || u.chapter === f.latest) return f;
                    fresh.push(f.title + (u.num ? " · Ch. " + u.num : ""));
                    return Object.assign({}, f, { latest: u.chapter, latestNum: u.num });
                });
                if (fresh.length)
                    Quickshell.execDetached(["notify-send", "-a", "Manga", "-i", "accessories-ebook-reader",
                                             fresh.length === 1 ? "New chapter" : fresh.length + " new chapters", fresh.join("\n")]);
            }
        }
    }
    Timer { interval: 3 * 3600 * 1000; running: true; repeat: true; triggeredOnStart: false; onTriggered: root.checkUpdates() }
    Timer { interval: 90 * 1000; running: true; onTriggered: { root.checkUpdates(); cleanP.running = true; } }
    Process { id: cleanP; command: [root.tool, "clean", "3000"] }

    FileView {
        path: Fx.stateDir + "/manga.json"
        blockLoading: true
        onAdapterUpdated: writeAdapter()
        onLoadFailed: (err) => { if (err === FileViewError.FileNotFound) writeAdapter(); }
        JsonAdapter {
            id: st
            property var follows: []
            property var progress: ({})
            property var read: ({})
            property string lang: "en"
            property string mode: "rtl"
            property bool spread: false
        }
    }

    Component.onCompleted: refreshLocal()

    IpcHandler {
        target: "manga"
        function updates(): void { root.checkUpdates(); }
        function open(id: string): void { Panels.show("manga"); root.openSeries(id); }
        function resume(id: string): void { root.resumeId(id); }
        function key(name: string): void { root.keyRequest(name); }
        function next(): void { if (root.readerOpen) root.next(root.spread && root.mode !== "scroll" ? 2 : 1); }
        function prev(): void { if (root.readerOpen) root.prev(root.spread && root.mode !== "scroll" ? 2 : 1); }
        function status(): string {
            return JSON.stringify({ local: root.local.length, follows: root.follows.length, reading: root.readerOpen,
                                    series: root.series ? root.series.title : "", page: root.page, pages: root.pages.length,
                                    error: root.error || root.readerError });
        }
    }
}
