import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Mpris
import Quickshell.Services.SystemTray
import Quickshell.Services.UPower
import qs.services
import qs.components

// Floating bar: islands ("scales") along the top edge.
PanelWindow {
    id: bar
    anchors { top: true; left: true; right: true }
    implicitHeight: Theme.barHeight
    color: "transparent"
    WlrLayershell.namespace: "coil-bar"
    WlrLayershell.layer: WlrLayer.Top

    readonly property var player: Mpris.players.values.find(p => p.isPlaying) ?? Mpris.players.values[0] ?? null

    // ── left ──────────────────────────────────────────────
    Row {
        opacity: Startup.revealed ? 1 : 0
        transform: Translate { y: Startup.revealed ? 0 : -Theme.barHeight; Behavior on y { NumberAnimation { duration: 650; easing.type: Easing.OutBack } } }
        Behavior on opacity { NumberAnimation { duration: 650 } }
        anchors.left: parent.left
        anchors.leftMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.gap

        Island {
            padding: 6
            Chip {
                glyph: "◈"
                tint: Theme.accent
                active: Panels.open === "launcher"
                onClicked: (m) => m.button === Qt.RightButton ? Panels.toggle("power") : Panels.toggle("launcher")
            }
        }
        Island { Workspaces { screen: bar.screen } }
        Island {
            visible: OpenRC.crashedCount > 0 || OpenRC.userServices.length > 0
            padding: 6
            Chip {
                glyph: OpenRC.crashedCount > 0 ? "⚠" : "⚙"
                label: OpenRC.crashedCount > 0 ? OpenRC.crashedCount + " crashed" : (OpenRC.manager === "systemd" ? "svc " : "rc ") + OpenRC.userStarted
                tint: OpenRC.crashedCount > 0 ? Theme.danger : Theme.subtext
                active: Panels.open === "services"
                onClicked: Panels.toggle("services")
            }
        }
    }

    // ── center ────────────────────────────────────────────
    Row {
        opacity: Startup.revealed ? 1 : 0
        transform: Translate { y: Startup.revealed ? 0 : -Theme.barHeight; Behavior on y { NumberAnimation { duration: 850; easing.type: Easing.OutBack } } }
        Behavior on opacity { NumberAnimation { duration: 850 } }
        anchors.centerIn: parent
        spacing: Theme.gap

        // recording (SUPER+ALT+R): click to stop
        Island {
            visible: Recorder.state === "recording" || Recorder.state === "converting"
            padding: 8
            border.color: Qt.alpha(Theme.danger, 0.6)
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 10; height: 10; radius: 5
                color: Theme.danger
                SequentialAnimation on opacity {
                    running: Recorder.state === "recording"
                    loops: Animation.Infinite
                    NumberAnimation { to: 0.25; duration: 600 }
                    NumberAnimation { to: 1; duration: 600 }
                }
            }
            Chip {
                label: Recorder.state === "converting" ? "making GIF…"
                     : Math.floor(Recorder.seconds / 60) + ":" + ("0" + Recorder.seconds % 60).slice(-2)
                tint: Theme.danger
                onClicked: Recorder.toggle()
            }
        }

        Island {
            visible: bar.player !== null && bar.player.trackTitle !== ""
            padding: 8
            Chip {
                glyph: bar.player && bar.player.isPlaying ? "⏸" : "⏵"
                tint: Theme.accent2
                onClicked: if (bar.player) bar.player.togglePlaying()
            }
            Txt {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, 260)
                text: bar.player ? (bar.player.trackTitle + (bar.player.trackArtist ? "  ·  " + bar.player.trackArtist : "")) : ""
                color: Theme.subtext
                MouseArea { anchors.fill: parent; onClicked: Panels.toggle("hub") }
            }
        }
        Island {
            padding: 14
            SystemClock { id: clock; precision: SystemClock.Minutes }
            Txt {
                anchors.verticalCenter: parent.verticalCenter
                text: Qt.formatDateTime(clock.date, "ddd dd MMM")
                color: Theme.subtext
            }
            Txt {
                anchors.verticalCenter: parent.verticalCenter
                text: Qt.formatDateTime(clock.date, "HH:mm")
                font.bold: true
                font.pixelSize: 18
                color: Theme.accent
            }
        }
        // voice: shown while "hey coil" is on (the mic is open) or while listening
        Island {
            visible: Voice.wakeLive || Voice.state === "listening" || Voice.state === "thinking"
            padding: 8
            border.color: Voice.state === "listening" ? Qt.alpha(Theme.accent, 0.8) : Theme.border
            Chip {
                glyph: "🎙"
                label: Voice.state === "listening" ? "listening" : Voice.state === "thinking" ? "…" : "hey coil"
                tint: Voice.state === "listening" ? Theme.accent : Theme.subtext
                onClicked: Voice.state === "listening" ? Voice.cancel() : Voice.toggleWake()
            }
        }
        // trading bot: today's P/L (click for the dashboard, SUPER+T)
        Island {
            visible: Trading.badge && Trading.ok
            padding: 8
            border.color: Trading.halted ? Qt.alpha(Theme.danger, 0.7) : Theme.border
            Chip {
                glyph: Trading.dayPl > 0 ? "▲" : Trading.dayPl < 0 ? "▼" : "▲"
                label: (Trading.alert ? "⚠ " : "") + Trading.pct(Trading.dayPct, true)
                tint: Trading.halted ? Theme.danger
                    : Trading.dayPl > 0 ? Theme.ok : Trading.dayPl < 0 ? Theme.danger : Theme.subtext
                onClicked: Panels.toggle("trading")
            }
        }
    }

    // ── right ─────────────────────────────────────────────
    Row {
        opacity: Startup.revealed ? 1 : 0
        transform: Translate { y: Startup.revealed ? 0 : -Theme.barHeight; Behavior on y { NumberAnimation { duration: 1050; easing.type: Easing.OutBack } } }
        Behavior on opacity { NumberAnimation { duration: 1050 } }
        anchors.right: parent.right
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.gap

        Island {
            visible: SystemTray.items.values.length > 0
            padding: 8
            spacing: 6
            Repeater {
                model: SystemTray.items
                delegate: Item {
                    id: trayItem
                    required property var modelData
                    width: 26; height: 26
                    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
                    Image {
                        anchors.fill: parent
                        source: trayItem.modelData.icon
                        sourceSize: Qt.size(26, 26)
                        smooth: true
                    }
                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: (m) => {
                            if (m.button === Qt.RightButton || trayItem.modelData.onlyMenu) {
                                const p = trayItem.mapToItem(null, 0, trayItem.height + 6);
                                trayItem.modelData.display(bar, p.x, p.y);
                            } else trayItem.modelData.activate();
                        }
                    }
                }
            }
        }

        Island {
            padding: 6
            spacing: 2
            Chip {
                glyph: Notifs.dnd ? "🔕" : "🔔"
                label: Notifs.count > 0 ? String(Notifs.count) : ""
                tint: Notifs.dnd ? Theme.muted : Theme.text
                onClicked: (m) => m.button === Qt.RightButton ? (Notifs.dnd = !Notifs.dnd) : Panels.toggle("hub")
            }
            Chip {
                glyph: NightLight.enabled ? "☾" : "☼"
                active: NightLight.enabled
                onClicked: NightLight.toggle()
            }
            Chip {
                glyph: Net.glyph()
                label: Net.kind === "wifi" ? Net.signal + "%" : ""
                tint: Net.kind === "none" ? Theme.danger : Theme.text
                onClicked: Panels.toggle("hub")
            }
            Chip {
                glyph: Audio.glyph()
                label: Math.round(Audio.volume * 100) + "%"
                tint: Audio.muted ? Theme.muted : Theme.text
                onClicked: (m) => m.button === Qt.RightButton ? Audio.toggleMute() : Panels.toggle("hub")
                onWheel: (d) => Audio.step(d > 0 ? 0.05 : -0.05)
            }
            Chip {
                visible: UPower.displayDevice && UPower.displayDevice.isLaptopBattery
                glyph: "▮"
                label: visible ? Math.round(UPower.displayDevice.percentage * 100) + "%" : ""
                tint: visible && UPower.displayDevice.percentage < 0.2 ? Theme.danger : Theme.text
            }
        }

        Island {
            padding: 6
            Chip {
                glyph: "⏻"
                tint: Theme.text
                active: Panels.open === "power"
                onClicked: Panels.toggle("power")
            }
        }
    }
}
