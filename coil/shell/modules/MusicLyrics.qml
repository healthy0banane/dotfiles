import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.services
import qs.components

// Lyrics for the playing track (from lrclib.net), following along when synced.
// Click a line to jump there.
FloatingWindow {
    id: win
    title: "Coil Lyrics"
    color: "transparent"
    implicitWidth: 440
    implicitHeight: 600
    onClosed: Music.lyricsOpen = false

    Rectangle {
        anchors.fill: parent
        radius: 22
        color: MusicPalette.bg
        border.color: MusicPalette.edge
        clip: true

        // header: mini disc + title
        RowLayout {
            id: header
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 16
            spacing: 12

            Item {
                id: miniDisc
                Layout.preferredWidth: 46
                Layout.preferredHeight: 46
                property real speed: Music.playing ? 200 : 0
                Behavior on speed { NumberAnimation { duration: 1400 } }
                FrameAnimation {
                    running: miniDisc.speed > 0.01
                    onTriggered: mini.rotation = (mini.rotation + miniDisc.speed * frameTime) % 360
                }
                ClippingRectangle {
                    id: mini
                    anchors.fill: parent
                    radius: width / 2
                    color: MusicPalette.coverDeep
                    border.width: 2
                    border.color: MusicPalette.cover
                    Image {
                        anchors.fill: parent
                        source: Music.art
                        fillMode: Image.PreserveAspectCrop
                        sourceSize: Qt.size(96, 96)
                        cache: false
                    }
                }
                Rectangle { anchors.centerIn: parent; width: 8; height: 8; radius: 4; color: "black" }
            }
            Column {
                Layout.fillWidth: true
                Txt { width: parent.width; text: Music.title || "Nothing playing"; font.bold: true }
                Txt { width: parent.width; text: Music.artist; color: MusicPalette.accent; font.pixelSize: Theme.fontSize - 2 }
            }
        }

        // status message
        Txt {
            anchors.centerIn: parent
            visible: Music.lyricsState !== "ready"
            horizontalAlignment: Text.AlignHCenter
            color: Theme.subtext
            text: ({
                idle: "Play something on SoundCloud",
                loading: "Looking for lyrics…",
                none: "No lyrics found for this one",
                error: "Couldn't reach the lyrics site"
            })[Music.lyricsState] ?? ""
        }

        ListView {
            id: list
            anchors.top: header.bottom
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 12
            anchors.topMargin: 10
            visible: Music.lyricsState === "ready"
            clip: true
            spacing: 6
            model: Music.lyrics
            currentIndex: Music.lyricIndex
            highlightFollowsCurrentItem: true
            preferredHighlightBegin: height * 0.4
            preferredHighlightEnd: height * 0.4 + 40
            highlightRangeMode: Music.lyricsSynced ? ListView.ApplyRange : ListView.NoHighlightRange
            highlightMoveDuration: 450

            // fade lines out at the top and bottom
            header: Item { height: list.height * 0.35 }
            footer: Item { height: list.height * 0.5 }

            // unsynced lyrics: scroll along with the song
            Connections {
                target: Music
                function onPositionChanged() {
                    if (Music.lyricsSynced || Music.length <= 0 || list.moving || !list.visible) return;
                    list.contentY = (list.contentHeight - list.height) * Math.min(1, Music.position / Music.length) + list.originY;
                }
            }

            delegate: Item {
                id: line
                required property var modelData
                required property int index
                readonly property bool current: index === Music.lyricIndex
                readonly property bool past: Music.lyricsSynced && index < Music.lyricIndex
                width: ListView.view.width
                height: txt.implicitHeight + 8

                Text {
                    textFormat: Text.PlainText
                    id: txt
                    width: parent.width - 16
                    anchors.centerIn: parent
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    text: line.modelData.text || "♪"
                    font.family: Theme.font
                    font.pixelSize: line.current ? 22 : 16
                    font.bold: line.current
                    color: line.current ? MusicPalette.accent : line.past ? Theme.muted : Theme.subtext
                    scale: line.current ? 1.0 : 0.96
                    Behavior on font.pixelSize { NumberAnimation { duration: Theme.anim } }
                    Behavior on color { ColorAnimation { duration: Theme.anim } }
                    Behavior on scale { NumberAnimation { duration: Theme.anim } }
                }
                MouseArea {
                    anchors.fill: parent
                    enabled: line.modelData.t >= 0
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: Music.seek(line.modelData.t)
                }
            }
        }

        // soft fade at the edges of the list
        Rectangle {
            anchors.left: parent.left; anchors.right: parent.right
            y: list.y
            height: 40
            gradient: Gradient {
                GradientStop { position: 0; color: MusicPalette.bg }
                GradientStop { position: 1; color: "transparent" }
            }
        }
        Rectangle {
            anchors.left: parent.left; anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 1
            height: 60
            radius: 22
            gradient: Gradient {
                GradientStop { position: 0; color: "transparent" }
                GradientStop { position: 1; color: MusicPalette.bg }
            }
        }
    }
}
