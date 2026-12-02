import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import qs.services
import qs.components

// "Now playing" card (SUPER+ALT+N): cover, title, artist and the current
// lyric in the song's colours. Saved as a 1080×1350 PNG in ~/Pictures/coil-cards
// and copied to the clipboard. Click or Esc closes it.
FloatingWindow {
    id: win
    title: "Coil Card"
    color: "transparent"
    implicitWidth: 540
    implicitHeight: 675
    onClosed: Music.cardOpen = false

    readonly property string dir: Quickshell.env("HOME") + "/Pictures/coil-cards"
    // the line being sung, or the first line before the singing starts
    readonly property string lyric: Music.lyricIndex >= 0 ? Music.lyrics[Music.lyricIndex].text
                                  : (Music.lyrics.find(l => l.text)?.text ?? "")
    property string savedTo: ""

    Item {
        id: card
        anchors.fill: parent

        ClippingRectangle {
            anchors.fill: parent
            radius: 28
            color: Theme.base

            // blurred cover behind everything
            Image {
                id: bgArt
                anchors.fill: parent
                source: Music.art
                fillMode: Image.PreserveAspectCrop
                sourceSize: Qt.size(256, 256)
                visible: false
            }
            MultiEffect {
                anchors.fill: parent
                source: bgArt
                blurEnabled: true
                blur: 1.0
                blurMax: 64
                saturation: 0.2
                brightness: -0.1
            }
            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.alpha(Theme.base, 0.35) }
                    GradientStop { position: 0.55; color: Qt.alpha(Theme.base, 0.65) }
                    GradientStop { position: 1.0; color: Qt.alpha(Theme.base, 0.92) }
                }
            }

            Column {
                anchors.fill: parent
                anchors.margins: 40
                spacing: 0

                // cover with a glow
                Item {
                    width: parent.width
                    height: 300
                    Rectangle {
                        anchors.centerIn: cover
                        width: cover.width + 18; height: width; radius: 30
                        color: "transparent"
                        border.width: 9
                        border.color: Qt.alpha(MusicPalette.cover, 0.35)
                    }
                    ClippingRectangle {
                        id: cover
                        anchors.centerIn: parent
                        width: 290; height: 290; radius: 22
                        color: MusicPalette.coverDeep
                        Image {
                            id: art
                            anchors.fill: parent
                            source: Music.art
                            fillMode: Image.PreserveAspectCrop
                            sourceSize: Qt.size(600, 600)
                        }
                    }
                }
                Item { width: 1; height: 28 }
                Txt {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: Music.title || "Nothing playing"
                    font.pixelSize: 24
                    font.bold: true
                    renderType: Text.QtRendering
                }
                Item { width: 1; height: 4 }
                Txt {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: Music.artist
                    font.pixelSize: 16
                    color: MusicPalette.cover
                    renderType: Text.QtRendering
                }
                Item { width: 1; height: 22 }
                Txt {
                    width: parent.width
                    height: 64
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    wrapMode: Text.WordWrap
                    elide: Text.ElideRight
                    maximumLineCount: 2
                    text: win.lyric ? "“" + win.lyric + "”" : ""
                    font.pixelSize: 17
                    font.italic: true
                    color: Theme.text
                    renderType: Text.QtRendering
                }
                Item { width: 1; height: 14 }
                // progress
                Rectangle {
                    width: parent.width; height: 4; radius: 2
                    color: Qt.alpha(Theme.text, 0.15)
                    Rectangle {
                        width: parent.width * (Music.length > 0 ? Math.min(1, Music.position / Music.length) : 0)
                        height: parent.height; radius: 2
                        color: MusicPalette.cover
                    }
                }
                Item { width: 1; height: 6 }
                Item {
                    width: parent.width; height: 16
                    Txt { text: win.clock(Music.position); font.pixelSize: 12; color: Theme.subtext; renderType: Text.QtRendering }
                    Txt { anchors.right: parent.right; text: win.clock(Music.length); font.pixelSize: 12; color: Theme.subtext; renderType: Text.QtRendering }
                }
            }
            Txt {
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 18
                anchors.horizontalCenter: parent.horizontalCenter
                text: "♪ now playing · " + Qt.formatDateTime(new Date(), "d MMM yyyy")
                font.pixelSize: 11
                color: Qt.alpha(Theme.subtext, 0.8)
                renderType: Text.QtRendering
            }
        }
    }

    // "saved" toast (not part of the picture)
    Rectangle {
        anchors.top: parent.top
        anchors.topMargin: 14
        anchors.horizontalCenter: parent.horizontalCenter
        width: toast.implicitWidth + 28; height: 30; radius: 15
        color: Qt.alpha(Theme.base, 0.9)
        border.color: Qt.alpha(Theme.accent, 0.5)
        opacity: win.savedTo ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.anim } }
        Txt { id: toast; anchors.centerIn: parent; text: "saved + copied ✓"; font.pixelSize: 12; color: Theme.accent }
    }

    function clock(s) {
        s = Math.max(0, Math.floor(s || 0));
        return Math.floor(s / 60) + ":" + ("0" + s % 60).slice(-2);
    }

    // take the picture once the cover has loaded (or after a moment anyway)
    Timer {
        id: shoot
        interval: 700
        running: true
        onTriggered: {
            const waiting = art.status === Image.Loading || Music.lyricsState === "loading";
            if (waiting && ++tries < 10) { restart(); return; }
            mkdir.running = true;
        }
        property int tries: 0
    }
    Process {
        id: mkdir
        command: ["mkdir", "-p", win.dir]
        onExited: card.grabToImage(r => {
            const path = win.dir + "/coil-" + Qt.formatDateTime(new Date(), "yyyyMMdd-HHmmss") + ".png";
            if (r.saveToFile(path)) {
                win.savedTo = path;
                Quickshell.execDetached(["sh", "-c", 'wl-copy --type image/png < "$1"', "sh", path]);
            }
        }, Qt.size(1080, 1350))
    }

    TapHandler { onTapped: Music.cardOpen = false }
    Item {
        focus: true
        Keys.onEscapePressed: Music.cardOpen = false
    }
}
