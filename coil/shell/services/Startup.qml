pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Login intro bookkeeping: plays once per session (flag in $XDG_RUNTIME_DIR,
// which is wiped at logout), and tells the bar when to slide in.
Singleton {
    id: root
    readonly property string flag: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/coil/intro-shown"
    property bool playing: false
    property bool revealed: false

    FileView {
        id: seen
        path: root.flag
        blockLoading: true
        printErrors: false
        onLoaded: root.revealed = true                 // already played this session
        onLoadFailed: {
            if (Fx.intro) { root.playing = true; seen.setText("1"); }
            else { root.revealed = true; seen.setText("1"); }
        }
    }
    function finish() { playing = false; revealed = true; }

    IpcHandler {
        target: "intro"
        function play(): void { root.revealed = false; root.playing = true; }
        function state(): string { return JSON.stringify({ playing: root.playing, revealed: root.revealed }); }
    }
}
