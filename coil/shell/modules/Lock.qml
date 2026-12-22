import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam
import qs.services

// Coil's lock screen: blurred wallpaper, the spinning disc, the current lyric
// line, and your password. Unlocks through PAM (/etc/pam.d/hyprlock → login).
//   quickshell -c coil ipc call lock lock      (SUPER+L, power menu)
//   quickshell -c coil ipc call lock preview   (a harmless window version)
// If the shell ever dies while locked, Hyprland keeps the session locked;
// from a TTY run `WAYLAND_DISPLAY=wayland-1 hyprlock` (allow_session_lock_restore
// is on in coil.lua), then unlock that.
Scope {
    id: root

    property bool locked: false
    property bool previewOpen: false
    property string buffer: ""           // typed password
    property string phase: ""            // "" | "checking" | "wrong"

    Binding { target: Music; property: "onLock"; value: root.locked || root.previewOpen }

    function lock() {
        buffer = "";
        phase = "";
        locked = true;
    }
    function type(text) {
        if (phase === "checking") return;
        if (phase === "wrong") phase = "";
        buffer += text;
    }
    function backspace() { if (phase !== "checking") buffer = buffer.slice(0, -1); }
    function clear() { if (phase !== "checking") { buffer = ""; phase = ""; } }
    function submit() {
        if (!locked || !buffer || phase === "checking") return;
        phase = "checking";
        if (!pam.start()) { phase = "wrong"; buffer = ""; }
    }

    // hyprlock's PAM file, or login (what it includes) when hyprlock isn't installed:
    // PAM refuses every password for a service it has no file for
    property string pamConfig: "hyprlock"
    Process {
        running: true
        command: ["test", "-e", "/etc/pam.d/hyprlock"]
        onExited: (code) => { if (code !== 0) root.pamConfig = "login"; }
    }

    PamContext {
        id: pam
        config: root.pamConfig
        onPamMessage: if (responseRequired) respond(root.buffer)
        onCompleted: (result) => {
            root.buffer = "";
            if (result === PamResult.Success) {
                root.phase = "";
                root.locked = false;
            } else {
                root.phase = "wrong";
            }
        }
        onError: { root.buffer = ""; root.phase = "wrong"; }
    }

    WlSessionLock {
        id: session
        locked: root.locked
        WlSessionLockSurface {
            color: Theme.base
            LockScreen { anchors.fill: parent; lock: root }
        }
    }

    // window version for looking at it without locking anything
    LazyLoader {
        active: root.previewOpen
        FloatingWindow {
            title: "Coil Lock Preview"
            implicitWidth: 1280
            implicitHeight: 800
            color: Theme.base
            onClosed: root.previewOpen = false
            LockScreen { anchors.fill: parent; lock: root; preview: true }
        }
    }

    IpcHandler {
        target: "lock"
        function lock(): void { root.lock(); }
        function preview(): void { root.previewOpen = !root.previewOpen; }
        function locked(): bool { return root.locked; }
    }
}
