pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Clipboard history (bin/coil-clip). The watcher runs as long as the shell
// does; the list is reloaded each time the panel opens.
Singleton {
    id: root
    readonly property string bin: Quickshell.shellDir + "/../bin/coil-clip"
    property var entries: []

    Process {
        id: watcher
        running: true
        command: [root.bin, "watch"]
        onExited: restart.start()                  // wl-paste can die with the compositor session
    }
    Timer { id: restart; interval: 3000; onTriggered: watcher.running = true }

    function refresh() { lister.running = true; }
    Process {
        id: lister
        command: [root.bin, "list"]
        stdout: StdioCollector { onStreamFinished: { try { root.entries = JSON.parse(text); } catch (e) { root.entries = []; } } }
    }
    function copy(file) { Quickshell.execDetached([bin, "copy", file]); }
    function remove(file) {
        entries = entries.filter(e => e.file !== file);
        Quickshell.execDetached([bin, "delete", file]);
    }
    function clear() { entries = []; Quickshell.execDetached([bin, "clear"]); }
}
