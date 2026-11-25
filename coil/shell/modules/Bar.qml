import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Mpris
import Quickshell.Services.SystemTray
import Quickshell.Services.UPower
import qs.services
import qs.components

// Floating bar: islands ("scales") threaded on a thin glowing spine.
PanelWindow {
    id: bar
    anchors { top: true; left: true; right: true }
    implicitHeight: Theme.barHeight
    color: "transparent"
    WlrLayershell.namespace: "coil-bar"
    WlrLayershell.layer: WlrLayer.Top

    readonly property var player: Mpris.players.values.find(p => p.isPlaying) ?? Mpris.players.values[0] ?? null

    // the spine
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        anchors.left: parent.left; anchors.right: parent.right
        anchors.leftMargin: 24; anchors.rightMargin: 24
        height: 2
        radius: 1
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: "transparent" }
            GradientStop { position: 0.15; color: Qt.alpha(Theme.accent, 0.45) }
            GradientStop { position: 0.5; color: Qt.alpha(Theme.accent2, 0.35) }
            GradientStop { position: 0.85; color: Qt.alpha(Theme.accent, 0.45) }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }

    // ── left ──────────────────────────────────────────────
    Row {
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
                label: OpenRC.crashedCount > 0 ? OpenRC.crashedCount + " crashed" : "rc " + OpenRC.userStarted
                tint: OpenRC.crashedCount > 0 ? Theme.danger : Theme.subtext
                active: Panels.open === "services"
                onClicked: Panels.toggle("services")
            }
        }
    }

    // ── center ────────────────────────────────────────────
    Row {
        anchors.centerIn: parent
        spacing: Theme.gap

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
    }

    // ── right ─────────────────────────────────────────────
    Row {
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
                tint: Theme.danger
                active: Panels.open === "power"
                onClicked: Panels.toggle("power")
            }
        }
    }
}
