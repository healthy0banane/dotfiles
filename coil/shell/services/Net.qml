pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// NetworkManager via nmcli (you run NetworkManager under OpenRC).
Singleton {
    id: root

    property string kind: "none"   // ethernet | wifi | none
    property string name: ""
    property int    signal: 0
    property bool   wifiEnabled: true

    function glyph() {
        if (kind === "ethernet") return "⇅";
        if (kind === "wifi") return signal > 66 ? "◉" : signal > 33 ? "◎" : "○";
        return "⨯";
    }

    function toggleWifi() {
        Quickshell.execDetached(["nmcli", "radio", "wifi", wifiEnabled ? "off" : "on"]);
        wifiEnabled = !wifiEnabled;
    }

    Process {
        id: dev
        command: ["nmcli", "-t", "-f", "TYPE,STATE,CONNECTION", "device"]
        stdout: StdioCollector {
            onStreamFinished: {
                let k = "none", n = "";
                for (const l of text.split("\n")) {
                    const [type, state, ...conn] = l.split(":");
                    if (state !== "connected") continue;
                    if (type === "ethernet") { k = "ethernet"; n = conn.join(":"); break; }
                    if (type === "wifi" && k === "none") { k = "wifi"; n = conn.join(":"); }
                }
                root.kind = k; root.name = n;
                if (k === "wifi") wifi.running = true;
            }
        }
    }
    Process {
        id: wifi
        command: ["nmcli", "-t", "-f", "ACTIVE,SIGNAL", "device", "wifi"]
        stdout: StdioCollector {
            onStreamFinished: {
                for (const l of text.split("\n"))
                    if (l.startsWith("yes:")) root.signal = parseInt(l.split(":")[1]) || 0;
            }
        }
    }
    Process {
        id: radio
        command: ["nmcli", "radio", "wifi"]
        stdout: StdioCollector { onStreamFinished: root.wifiEnabled = text.trim() === "enabled" }
    }

    Timer {
        interval: 8000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: { dev.running = true; radio.running = true; }
    }
}
