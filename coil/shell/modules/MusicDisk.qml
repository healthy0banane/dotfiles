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
        border.width: 10
        border.color: Qt.alpha(MusicPalette.cover, Music.playing ? 0.35 : 0.12)
        Behavior on border.color { ColorAnimation { duration: Theme.animSlow } }
        SequentialAnimation on scale {
            running: Music.playing
            loops: Animation.Infinite
            NumberAnimation { to: 1.03; duration: 1600; easing.type: Easing.InOutSine }
            NumberAnimation { to: 1.0;  duration: 1600; easing.type: Easing.InOutSine }
        }
    }

    // ── the disc ──────────────────────────────────────────
    Item {
        id: disc
        width: win.discSize
        height: width
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: 14

        // spin: 33⅓ rpm, easing up to speed on play and coasting to a stop on pause
        property real angle: 0
        property real speed: Music.playing ? 200 : 0     // degrees / second
        Behavior on speed { NumberAnimation { duration: 1400; easing.type: Easing.InOutQuad } }
        FrameAnimation {
            running: disc.speed > 0.01
            onTriggered: disc.angle = (disc.angle + disc.speed * frameTime) % 360
        }

        // little bounce when the track changes
        Connections {
            target: Music
            function onArtChanged() { bounce.restart(); }
        }
        SequentialAnimation {
            id: bounce
            NumberAnimation { target: disc; property: "scale"; to: 0.94; duration: 120; easing.type: Easing.OutQuad }
            NumberAnimation { target: disc; property: "scale"; to: 1.0;  duration: 420; easing.type: Easing.OutBack }
        }

        // everything that turns
        Item {
            anchors.fill: parent
            rotation: disc.angle

            ClippingRectangle {
                anchors.fill: parent
                radius: width / 2
                color: MusicPalette.coverDeep

                Image {
                    id: cover
                    anchors.fill: parent
                    source: Music.art
                    fillMode: Image.PreserveAspectCrop
                    sourceSize: Qt.size(640, 640)
                    cache: false
                    asynchronous: true
                    opacity: status === Image.Ready ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: Theme.anim } }
                }
                // no cover yet: a plain record
                Txt {
                    anchors.centerIn: parent
                    visible: cover.status !== Image.Ready
                    text: "♪"
                    font.pixelSize: 64
                    color: Qt.alpha(MusicPalette.accent, 0.6)
                }
            }
            // grooves
            Repeater {
                model: 14
                Rectangle {
                    required property int index
                    anchors.centerIn: parent
                    width: disc.width * (0.98 - index * 0.042)
                    height: width
                    radius: width / 2
                    color: "transparent"
                    border.width: 1
                    border.color: Qt.rgba(0, 0, 0, index % 3 === 0 ? 0.28 : 0.14)
                }
            }
            // a mark so the spin is visible on plain covers
            Rectangle {
                x: parent.width / 2 - 1.5
                y: parent.height * 0.06
                width: 3
                height: parent.height * 0.1
                radius: 1.5
                color: Qt.alpha("white", 0.35)
            }
        }

        // light on the vinyl stays still while the disc turns
        Rectangle {
            anchors.fill: parent
            radius: width / 2
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0;  color: Qt.rgba(1, 1, 1, 0.0) }
                GradientStop { position: 0.42; color: Qt.rgba(1, 1, 1, 0.10) }
                GradientStop { position: 0.5;  color: Qt.rgba(1, 1, 1, 0.0) }
                GradientStop { position: 0.58; color: Qt.rgba(1, 1, 1, 0.07) }
                GradientStop { position: 1.0;  color: Qt.rgba(1, 1, 1, 0.0) }
            }
            rotation: -35
        }
        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: "transparent"
            border.width: 2
            border.color: Qt.alpha(MusicPalette.cover, 0.6)
        }
        // centre label + spindle hole
        Rectangle {
            anchors.centerIn: parent
            width: parent.width * 0.2
            height: width
            radius: width / 2
            color: MusicPalette.coverDeep
            border.width: 2
            border.color: MusicPalette.cover
            Rectangle {
                anchors.centerIn: parent
                width: 12; height: 12; radius: 6
                color: "black"
                border.color: Qt.alpha("white", 0.2)
            }
        }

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
