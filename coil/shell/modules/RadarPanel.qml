import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.services
import qs.components

// Rain radar (SUPER+ALT+W): the last 2 hours of radar (RainViewer) over a map
// (Esri dark gray), and rain in the next 3 hours for your city (Open-Meteo, 15-minute steps).
// Every 10 minutes it checks; a notification when rain starts within ~45 minutes.
Overlay {
    id: root
    panel: "radar"
    cardWidth: Math.min(1100, (screen ? screen.width : 1600) * 0.62)
    cardHeight: Math.min(860, (screen ? screen.height : 1000) * 0.86)
    dim: 0.45

    property var rain: ({})
    property var frames: []              // [{ time, path }]
    property string host: ""
    property int frame: 0
    property int zoom: 7
    readonly property string tool: Quickshell.shellDir + "/../bin/coil-briefing"

    onShownChanged: if (shown) { rainProc.running = true; framesProc.running = true; }

    // ── data ─────────────────────────────────────────────
    Process {
        id: rainProc
        command: [root.tool, "rain"]
        stdout: StdioCollector { onStreamFinished: { try { root.rain = JSON.parse(text); root.alert(); } catch (e) {} } }
    }
    Process {
        id: framesProc
        command: ["curl", "-s", "--max-time", "15", "https://api.rainviewer.com/public/weather-maps.json"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(text);
                    root.host = d.host;
                    root.frames = (d.radar.past || []).concat(d.radar.nowcast || []);
                    root.frame = root.frames.length - 1;
                } catch (e) {}
            }
        }
    }
    Timer { interval: 600000; running: true; repeat: true; triggeredOnStart: true; onTriggered: rainProc.running = true }

    // notify once per rain spell
    FileView {
        path: Fx.stateDir + "/radar.json"
        blockLoading: true
        printErrors: false
        onAdapterUpdated: writeAdapter()
        onLoadFailed: (err) => { if (err === FileViewError.FileNotFound) writeAdapter(); }
        JsonAdapter { id: cfg; property real lastAlert: 0; property bool alerts: true }
    }
    function alert() {
        const s = rain.startsIn;
        if (!cfg.alerts || s === null || s === undefined || s > 45) return;
        if (Date.now() / 1000 - cfg.lastAlert < 3 * 3600) return;
        cfg.lastAlert = Date.now() / 1000;
        Quickshell.execDetached(["notify-send", "-a", "Weather", "-i", "weather-showers",
            (rain.snow ? "Snow" : "Rain") + (s <= 5 ? " starting now" : " in about " + s + " minutes"),
            rain.city + " · SUPER+ALT+W for the radar"]);
    }
    IpcHandler {
        target: "radar"
        function summary(): string {
            const r = root.rain;
            if (!r.city) return "I don't have the rain forecast yet";
            const what = r.snow ? "snow" : "rain";
            if (r.raining) return r.stopsIn !== null ? `It's raining in ${r.city}, it should stop in about ${r.stopsIn} minutes.` : `It's raining in ${r.city}, and it'll keep going for the next 3 hours.`;
            if (r.startsIn !== null) return `No ${what} yet, it should start in about ${r.startsIn} minutes.`;
            return `No ${what} in ${r.city} for the next 3 hours.`;
        }
    }

    // map maths (Web Mercator tiles)
    readonly property real cx: rain.lon !== undefined ? (rain.lon + 180) / 360 * Math.pow(2, zoom) : 0
    readonly property real cy: {
        if (rain.lat === undefined) return 0;
        const r = rain.lat * Math.PI / 180;
        return (1 - Math.log(Math.tan(r) + 1 / Math.cos(r)) / Math.PI) / 2 * Math.pow(2, zoom);
    }

    Timer {                                                  // play the radar loop
        interval: root.frame === root.frames.length - 1 ? 1600 : 450
        running: root.shown && root.frames.length > 1 && !playPause.paused
        repeat: true
        onTriggered: root.frame = (root.frame + 1) % root.frames.length
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 20
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            Column {
                Layout.fillWidth: true
                Txt {
                    text: root.rain.city ? (root.rain.raining ? (root.rain.snow ? "Snowing" : "Raining") + (root.rain.stopsIn !== null ? " · stops in ~" + root.rain.stopsIn + " min" : " for a while")
                        : root.rain.startsIn !== null ? (root.rain.snow ? "Snow" : "Rain") + " in ~" + root.rain.startsIn + " min"
                        : "Dry for the next 3 hours") : "…"
                    font.pixelSize: 24; font.bold: true
                }
                Txt { text: (root.rain.city || "") + (Briefing.weather.temp !== undefined ? " · " + Briefing.weather.temp + "° " + Briefing.weather.words : ""); color: Theme.subtext; font.pixelSize: 12 }
            }
            Chip { label: (cfg.alerts ? "● " : "○ ") + "rain alerts"; active: cfg.alerts; tint: active ? Theme.accent : Theme.subtext; onClicked: cfg.alerts = !cfg.alerts }
        }

        // ── next 3 hours, 15-minute steps (one series: mm of rain) ──
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 70
            readonly property var steps: root.rain.steps || []
            readonly property real peak: Math.max(1, ...steps.map(s => s.mm))
            Rectangle { y: 50; width: parent.width; height: 1; color: Theme.border }
            Row {
                anchors.fill: parent
                Repeater {
                    model: parent.parent.steps
                    Item {
                        required property var modelData
                        required property int index
                        width: parent.width / Math.max(1, parent.parent.steps.length)
                        height: parent.height
                        readonly property real h: modelData.mm > 0 ? Math.max(3, 46 * modelData.mm / parent.parent.peak) : 0
                        Rectangle {
                            x: 2; width: parent.width - 4                // 2px gap between bars
                            y: 50 - parent.h; height: parent.h
                            radius: Math.min(3, parent.h / 2)
                            color: Theme.info
                        }
                        Txt { visible: index % 4 === 0; y: 54; text: modelData.t; color: Theme.muted; font.pixelSize: 10 }
                        MouseArea { id: bh; anchors.fill: parent; hoverEnabled: true }
                        Rectangle {
                            visible: bh.containsMouse
                            y: -4; x: Math.min(parent.width, 0)
                            width: bt.implicitWidth + 10; height: 18; radius: 4; color: Theme.surface; border.color: Theme.border; z: 3
                            Txt { id: bt; anchors.centerIn: parent; text: parent.parent.modelData.t + "  " + parent.parent.modelData.mm + " mm"; font.pixelSize: 10 }
                        }
                    }
                }
            }
            Txt { anchors.centerIn: parent; anchors.verticalCenterOffset: -10; visible: !parent.steps.some(s => s.mm > 0); text: "no rain expected"; color: Theme.muted; font.pixelSize: 12 }
        }

        // ── map + radar ─────────────────────────────────
        Rectangle {
            id: map
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: Theme.radius + 2
            color: "#0e0e10"
            clip: true
            readonly property int ts: 256
            // tiles around the city: enough to cover the box
            readonly property var tiles: {
                if (!root.rain.city) return [];
                const out = [], nx = Math.ceil(width / ts / 2) + 1, ny = Math.ceil(height / ts / 2) + 1;
                const bx = Math.floor(root.cx), by = Math.floor(root.cy);
                for (let dx = -nx; dx <= nx; dx++) for (let dy = -ny; dy <= ny; dy++) out.push([bx + dx, by + dy]);
                return out;
            }
            Repeater {
                model: map.tiles
                Item {
                    required property var modelData
                    x: map.width / 2 + (modelData[0] - root.cx) * map.ts
                    y: map.height / 2 + (modelData[1] - root.cy) * map.ts
                    width: map.ts; height: map.ts
                    Image {
                        anchors.fill: parent
                        source: "https://server.arcgisonline.com/ArcGIS/rest/services/Canvas/World_Dark_Gray_Base/MapServer/tile/" + root.zoom + "/" + parent.modelData[1] + "/" + parent.modelData[0]
                        asynchronous: true
                    }
                    // every radar frame stays loaded; only the current one is visible (no flicker)
                    Repeater {
                        model: root.frames
                        Image {
                            required property var modelData
                            required property int index
                            anchors.fill: parent
                            visible: index === root.frame
                            opacity: 0.75
                            asynchronous: true
                            source: root.host ? root.host + modelData.path + "/256/" + root.zoom + "/" + parent.parent.modelData[0] + "/" + parent.parent.modelData[1] + "/2/1_1.png" : ""
                        }
                    }
                }
            }
            // you are here
            Rectangle { x: map.width / 2 - 6; y: map.height / 2 - 6; width: 12; height: 12; radius: 6; color: Theme.accent; border.color: "white"; border.width: 2 }
            Txt { x: map.width / 2 + 10; y: map.height / 2 - 8; text: root.rain.city || ""; font.pixelSize: 12; font.bold: true; style: Text.Outline; styleColor: "black" }

            Rectangle {
                id: playPause
                property bool paused: false
                anchors.left: parent.left; anchors.bottom: parent.bottom; anchors.margins: 12
                width: tl.implicitWidth + 40; height: 30; radius: 15
                color: Qt.rgba(0, 0, 0, 0.6)
                Txt {
                    id: tl
                    anchors.centerIn: parent
                    text: (playPause.paused ? "▶  " : "❚❚  ") + (root.frames[root.frame] ? Qt.formatTime(new Date(root.frames[root.frame].time * 1000), "HH:mm") : "")
                        + (root.frame === root.frames.length - 1 ? "  now" : "")
                    font.pixelSize: 12
                }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: playPause.paused = !playPause.paused }
            }
            Txt { anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 8; text: "radar: RainViewer · map: © Esri"; color: Theme.muted; font.pixelSize: 10 }
        }
    }
}
