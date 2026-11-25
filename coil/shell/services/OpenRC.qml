pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Polls OpenRC (system + user instance) and exposes service state.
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

    function refresh() {
        sysProc.running = true;
        userProc.running = true;
        crashProc.running = true;
        rlProc.running = true;
        availProc.running = true;
    }

    // user services: no privileges needed
    function userAction(name, action) {
        Quickshell.execDetached(["rc-service", "--user", name, action]);
        settle.restart();
    }
    // system services: polkit prompt via pkexec
    function systemAction(name, action) {
        Quickshell.execDetached(["pkexec", "rc-service", name, action]);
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
        command: ["rc-status", "-s"]
        stdout: StdioCollector { onStreamFinished: root.systemServices = root.parseStatus(text) }
    }
    Process {
        id: userProc
        command: ["rc-status", "--user", "-s"]
        stdout: StdioCollector { onStreamFinished: root.userServices = root.parseStatus(text) }
    }
    // `rc-status --crashed` run as a normal user reports false positives for
    // daemons whose pidfile sits in a root-only dir (e.g. /run/chrony), because
    // it can't read the pidfile. Drop any "crashed" service whose daemon is
    // demonstrably still running.
    Process {
        id: crashProc
        command: ["sh", "-c",
            "for s in $(rc-status --crashed); do pgrep -x \"$s\" >/dev/null || echo \"$s\"; done"]
        stdout: StdioCollector {
            onStreamFinished: root.crashed = text.split("\n").map(s => s.trim()).filter(s => s.length)
        }
    }
    Process {
        id: rlProc
        command: ["rc-status", "-f", "ini", "default"]
        stdout: StdioCollector {
            onStreamFinished: root.defaultRunlevel = text.split("\n")
                .map(l => l.split("=")[0].trim())
                .filter(s => s.length && !s.startsWith("["))
        }
    }
    Process {
        id: availProc
        command: ["rc-service", "--user", "-l"]
        stdout: StdioCollector {
            onStreamFinished: root.userAvailable = text.split("\n").map(s => s.trim()).filter(s => s.length)
        }
    }

    // refresh a moment after an action so the new state shows up
    Timer { id: settle; interval: 900; onTriggered: root.refresh() }
    Timer {
        interval: 5000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: root.refresh()
    }
}
