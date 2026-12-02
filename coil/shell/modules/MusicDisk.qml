import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.services
import qs.components

// The current track's cover as a spinning picture disc.
//   click: play / pause     double-click: equalizer     scroll: next / previous
FloatingWindow {
    id: win
    title: "Coil Disk"
    color: "transparent"
    implicitWidth: 360
    implicitHeight: 430
    onClosed: Music.diskOpen = false

    readonly property real discSize: 320

    // ── glow behind the disc, tinted by the cover ─────────
    Rectangle {
        id: glow
        anchors.centerIn: disc
        width: win.discSize + 24
        height: width
        radius: width / 2
        color: "transparent"
        border.width: 10 + Fx.kick * 6               // thumps with the bass
        border.color: Qt.alpha(MusicPalette.cover, Music.playing ? 0.35 + Fx.kick * 0.4 : 0.12)
        Behavior on border.color { ColorAnimation { duration: Theme.animSlow } }
        SequentialAnimation on scale {
            running: Music.playing
            loops: Animation.Infinite
            NumberAnimation { to: 1.03; duration: 1600; easing.type: Easing.InOutSine }
            NumberAnimation { to: 1.0;  duration: 1600; easing.type: Easing.InOutSine }
        }
    }

    // ── the disc ──────────────────────────────────────────
    Disc {
        id: disc
        width: win.discSize
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: 14

        TapHandler {
            onSingleTapped: if (Music.player) Music.player.togglePlaying()
            onDoubleTapped: Music.toggle("eq")
        }
        WheelHandler {
            onWheel: (e) => {
                if (!Music.player) return;
                if (e.angleDelta.y < 0) Music.player.next(); else Music.player.previous();
            }
        }
        HoverHandler { cursorShape: Qt.PointingHandCursor }
    }

    // ── title pill ────────────────────────────────────────
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 8
        readonly property real textW: Math.min(win.width - 52, Math.max(titleM.width, artistM.width))
        width: textW + 32
        height: 58
        radius: 18
        color: MusicPalette.bg
        border.color: MusicPalette.edge

        TextMetrics { id: titleM; font.family: Theme.font; font.pixelSize: Theme.fontSize; font.bold: true; text: Music.title || "Nothing playing" }
        TextMetrics { id: artistM; font.family: Theme.font; font.pixelSize: Theme.fontSize - 2; text: Music.artist }

        Column {
            anchors.centerIn: parent
            width: parent.textW
            spacing: 2
            Txt {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: Music.title || "Nothing playing"
                font.bold: true
                color: Theme.text
            }
            Txt {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: Music.artist
                visible: text !== ""
                font.pixelSize: Theme.fontSize - 2
                color: MusicPalette.accent
            }
        }
    }
}
