pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Night light is the OpenRC user service `coil-nightlight` (hyprsunset under
// supervise-daemon). Coil only starts/stops it — and optionally on a schedule.
Singleton {
    id: root

    property bool enabled: false
    property bool scheduled: false  // off by default: hyprsunset can flicker on some AMD setups
    property int  startHour: 20
    property int  endHour: 7

    function setEnabled(on) {
        Quickshell.execDetached(["rc-service", "--user", "coil-nightlight", on ? "start" : "stop"]);
        enabled = on;
        poll.restart();
    }
    function toggle() { scheduled = false; setEnabled(!enabled); }

    function shouldBeOn() {
        const h = new Date().getHours();
        return startHour > endHour ? (h >= startHour || h < endHour)
                                   : (h >= startHour && h < endHour);
    }

    Process {
        id: status
        command: ["rc-service", "--user", "coil-nightlight", "status"]
        onExited: (code) => root.enabled = (code === 0)
    }
    Timer { id: poll; interval: 1200; onTriggered: status.running = true }

    Timer {
        interval: 60000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: {
            if (root.scheduled && root.shouldBeOn() !== root.enabled)
                root.setEnabled(root.shouldBeOn());
            else
                status.running = true;
        }
    }

    IpcHandler {
        target: "nightlight"
        function toggle(): void { root.toggle(); }
        function on(): void { root.scheduled = false; root.setEnabled(true); }
        function off(): void { root.scheduled = false; root.setEnabled(false); }
        function auto(): void { root.scheduled = true; root.setEnabled(root.shouldBeOn()); }
    }
}
