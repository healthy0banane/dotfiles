pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Polls systemd (system + user manager) and exposes service state.
// States are mapped to the ones the panel knows: started, stopped,
// starting, stopping, crashed (= failed).
Singleton {
    id: root

    // [{ name, state }]
    property var systemServices: []
    property var userServices: []
    property var crashed: []          // failed system service names
    property var defaultRunlevel: []  // enabled system services
    property var userAvailable: []    // every user service unit file

    readonly property int crashedCount: crashed.length
    readonly property int userStarted: userServices.filter(s => s.state === "started").length

    function mapState(active) {
        switch (active) {
        case "active":       return "started";
        case "reloading":    return "started";
        case "failed":       return "crashed";
        case "activating":   return "starting";
        case "deactivating": return "stopping";
        default:             return "stopped";
        }
    }

    // `systemctl list-units --plain --no-legend`: UNIT LOAD ACTIVE SUB DESCRIPTION
    function parseUnits(text) {
        const out = [];
        for (const line of text.split("\n")) {
            const f = line.trim().split(/\s+/);
            if (f.length < 4 || !f[0].endsWith(".service") || f[1] !== "loaded") continue;
            out.push({ name: f[0].slice(0, -8), state: mapState(f[2]) });
        }
        return out.sort((a, b) => a.name.localeCompare(b.name));
    }
    // first column of a unit list, ".service" stripped, templates skipped
    function names(text) {
        return text.split("\n").map(l => l.trim().split(/\s+/)[0])
            .filter(n => n && n.endsWith(".service") && !n.endsWith("@.service"))
            .map(n => n.slice(0, -8));
    }

    function refresh() {
        sysProc.running = true;
        userProc.running = true;
        crashProc.running = true;
        enabledProc.running = true;
        availProc.running = true;
    }

    // user services: no privileges needed
    function userAction(name, action) {
        Quickshell.execDetached(["systemctl", "--user", action, name + ".service"]);
        settle.restart();
    }
    // system services: polkit prompt via pkexec
    function systemAction(name, action) {
        Quickshell.execDetached(["pkexec", "systemctl", action, name + ".service"]);
        settle.restart();
    }

    function stateColor(state) {
        switch (state) {
        case "started":  return Theme.ok;
        case "crashed":  return Theme.danger;
        case "starting":
        case "stopping": return Theme.warn;
        case "inactive": return Theme.accent2;
        default:         return Theme.muted;
        }
    }

    Process {
        id: sysProc
        command: ["systemctl", "list-units", "--type=service", "--all", "--plain", "--no-legend", "--no-pager"]
        stdout: StdioCollector { onStreamFinished: root.systemServices = root.parseUnits(text) }
    }
    Process {
        id: userProc
        command: ["systemctl", "--user", "list-units", "--type=service", "--all", "--plain", "--no-legend", "--no-pager"]
        stdout: StdioCollector { onStreamFinished: root.userServices = root.parseUnits(text) }
    }
    Process {
        id: crashProc
        command: ["systemctl", "list-units", "--type=service", "--state=failed", "--plain", "--no-legend", "--no-pager"]
        stdout: StdioCollector { onStreamFinished: root.crashed = root.names(text) }
    }
    Process {
        id: enabledProc
        command: ["systemctl", "list-unit-files", "--type=service", "--state=enabled", "--plain", "--no-legend", "--no-pager"]
        stdout: StdioCollector { onStreamFinished: root.defaultRunlevel = root.names(text) }
    }
    Process {
        id: availProc
        command: ["systemctl", "--user", "list-unit-files", "--type=service", "--plain", "--no-legend", "--no-pager"]
        stdout: StdioCollector { onStreamFinished: root.userAvailable = root.names(text) }
    }

    // refresh a moment after an action so the new state shows up
    Timer { id: settle; interval: 900; onTriggered: root.refresh() }
    Timer {
        interval: 5000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: root.refresh()
    }
}
