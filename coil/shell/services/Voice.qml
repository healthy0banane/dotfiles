pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Voice control state (SUPER+Y), from the coil-voice daemon. It writes a
// small JSON status file to $XDG_RUNTIME_DIR/coil; this watches it.
Singleton {
    id: root

    readonly property string tool: Quickshell.shellDir + "/../bin/coil-voice"
    property var data: ({})
    readonly property bool running: !!data.state && data.state !== "off"
    readonly property string state: data.state || "off"        // loading | idle | listening | thinking | confirm | done
    readonly property real level: data.level || 0
    readonly property string heard: data.text || ""
    readonly property string reply: data.reply || ""
    readonly property bool ok: data.ok !== false
    readonly property bool wake: !!data.wake
    readonly property bool gaming: !!data.gaming                 // gaming mode: "hey coil" is paused
    readonly property bool wakeLive: wake && !gaming             // mic open for the wake word
    readonly property bool viaClaude: data.via === "claude"      // the sentence was sent to Claude to understand it
    readonly property bool followup: !!data.followup             // listening for a follow-up after an answer
    // "done" stays on screen for a moment
    property bool recent: false

    function listen() { Quickshell.execDetached([tool, "listen"]); }
    function cancel() { Quickshell.execDetached([tool, "cancel"]); }
    function toggleWake() { Quickshell.execDetached([tool, "wake", "toggle"]); }
    function setGaming(on) { Quickshell.execDetached([tool, "gaming", on ? "on" : "off"]); }

    FileView {
        id: fv
        path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/coil/voice-state.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try { root.data = JSON.parse(text()); } catch (e) { return; }
            if (root.data.state === "done") {
                hold.interval = Math.min(12000, 3200 + (root.data.reply || "").length * 45);
                root.recent = true;
                hold.restart();
            }
            else if (root.data.state === "listening" || root.data.state === "thinking") { root.recent = false; hold.stop(); }
        }
        onLoadFailed: root.data = ({})
    }
    Timer { id: hold; interval: 3200; onTriggered: root.recent = false }

    IpcHandler {
        target: "voice"
        function listen(): void { root.listen(); }
        function wake(): void { root.toggleWake(); }
        function gaming(): void { root.setGaming(!root.gaming); }
        function status(): string { return JSON.stringify(root.data); }
    }
}
