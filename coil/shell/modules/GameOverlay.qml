import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.services
import qs.components

// Game overlay (SUPER+SHIFT+H): a small see-through box over everything, clicks
// pass through it. CPU / GPU load + temperatures, VRAM, RAM, the time, the song
// that's playing and the last Discord message. Shows on its own while a game
// runs ("auto"); FPS is shown by MangoHud inside the game, if it's installed.
PanelWindow {
    id: root
    screen: Hypr.focusedScreen
    visible: on
    color: "transparent"
    anchors.top: true
    anchors.left: true
    margins.top: Theme.barHeight + 12
    margins.left: 12
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "coil-game-overlay"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {}                                    // click-through
    implicitWidth: 250
    implicitHeight: box.implicitHeight

    readonly property bool on: cfg.mode === "on" || (cfg.mode === "auto" && Games.playing)
    property var s: ({})

    FileView {
        path: Fx.stateDir + "/game-overlay.json"
        blockLoading: true
        onAdapterUpdated: writeAdapter()
        onLoadFailed: (err) => { if (err === FileViewError.FileNotFound) writeAdapter(); }
        JsonAdapter { id: cfg; property string mode: "auto" }     // auto | on | off
    }
    Process {
        running: root.on
        command: [Quickshell.shellDir + "/../bin/coil-stats", "--watch", "1"]
        stdout: SplitParser { onRead: (line) => { try { root.s = JSON.parse(line); } catch (e) {} } }
    }
    IpcHandler {
        target: "overlay"
        // toggle: off ↔ on (from auto: whatever it isn't showing right now)
        function toggle(): void { cfg.mode = root.on ? "off" : "on"; }
        function auto(): void { cfg.mode = "auto"; }
        function mode(): string { return cfg.mode; }
    }

    readonly property var discord: {
        const l = Notifs.list.filter(n => /discord|vesktop|webcord/i.test(n.appName || n.desktopEntry || ""));
        return l.length ? l[l.length - 1] : null;
    }
    function gb(b) { return (b / 1073741824).toFixed(1); }
    function heat(t, warm, hot) { return t >= hot ? Theme.danger : t >= warm ? Theme.warn : Theme.text; }

    component Stat: RowLayout {
        property string label
        property string value
        property string extra
        property color tint: Theme.text
        spacing: 6
        Txt { text: parent.label; color: Theme.muted; font.pixelSize: 11; Layout.preferredWidth: 34 }
        Txt { text: parent.value; color: parent.tint; font.pixelSize: 13; font.bold: true; Layout.preferredWidth: 50 }
        Txt { text: parent.extra; color: Theme.subtext; font.pixelSize: 11; Layout.fillWidth: true; elide: Text.ElideRight }
    }

    Rectangle {
        id: box
        width: parent.width
        implicitHeight: col.implicitHeight + 20
        radius: 12
        color: Qt.rgba(0, 0, 0, 0.55)
        border.color: Qt.rgba(1, 1, 1, 0.08)
        ColumnLayout {
            id: col
            x: 12; y: 10
            width: parent.width - 24
            spacing: 3
            RowLayout {
                Layout.fillWidth: true
                Txt { id: clock; text: Qt.formatTime(new Date(), "HH:mm"); font.pixelSize: 18; font.bold: true; Layout.fillWidth: true
                      Timer { interval: 5000; running: root.on; repeat: true; triggeredOnStart: true; onTriggered: clock.text = Qt.formatTime(new Date(), "HH:mm") } }
                Txt { text: Games.running.length ? "🎮" : ""; font.pixelSize: 13 }
            }
            Stat { label: "CPU"; value: (root.s.cpu ?? "–") + "%"; tint: root.heat(root.s.cpuTemp || 0, 80, 90)
                   extra: (root.s.cpuTemp ?? "–") + "°  " + ((root.s.cpuMhz || 0) / 1000).toFixed(1) + " GHz" }
            Stat { label: "GPU"; value: (root.s.gpu ?? "–") + "%"; tint: root.heat(root.s.gpuHot || 0, 90, 100)
                   extra: (root.s.gpuTemp ?? "–") + "° (hot " + (root.s.gpuHot ?? "–") + "°)" + (root.s.gpuWatts ? "  " + root.s.gpuWatts + " W" : "") }
            Stat { label: "VRAM"; value: (root.s.gpuMem ?? "–") + "%"; extra: root.s.vram ? root.gb(root.s.vram) + " / " + root.gb(root.s.vramTotal) + " GB" : "" }
            Stat { label: "RAM"; value: (root.s.ram ?? "–") + "%"; extra: root.s.ramUsed ? root.gb(root.s.ramUsed) + " / " + root.gb(root.s.ramTotal) + " GB" : "" }
            Rectangle { Layout.fillWidth: true; height: 1; color: Qt.rgba(1, 1, 1, 0.08); visible: Music.title !== "" || !!root.discord; Layout.topMargin: 4; Layout.bottomMargin: 2 }
            Txt {
                visible: Music.title !== ""
                Layout.fillWidth: true
                text: (Music.playing ? "♪ " : "❚❚ ") + Music.title
                color: Theme.subtext; font.pixelSize: 11; elide: Text.ElideRight
            }
            Txt {
                visible: !!root.discord
                Layout.fillWidth: true
                text: root.discord ? "💬 " + root.discord.summary + (root.discord.body ? ": " + root.discord.body.replace(/\s+/g, " ") : "") : ""
                color: Theme.subtext; font.pixelSize: 11; elide: Text.ElideRight
            }
        }
    }
}
