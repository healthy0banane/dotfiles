import QtQuick
import QtQuick.Effects
import qs.services
import qs.components

// The current lyric line on the desktop, behind every window (Fx.lyrics).
// Each new line fades and floats in; the next one waits faintly below.
Item {
    id: dl
    anchors.fill: parent
    readonly property real u: Math.min(width / 1600, height / 1000)
    readonly property bool live: Fx.lyrics && Music.playing && Music.lyricsState === "ready" && Music.lyricsSynced
    opacity: live ? 1 : 0
    visible: opacity > 0
    Behavior on opacity { NumberAnimation { duration: 900 } }

    readonly property int i: Music.lyricIndex
    readonly property string line: i >= 0 ? Music.lyrics[i].text : ""
    readonly property string next: i + 1 < Music.lyrics.length ? Music.lyrics[i + 1].text : ""

    Column {
        id: col
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height * 0.6
        width: parent.width * 0.7
        spacing: 14 * dl.u

        Txt {
            id: cur
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            elide: Text.ElideNone
            maximumLineCount: 2
            text: dl.line
            font.pixelSize: 46 * dl.u
            font.bold: true
            color: Theme.text
            renderType: Text.QtRendering
            onTextChanged: lineIn.restart()
            transform: Translate { id: lift }
            ParallelAnimation {
                id: lineIn
                NumberAnimation { target: cur; property: "opacity"; from: 0; to: 1; duration: 450; easing.type: Easing.OutQuad }
                NumberAnimation { target: lift; property: "y"; from: 18 * dl.u; to: 0; duration: 600; easing.type: Easing.OutCubic }
            }
        }
        Txt {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: dl.next
            font.pixelSize: 22 * dl.u
            color: Qt.alpha(Theme.subtext, 0.6)
            renderType: Text.QtRendering
        }
        layer.enabled: true
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: Qt.alpha(Theme.accent, 0.55)
            shadowBlur: 1.0
            shadowScale: 1.02
            shadowVerticalOffset: 0
        }
    }
}
