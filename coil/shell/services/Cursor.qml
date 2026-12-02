pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Global mouse position, polled from Hyprland's socket (~20×/s) while
// something needs it (wallpaper parallax, the pet).
Singleton {
    id: root
    property real x: 0
    property real y: 0
    readonly property bool wanted: Fx.parallax || Fx.pet

    Timer {
        interval: 50
        repeat: true
        running: root.wanted
        onTriggered: if (!sock.connected) sock.connected = true
    }
    Socket {
        id: sock
        path: Quickshell.env("XDG_RUNTIME_DIR") + "/hypr/" + Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") + "/.socket.sock"
        onConnectedChanged: if (connected) { write("cursorpos"); flush(); }
        parser: SplitParser {
            splitMarker: ""
            onRead: (data) => {
                const m = data.match(/(-?\d+(?:\.\d+)?),\s*(-?\d+(?:\.\d+)?)/);
                if (m) { root.x = parseFloat(m[1]); root.y = parseFloat(m[2]); }
                sock.connected = false;
            }
        }
    }

    IpcHandler {
        target: "cursor"
        function pos(): string { return root.x + "," + root.y; }
    }
}
