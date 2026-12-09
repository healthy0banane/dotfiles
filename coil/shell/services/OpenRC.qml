pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Polls the init system (OpenRC on Gentoo, systemd on Arch; via bin/coil-svc) and
// exposes service state. The name stays OpenRC for the modules that use it.
Singleton {
    id: root

    // [{ name, state }]
    property var systemServices: []
    property var userServices: []
    property var crashed: []          // system service names
    property var defaultRunlevel: []  // system services in "default"
    property var userAvailable: []    // every user init script

    readonly property int crashedCount: crashed.length
    readonly property int userStarted: userServices.filter(s => s.state === "started").length

    function parseStatus(text) {
        const out = [];
        const seen = {};
        for (const line of text.split("\n")) {
            const m = line.match(/^\s*(\S+)\s+\[\s*([a-z ]+?)\s*\]/);
            if (m && !seen[m[1]]) { seen[m[1]] = true; out.push({ name: m[1], state: m[2] }); }
        }
        return out.sort((a, b) => a.name.localeCompare(b.name));
    }

    property string manager: ""       // openrc | systemd

    function refresh() { if (!listProc.running) listProc.running = true; }

    // user services: no privileges needed
    function userAction(name, action) {
        Quickshell.execDetached([Distro.svcTool, action, name]);
        settle.restart();
    }
    // system services: polkit prompt via pkexec
    function systemAction(name, action) {
        Quickshell.execDetached([Distro.svcTool, "--system", action, name]);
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

    // bin/coil-svc list: the same JSON from OpenRC (rc-status) and systemd (systemctl)
    Process {
        id: listProc
        command: [Distro.svcTool, "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(text);
                    root.manager = d.manager;
                    root.systemServices = d.system;
                    root.userServices = d.user;
                    root.crashed = d.crashed;
                    root.defaultRunlevel = d.enabled;
                    root.userAvailable = d.userAvailable;
                } catch (e) {}
            }
        }
    }

    // refresh a moment after an action so the new state shows up
    Timer { id: settle; interval: 900; onTriggered: root.refresh() }
    Timer {
        interval: 5000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: root.refresh()
    }
}
