import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.components

// Login intro (Fx.intro, once per session; replay: `coil ipc call intro play`):
// the coil spiral draws itself in the accent colour, "coil" pops in, a ring
// bursts out and the screen fades to the wallpaper while the bar slides in.
Variants {
    model: Startup.playing ? Quickshell.screens : []
    delegate: Component {
        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "coil-intro"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            readonly property bool main: modelData === Hypr.focusedScreen
            property real draw: 0          // spiral progress
            property real letters: 0       // 0..4 letters shown
            property real burst: 0
            property real fade: 1          // background

            Rectangle { anchors.fill: parent; color: Theme.base; opacity: win.fade }

            Item {
                anchors.centerIn: parent
                width: 420; height: 420
                opacity: Math.min(1, win.fade * 1.6)
                scale: 1 + win.burst * 0.08

                // the spiral
                Canvas {
                    id: spiral
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 40
                    width: 220; height: 220
                    property real p: win.draw
                    onPChanged: requestPaint()
                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.reset();
                        const cx = width / 2, cy = height / 2, turns = 3.2, steps = 240;
                        const n = Math.floor(steps * p);
                        ctx.lineWidth = 7;
                        ctx.lineCap = "round";
                        for (let i = 1; i <= n; i++) {
                            const t0 = (i - 1) / steps, t1 = i / steps;
                            const a0 = t0 * turns * 2 * Math.PI, a1 = t1 * turns * 2 * Math.PI;
                            const r0 = 8 + t0 * 92, r1 = 8 + t1 * 92;
                            ctx.strokeStyle = Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.35 + 0.65 * t1);
                            ctx.beginPath();
                            ctx.moveTo(cx + Math.cos(a0) * r0, cy + Math.sin(a0) * r0);
                            ctx.lineTo(cx + Math.cos(a1) * r1, cy + Math.sin(a1) * r1);
                            ctx.stroke();
                        }
                        // glowing head of the line
                        if (n > 0 && p < 1) {
                            const t = n / steps, a = t * turns * 2 * Math.PI, r = 8 + t * 92;
                            ctx.fillStyle = Theme.text;
                            ctx.beginPath();
                            ctx.arc(cx + Math.cos(a) * r, cy + Math.sin(a) * r, 6, 0, 2 * Math.PI);
                            ctx.fill();
                        }
                    }
                }

                // the word
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 290
                    spacing: 6
                    Repeater {
                        model: ["c", "o", "i", "l"]
                        Txt {
                            required property string modelData
                            required property int index
                            readonly property real k: Math.max(0, Math.min(1, win.letters - index))
                            text: modelData
                            font.pixelSize: 64
                            font.bold: true
                            font.letterSpacing: 4
                            color: Theme.text
                            opacity: k
                            transform: Translate { y: (1 - k) * 26 }
                            scale: 0.7 + 0.3 * k
                        }
                    }
                }
                Txt {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 380
                    text: {
                        const h = new Date().getHours();
                        return (h < 5 ? "good night" : h < 12 ? "good morning" : h < 18 ? "good afternoon" : "good evening")
                             + ", " + (Quickshell.env("USER") || "friend");
                    }
                    font.pixelSize: 15
                    color: Theme.subtext
                    opacity: Math.max(0, Math.min(1, win.letters - 3.5)) * 2
                }

                // ring burst
                Rectangle {
                    anchors.centerIn: spiral
                    width: 220 + win.burst * 900
                    height: width
                    radius: width / 2
                    color: "transparent"
                    border.width: 3
                    border.color: Theme.accent
                    opacity: win.burst > 0 ? 1 - win.burst : 0
                }
            }

            SequentialAnimation {
                running: true
                PauseAnimation { duration: 250 }
                NumberAnimation { target: win; property: "draw"; to: 1; duration: 1300; easing.type: Easing.InOutCubic }
                NumberAnimation { target: win; property: "letters"; to: 4.5; duration: 700; easing.type: Easing.OutCubic }
                PauseAnimation { duration: 450 }
                ParallelAnimation {
                    NumberAnimation { target: win; property: "burst"; to: 1; duration: 900; easing.type: Easing.OutCubic }
                    NumberAnimation { target: win; property: "fade"; to: 0; duration: 900; easing.type: Easing.InOutQuad }
                    ScriptAction { script: if (win.main) Startup.revealed = true }
                }
                ScriptAction { script: if (win.main) Startup.finish() }
            }
        }
    }
}
