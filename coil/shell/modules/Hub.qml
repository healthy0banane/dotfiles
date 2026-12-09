import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Mpris
import qs.services
import qs.components

// Control hub: header, quick tiles, sliders, media, notification feed.
Overlay {
    id: root
    panel: "hub"
    cardAnchor: "top-right"
    cardWidth: 420
    cardHeight: Math.min(760, (screen ? screen.height : 900) - Theme.barHeight - 30)
    dim: 0.2

    readonly property var player: Mpris.players.values.find(p => p.isPlaying) ?? Mpris.players.values[0] ?? null

    SystemClock { id: clock; precision: SystemClock.Minutes }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 12

        // header
        RowLayout {
            Layout.fillWidth: true
            Column {
                Layout.fillWidth: true
                Txt { text: Qt.formatDateTime(clock.date, "HH:mm"); font.pixelSize: 30; font.bold: true; color: Theme.accent }
                Txt { text: Qt.formatDateTime(clock.date, "dddd, d MMMM"); color: Theme.subtext }
            }
            Chip { glyph: "⌨"; onClicked: Panels.show("keys") }
            Chip { glyph: "▣"; onClicked: Panels.show("walls") }
            Chip { glyph: "⚙"; onClicked: Panels.show("services") }
            Chip { glyph: "⏻"; tint: Theme.danger; onClicked: Panels.show("power") }
        }

        // quick tiles
        GridLayout {
            Layout.fillWidth: true
            columns: 2
            rowSpacing: 8; columnSpacing: 8

            Tile {
                Layout.fillWidth: true
                glyph: Net.glyph()
                title: Net.kind === "none" ? "Offline" : Net.kind === "ethernet" ? "Wired" : "Wi-Fi"
                sub: Net.name
                on: Net.kind !== "none"
                onClicked: Net.toggleWifi()
                onRightClicked: Quickshell.execDetached(["nm-connection-editor"])
            }
            Tile {
                Layout.fillWidth: true
                glyph: "☾"
                title: "Night light"
                sub: NightLight.scheduled ? "auto " + NightLight.startHour + ":00–" + NightLight.endHour + ":00" : (NightLight.enabled ? "on" : "off")
                on: NightLight.enabled
                onClicked: NightLight.toggle()
                onRightClicked: { NightLight.scheduled = true; NightLight.setEnabled(NightLight.shouldBeOn()); }
            }
            Tile {
                Layout.fillWidth: true
                glyph: "🔕"
                title: "Do not disturb"
                sub: Notifs.dnd ? "silenced" : "popups on"
                on: Notifs.dnd
                onClicked: Notifs.dnd = !Notifs.dnd
            }
            Tile {
                Layout.fillWidth: true
                glyph: "⚙"
                title: OpenRC.manager === "systemd" ? "systemd" : "OpenRC"
                sub: OpenRC.crashedCount > 0 ? OpenRC.crashedCount + " crashed" : OpenRC.userStarted + " user svc up"
                on: OpenRC.crashedCount === 0
                onClicked: Panels.show("services")
            }
            Tile {
                Layout.fillWidth: true
                glyph: "⚿"
                title: "Lock"
                sub: "SUPER + L"
                onClicked: { Panels.close(); Quickshell.execDetached(["sh", "-c", "quickshell -c coil ipc call lock lock || hyprlock"]); }
            }
        }

        // days of music, GitHub style
        ListeningGraph { Layout.fillWidth: true }

        // effects (Fx): click to switch each on / off
        Txt { text: "Effects"; font.bold: true; color: Theme.subtext; font.pixelSize: Theme.fontSize - 2 }
        Flow {
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: Fx.names
                Rectangle {
                    required property var modelData
                    readonly property bool on: Fx[modelData[0]]
                    width: lbl.implicitWidth + 22
                    height: 28
                    radius: 14
                    color: on ? Qt.alpha(Theme.accent, 0.18) : (hov.hovered ? Theme.overlay : Theme.surface)
                    border.color: on ? Qt.alpha(Theme.accent, 0.55) : Theme.border
                    Behavior on color { ColorAnimation { duration: Theme.animFast } }
                    Txt {
                        id: lbl
                        anchors.centerIn: parent
                        text: (parent.on ? "● " : "○ ") + parent.modelData[1]
                        font.pixelSize: Theme.fontSize - 3
                        color: parent.on ? Theme.accent : Theme.subtext
                    }
                    HoverHandler { id: hov; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: Fx.toggle(parent.modelData[0]) }
                }
            }
        }

        // sliders
        Slider {
            Layout.fillWidth: true
            glyph: Audio.glyph()
            value: Audio.volume
            fill: Audio.muted ? Theme.muted : Theme.accent
            onMoved: (v) => Audio.setVolume(v)
            onGlyphClicked: Audio.toggleMute()
        }

        // media
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 104
            visible: root.player !== null
            radius: Theme.radius
            color: Theme.surface
            border.color: Theme.border
            clip: true

            Image {
                anchors.fill: parent
                source: root.player ? root.player.trackArtUrl : ""
                fillMode: Image.PreserveAspectCrop
                opacity: 0.18
            }
            RowLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 12
                Rectangle {
                    Layout.preferredWidth: 80; Layout.preferredHeight: 80
                    radius: 12
                    color: Theme.overlay
                    clip: true
                    Image {
                        anchors.fill: parent
                        source: root.player ? root.player.trackArtUrl : ""
                        fillMode: Image.PreserveAspectCrop
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    Txt { Layout.fillWidth: true; text: root.player ? root.player.trackTitle || "Nothing playing" : ""; font.bold: true }
                    Txt { Layout.fillWidth: true; text: root.player ? root.player.trackArtist || root.player.identity : ""; color: Theme.subtext }
                    Row {
                        spacing: 4
                        Chip { glyph: "⏮"; onClicked: root.player.previous() }
                        Chip { glyph: root.player && root.player.isPlaying ? "⏸" : "⏵"; tint: Theme.accent2; onClicked: root.player.togglePlaying() }
                        Chip { glyph: "⏭"; onClicked: root.player.next() }
                    }
                }
            }
        }

        // notifications
        RowLayout {
            Layout.fillWidth: true
            Txt { Layout.fillWidth: true; text: "Notifications"; font.bold: true; color: Theme.subtext }
            Chip { visible: Notifs.count > 0; label: "clear"; tint: Theme.subtext; onClicked: Notifs.dismissAll() }
        }
        ListView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 6
            model: Notifs.list
            boundsBehavior: Flickable.StopAtBounds
            delegate: NotifCard {
                required property var modelData
                notif: modelData
                width: ListView.view.width
            }
            Txt {
                anchors.centerIn: parent
                visible: Notifs.count === 0
                text: "~ all quiet ~"
                color: Theme.muted
            }
        }
    }
}
