import QtQuick
import Quickshell.Widgets
import qs.services

// The current track's cover as a spinning picture disc (33⅓ rpm, easing up
// on play and coasting to a stop on pause). Used by the disk window and the
// lock screen.
Item {
    id: disc
    implicitWidth: 320
    implicitHeight: width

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
}
