pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris

// Now-playing state for the music windows (disk, EQ, lyrics).
//   quickshell -c coil ipc call music toggle disk|eq|lyrics
Singleton {
    id: root

    readonly property var player: Mpris.players.values.find(p => p.isPlaying) ?? Mpris.players.values[0] ?? null
    readonly property bool playing: player !== null && player.isPlaying
    readonly property string title: player ? player.trackTitle || "" : ""
    readonly property string artist: player ? player.trackArtist || "" : ""
    readonly property string art: player ? player.trackArtUrl || "" : ""
    readonly property real length: player && player.lengthSupported ? player.length : 0
    property real position: 0

    // which windows are open
    property bool diskOpen: false
    property bool eqOpen: false
    property bool lyricsOpen: false
    property bool onLock: false          // the lock screen shows the disc + lyrics too
    property bool cardOpen: false        // share card (SUPER+ALT+N)
    readonly property bool wantLyrics: lyricsOpen || onLock || cardOpen || (Fx.lyrics && playing)

    function toggle(name) {
        if (name === "disk") diskOpen = !diskOpen;
        else if (name === "eq") eqOpen = !eqOpen;
        else if (name === "lyrics") lyricsOpen = !lyricsOpen;
        else if (name === "card") cardOpen = !cardOpen;
    }

    // Mpris position isn't pushed to us; poll it while something needs it.
    Timer {
        interval: 200
        repeat: true
        running: root.player !== null && (root.wantLyrics || root.diskOpen || (Fx.crossfade && root.playing))
        onTriggered: {
            root.player.positionChanged();
            root.position = root.player.position;
        }
    }
    function seek(seconds) {
        if (player && player.canSeek) { player.position = seconds; position = seconds; }
    }

    // ── lyrics ────────────────────────────────────────────
    // state: "idle" | "loading" | "ready" | "none" | "error"
    property string lyricsState: "idle"
    property var lyrics: []          // [{t, text}], t = -1 for unsynced
    property bool lyricsSynced: false
    property string lyricsKey: ""
    readonly property string bin: Quickshell.shellDir + "/../bin/"

    readonly property string trackKey: artist + "\n" + title
    onTrackKeyChanged: if (wantLyrics) fetchLyrics()
    onWantLyricsChanged: if (wantLyrics && lyricsKey !== trackKey) fetchLyrics()
    Component.onCompleted: if (wantLyrics) fetchLyrics()     // after a shell reload

    function fetchLyrics() {
        lyricsKey = trackKey;
        lyrics = [];
        lyricsSynced = false;
        if (!title) { lyricsState = "idle"; return; }
        lyricsState = "loading";
        lyricsProc.running = false;
        lyricsProc.command = [bin + "coil-lyrics", artist, title, String(Math.round(length))];
        lyricsProc.running = true;
    }

    Process {
        id: lyricsProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const r = JSON.parse(text);
                    if (r.error) { root.lyricsState = "error"; return; }
                    root.lyrics = r.lines;
                    root.lyricsSynced = r.synced;
                    root.lyricsState = r.found && r.lines.length ? "ready" : "none";
                } catch (e) {
                    root.lyricsState = "error";
                }
            }
        }
    }

    // index of the line being sung right now (-1 before the first)
    readonly property int lyricIndex: {
        if (!lyricsSynced) return -1;
        let i = -1;
        for (let k = 0; k < lyrics.length; k++) {
            if (lyrics[k].t <= position + 0.25) i = k; else break;
        }
        return i;
    }

    IpcHandler {
        target: "music"
        function toggle(name: string): void { root.toggle(name); }
        function open(name: string): void {
            if (name === "disk") root.diskOpen = true;
            else if (name === "eq") root.eqOpen = true;
            else if (name === "lyrics") root.lyricsOpen = true;
        }
        function close(): void { root.diskOpen = false; root.eqOpen = false; root.lyricsOpen = false; }
        function relyrics(): void { root.fetchLyrics(); }
        function lyricsInfo(): string {
            return JSON.stringify({ state: root.lyricsState, synced: root.lyricsSynced, lines: root.lyrics.length,
                                    line: root.lyricIndex >= 0 ? root.lyrics[root.lyricIndex].text : "" });
        }
    }
}
