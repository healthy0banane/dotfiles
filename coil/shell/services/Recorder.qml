pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Screen recording (bin/coil-record): SUPER+ALT+R starts (pick an area) and
// stops. The bar shows a red timer while recording.
Singleton {
    id: root
    property string state: "idle"        // idle | picking | recording | converting
    property real started: 0
    property int seconds: 0
    property string lastMp4: ""
    property string lastGif: ""
    readonly property string bin: Quickshell.shellDir + "/../bin/coil-record"

    function toggle() {
        if (state === "recording") Quickshell.execDetached([bin, "stop"]);
        else if (state === "idle") { state = "picking"; proc.running = true; }
    }

    Process {
        id: proc
        command: [root.bin, "start"]
        stdout: SplitParser {
            onRead: (line) => {
                const [what, ...rest] = line.split(" ");
                if (what === "recording") { root.state = "recording"; root.started = Date.now(); root.seconds = 0; }
                else if (what === "converting") root.state = "converting";
                else if (what === "done") {
                    root.lastMp4 = rest[0]; root.lastGif = rest[1] === "-" ? "" : rest[1];
                    Quickshell.execDetached(["notify-send", "-a", "Coil", "-i", "media-record",
                        "Recording saved", root.lastMp4.split("/").pop() + (root.lastGif ? " + GIF" : "") + "\n~/Videos/coil"]);
                } else if (what === "error") {
                    Quickshell.execDetached(["notify-send", "-a", "Coil", "Recording failed", rest.join(" ")]);
                }
            }
        }
        onExited: root.state = "idle"
    }
    Timer {
        interval: 500
        repeat: true
        running: root.state === "recording"
        onTriggered: root.seconds = Math.floor((Date.now() - root.started) / 1000)
    }

    IpcHandler {
        target: "record"
        function toggle(): void { root.toggle(); }
        function stop(): void { if (root.state === "recording") Quickshell.execDetached([root.bin, "stop"]); }
    }
}
