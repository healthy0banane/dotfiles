import QtQuick
import QtQuick.Effects
import Quickshell
import qs.services
import qs.components

// What the lock screen shows (one per monitor; see Lock.qml).
Item {
    id: lockUi
    required property var lock
    property bool preview: false
    readonly property real u: Math.min(width / 1600, height / 1000)   // scale unit

    // ── background: the wallpaper, blurred and dimmed ─────
    Image {
        id: wall
        anchors.fill: parent
        source: Walls.current ? "file://" + Walls.current : ""
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        visible: false
    }
    MultiEffect {
        id: blurred
        anchors.fill: parent
        source: wall
        blurEnabled: true
        blur: 1.0
        blurMax: 64
        saturation: 0.15
        layer.enabled: Theme.wallTint > 0.001      // song colours on a black-and-white wallpaper
        layer.effect: WallTint {}
    }
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.alpha(Theme.base, 0.55) }
            GradientStop { position: 1.0; color: Qt.alpha(Theme.base, 0.85) }
        }
    }
    Visualizer {}

    // ── clock ─────────────────────────────────────────────
    SystemClock { id: clock; precision: SystemClock.Minutes }
    Column {
        id: clockCol
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: 44 * lockUi.u
        Txt {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDateTime(clock.date, "HH:mm")
            font.pixelSize: 96 * lockUi.u
            font.bold: true
            color: Theme.text
        }
        Txt {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDateTime(clock.date, "dddd, d MMMM")
            font.pixelSize: 20 * lockUi.u
            color: Theme.subtext
        }
    }

    // ── the disc ──────────────────────────────────────────
    Item {
        id: discBox
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: clockCol.bottom
        anchors.topMargin: 36 * lockUi.u
        width: 340 * lockUi.u
        height: width

        Rectangle {          // glow, thumping with the bass
            anchors.centerIn: parent
            width: parent.width + 30 * lockUi.u + Fx.kick * 18 * lockUi.u
            height: width
            radius: width / 2
            color: "transparent"
            border.width: 12 * lockUi.u
            border.color: Qt.alpha(MusicPalette.cover, Music.playing ? 0.30 + Fx.kick * 0.4 : 0.10)
            Behavior on border.color { ColorAnimation { duration: Theme.animSlow } }
        }
        Disc {
            anchors.fill: parent
            TapHandler { onTapped: if (Music.player) Music.player.togglePlaying() }
        }
    }

    // ── track + lyric ─────────────────────────────────────
    Column {
        id: track
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: discBox.bottom
        anchors.topMargin: 30 * lockUi.u
        width: Math.min(parent.width - 80, 1100 * lockUi.u)
        spacing: 4 * lockUi.u

        Txt {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: Music.title || "Nothing playing"
            font.pixelSize: 22 * lockUi.u
            font.bold: true
        }
        Txt {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: Music.artist
            visible: text !== ""
            font.pixelSize: 17 * lockUi.u
            color: Theme.accent
        }

        Item { width: 1; height: 18 * lockUi.u }

        // previous / current / next line of the synced lyrics
        Column {
            width: parent.width
            spacing: 6 * lockUi.u
            visible: Music.lyricsState === "ready" && Music.lyricsSynced
            readonly property int i: Music.lyricIndex

            Txt {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: parent.i > 0 ? Music.lyrics[parent.i - 1].text : ""
                font.pixelSize: 17 * lockUi.u
                color: Qt.alpha(Theme.subtext, 0.55)
            }
            Txt {
                id: now
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: parent.i >= 0 ? (Music.lyrics[parent.i].text || "♪") : "♪"
                font.pixelSize: 30 * lockUi.u
                font.bold: true
                color: Theme.text
                wrapMode: Text.WordWrap
                elide: Text.ElideNone
                maximumLineCount: 2
                onTextChanged: lineIn.restart()
                ParallelAnimation {
                    id: lineIn
                    NumberAnimation { target: now; property: "opacity"; from: 0; to: 1; duration: 320 }
                    NumberAnimation { target: now; property: "scale"; from: 0.94; to: 1; duration: 420; easing.type: Easing.OutBack }
                }
            }
            Txt {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: parent.i + 1 < Music.lyrics.length ? Music.lyrics[parent.i + 1].text : ""
                font.pixelSize: 17 * lockUi.u
                color: Qt.alpha(Theme.subtext, 0.55)
            }
        }
    }

    // ── controls ──────────────────────────────────────────
    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: pill.top
        anchors.bottomMargin: 26 * lockUi.u
        spacing: 28 * lockUi.u
        visible: Music.player !== null
        Repeater {
            model: [
                { g: "⏮", f: () => Music.player.previous() },
                { g: Music.playing ? "⏸" : "▶", f: () => Music.player.togglePlaying() },
                { g: "⏭", f: () => Music.player.next() }
            ]
            Rectangle {
                required property var modelData
                width: 46 * lockUi.u; height: width; radius: width / 2
                color: hov.hovered ? Qt.alpha(Theme.accent, 0.22) : Qt.alpha(Theme.surface, 0.6)
                border.color: Qt.alpha(Theme.accent, 0.35)
                Txt {
                    anchors.centerIn: parent
                    text: parent.modelData.g
                    font.family: Theme.symbols
                    font.pixelSize: 18 * lockUi.u
                }
                HoverHandler { id: hov; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: if (Music.player) parent.modelData.f() }
            }
        }
    }

    // ── password ──────────────────────────────────────────
    Rectangle {
        id: pill
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 70 * lockUi.u
        width: 380 * lockUi.u
        height: 56 * lockUi.u
        radius: height / 2
        color: Qt.alpha(Theme.surface, 0.75)
        border.width: 2
        border.color: lockUi.lock.phase === "wrong" ? Theme.danger
                    : input.activeFocus || lockUi.preview ? Qt.alpha(Theme.accent, 0.7) : Theme.border
        Behavior on border.color { ColorAnimation { duration: Theme.animFast } }

        // dots for what's typed
        Row {
            anchors.centerIn: parent
            spacing: 8 * lockUi.u
            visible: lockUi.lock.buffer.length > 0
            Repeater {
                model: Math.min(lockUi.lock.buffer.length, 22)
                Rectangle {
                    width: 10 * lockUi.u; height: width; radius: width / 2
                    color: lockUi.lock.phase === "checking" ? Theme.subtext : Theme.accent
                }
            }
        }
        Txt {
            anchors.centerIn: parent
            visible: lockUi.lock.buffer.length === 0
            text: lockUi.lock.phase === "checking" ? "checking…"
                : lockUi.lock.phase === "wrong" ? "wrong password"
                : lockUi.preview ? "preview: lock with SUPER+L" : "type your password"
            font.pixelSize: 15 * lockUi.u
            color: lockUi.lock.phase === "wrong" ? Theme.danger : Theme.subtext
        }

        SequentialAnimation {
            id: shake
            loops: 1
            NumberAnimation { target: pill; property: "anchors.horizontalCenterOffset"; to: -14; duration: 50 }
            NumberAnimation { target: pill; property: "anchors.horizontalCenterOffset"; to: 12;  duration: 70 }
            NumberAnimation { target: pill; property: "anchors.horizontalCenterOffset"; to: -8;  duration: 70 }
            NumberAnimation { target: pill; property: "anchors.horizontalCenterOffset"; to: 0;   duration: 60 }
        }
        Connections {
            target: lockUi.lock
            function onPhaseChanged() { if (lockUi.lock.phase === "wrong") shake.restart(); }
        }
    }

    // keyboard: everything typed goes to the password
    Item {
        id: input
        focus: true
        Component.onCompleted: forceActiveFocus()
        Keys.onPressed: (e) => {
            if (lockUi.preview) return;
            if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) lockUi.lock.submit();
            else if (e.key === Qt.Key_Backspace) {
                if (e.modifiers & Qt.ControlModifier) lockUi.lock.clear(); else lockUi.lock.backspace();
            }
            else if (e.key === Qt.Key_Escape) lockUi.lock.clear();
            else if (e.text && e.text.charCodeAt(0) >= 32) lockUi.lock.type(e.text);
            else return;
            e.accepted = true;
        }
    }
}
