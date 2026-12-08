import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.components

// Game launcher (SUPER+G). Every Steam game plus .desktop games, with
// Steam's own art: the selected game's hero image fills the card, covers
// run along the bottom.
//   ← → / Tab   pick        Enter   play        type   filter
//   Ctrl+F      couch mode (fullscreen, bigger covers)
Overlay {
    id: root
    panel: "games"
    readonly property real sw: screen ? screen.width : 1920
    readonly property real sh: screen ? screen.height : 1080
    cardWidth: Games.couch ? sw : Math.min(1500, sw * 0.78)
    cardHeight: Games.couch ? sh : Math.min(900, sh * 0.8)
    dim: Games.couch ? 1 : 0.6
    card.radius: Games.couch ? 0 : Theme.radius + 6
    card.border.width: Games.couch ? 0 : 1

    property string filter: ""
    property int sel: 0
    readonly property var shown_: Games.games.filter(g => !filter || g.name.toLowerCase().includes(filter.toLowerCase()))
    readonly property var game: shown_.length ? shown_[Math.min(sel, shown_.length - 1)] : null
    readonly property bool isRunning: !!game && Games.running.includes(game.key)
    readonly property real k: Games.couch ? 1.35 : 1      // couch mode scale

    onShownChanged: if (shown) { Games.refresh(); field.text = ""; sel = 0; field.forceActiveFocus(); }
    onFilterChanged: sel = 0

    function move(d) { if (shown_.length) sel = (sel + d + shown_.length) % shown_.length; }
    function file(p) { return p ? "file://" + p : ""; }

    // ── backdrop: the selected game's hero art ────────────
    Item {
        anchors.fill: parent
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Theme.base }
                GradientStop { position: 1; color: Qt.alpha(Theme.accent, 0.18) }
            }
        }
        Image {
            id: hero
            anchors.fill: parent
            source: root.game ? root.file(root.game.hero || root.game.header) : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            sourceSize.width: 1920
            opacity: status === Image.Ready ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.animSlow } }
        }
        // darken towards the bottom and the left, where the text sits
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.alpha(Theme.base, 0.35) }
                GradientStop { position: 0.45; color: Qt.alpha(Theme.base, 0.15) }
                GradientStop { position: 0.72; color: Qt.alpha(Theme.base, 0.85) }
                GradientStop { position: 1; color: Theme.base }
            }
        }
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Qt.alpha(Theme.base, 0.8) }
                GradientStop { position: 0.55; color: "transparent" }
            }
        }
    }

    // ── top bar ───────────────────────────────────────────
    RowLayout {
        anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
        anchors.margins: 22 * root.k
        spacing: 10
        Txt { text: "◈"; font.family: Theme.symbols; font.pixelSize: 24 * root.k; color: Theme.accent }
        Column {
            Txt { text: "games"; font.pixelSize: 18 * root.k; font.bold: true }
            Txt {
                text: Games.games.length + " games · " + Games.hours(Games.totalMinutes) + " played"
                      + (Games.recentMinutes ? " · " + Games.hours(Games.recentMinutes) + " in the last 2 weeks" : "")
                color: Theme.subtext; font.pixelSize: 11 * root.k
            }
        }
        Item { Layout.fillWidth: true }
        Rectangle {
            visible: root.filter !== ""
            implicitWidth: ft.implicitWidth + 24; implicitHeight: 30; radius: 15
            color: Qt.alpha(Theme.base, 0.7); border.color: Theme.accent
            Txt { id: ft; anchors.centerIn: parent; text: "⌕ " + root.filter; color: Theme.accent }
        }
        Chip {
            label: (Games.gameMode ? "● " : "○ ") + "game mode"
            active: Games.gameMode
            tint: Games.gameMode ? Theme.accent : Theme.subtext
            onClicked: Games.gameMode = !Games.gameMode
        }
        Chip {
            label: Games.couch ? "⤡ window" : "⤢ couch"
            tint: Theme.subtext
            onClicked: Games.couch = !Games.couch
        }
    }

    // ── selected game ─────────────────────────────────────
    ColumnLayout {
        id: info
        anchors.left: parent.left
        anchors.leftMargin: 48 * root.k
        anchors.bottom: strip.top
        anchors.bottomMargin: 26 * root.k
        width: parent.width * 0.5
        spacing: 12 * root.k
        visible: !!root.game

        Image {
            id: logo
            Layout.preferredWidth: Math.min(implicitWidth, 460 * root.k)
            Layout.preferredHeight: Math.min(170 * root.k, implicitHeight)
            Layout.maximumWidth: 460 * root.k
            visible: status === Image.Ready
            source: root.game ? root.file(root.game.logo) : ""
            sourceSize.height: 340
            fillMode: Image.PreserveAspectFit
            horizontalAlignment: Image.AlignLeft
            asynchronous: true
        }
        Txt {
            visible: !logo.visible
            text: root.game ? root.game.name : ""
            font.pixelSize: 46 * root.k; font.bold: true
            Layout.maximumWidth: info.width
        }
        Row {
            spacing: 14
            Txt { text: root.game ? Games.hours(root.game.playtime) : ""; font.pixelSize: 15 * root.k; font.bold: true; color: Theme.accent }
            Txt {
                visible: !!root.game && root.game.last > 0
                text: root.game ? "last played " + Games.ago(root.game.last) : ""
                font.pixelSize: 14 * root.k; color: Theme.subtext
            }
            Txt {
                visible: !!root.game && root.game.recent > 0
                text: root.game ? Games.hours(root.game.recent) + " in 2 weeks" : ""
                font.pixelSize: 14 * root.k; color: Theme.subtext
            }
            Txt {
                visible: !!root.game && root.game.size > 0
                text: root.game ? (root.game.size / 1e9).toFixed(1) + " GB" : ""
                font.pixelSize: 14 * root.k; color: Theme.muted
            }
        }
        Row {
            spacing: 10
            // play
            Rectangle {
                id: play
                implicitWidth: playRow.implicitWidth + 44 * root.k
                implicitHeight: 52 * root.k
                radius: height / 2
                color: root.isRunning ? Theme.ok : (pma.containsMouse ? Qt.lighter(Theme.accent, 1.12) : Theme.accent)
                scale: pma.pressed ? 0.96 : 1
                Behavior on scale { NumberAnimation { duration: Theme.animFast } }
                Row {
                    id: playRow
                    anchors.centerIn: parent
                    spacing: 10
                    Txt { text: root.isRunning ? "●" : "▶"; font.family: Theme.symbols; font.pixelSize: 20 * root.k; color: Theme.base }
                    Txt {
                        text: root.isRunning ? "Playing" : root.game && !root.game.ready ? "Update & play" : "Play"
                        font.pixelSize: 18 * root.k; font.bold: true; color: Theme.base
                    }
                }
                MouseArea { id: pma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: Games.launch(root.game) }
            }
            Chip {
                anchors.verticalCenter: parent.verticalCenter
                visible: !!root.game && root.game.kind === "steam"
                label: "Steam page"; tint: Theme.subtext
                onClicked: { Panels.close(); Quickshell.execDetached(["steam", "steam://nav/games/details/" + root.game.id]); }
            }
            Chip {
                anchors.verticalCenter: parent.verticalCenter
                visible: !!root.game && root.game.kind === "steam"
                label: "Folder"; tint: Theme.subtext
                onClicked: { Panels.close(); Quickshell.execDetached(["xdg-open", root.game.dir]); }
            }
        }
        Txt {
            visible: !!root.game && !root.game.ready
            text: "⚠ Steam has an update waiting for this game"
            color: Theme.warn; font.pixelSize: 12 * root.k
        }
    }

    Txt {
        anchors.centerIn: parent
        visible: !root.shown_.length
        text: Games.games.length ? "no game matches “" + root.filter + "”" : "no games found"
        color: Theme.subtext; font.pixelSize: 16
    }

    // ── covers ────────────────────────────────────────────
    ListView {
        id: strip
        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
        anchors.leftMargin: 40 * root.k; anchors.bottomMargin: 26 * root.k
        height: coverH * 1.1 + 28
        readonly property real coverH: (Games.couch ? 300 : 220)
        orientation: ListView.Horizontal
        spacing: 16 * root.k
        clip: false
        model: root.shown_
        currentIndex: root.sel
        highlightMoveDuration: Theme.anim
        preferredHighlightBegin: 0
        preferredHighlightEnd: width * 0.6
        highlightRangeMode: ListView.ApplyRange
        boundsBehavior: Flickable.StopAtBounds

        delegate: Item {
            id: cov
            required property var modelData
            required property int index
            readonly property bool cur: index === root.sel
            readonly property bool live: Games.running.includes(modelData.key)
            width: strip.coverH * 2 / 3
            height: strip.height
            z: cur ? 1 : 0

            Rectangle {
                id: frame
                width: parent.width
                height: strip.coverH
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 20
                radius: 12
                color: Theme.surface
                clip: true
                scale: cov.cur ? 1.08 : 1
                transformOrigin: Item.Bottom
                opacity: cov.cur ? 1 : 0.62
                Behavior on scale { NumberAnimation { duration: Theme.anim; easing.type: Easing.OutCubic } }
                Behavior on opacity { NumberAnimation { duration: Theme.anim } }

                Image {
                    id: art
                    anchors.fill: parent
                    source: root.file(cov.modelData.cover)
                    sourceSize.height: 600
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }
                // no portrait cover: header art or the app icon, plus the name
                Image {
                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                    height: width * 0.47
                    visible: art.status !== Image.Ready && !!cov.modelData.header
                    source: root.file(cov.modelData.header)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }
                Image {
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: -20
                    width: parent.width * 0.45; height: width
                    visible: art.status !== Image.Ready && !cov.modelData.header && !!cov.modelData.icon
                    source: cov.modelData.iconFile ? root.file(cov.modelData.iconFile)
                          : cov.modelData.icon ? Quickshell.iconPath(cov.modelData.icon, true) : ""
                    sourceSize.width: 256
                    fillMode: Image.PreserveAspectFit
                }
                Txt {
                    visible: art.status !== Image.Ready
                    anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                    anchors.margins: 12
                    text: cov.modelData.name
                    wrapMode: Text.WordWrap; elide: Text.ElideNone
                    horizontalAlignment: Text.AlignHCenter
                    font.bold: true; font.pixelSize: 14 * root.k
                }
                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    color: "transparent"
                    border.width: cov.cur ? 3 : 1
                    border.color: cov.live ? Theme.ok : cov.cur ? Theme.accent : Qt.alpha(Theme.border, 0.8)
                }
                Rectangle {
                    visible: cov.live || !cov.modelData.ready
                    anchors.top: parent.top; anchors.right: parent.right; anchors.margins: 8
                    implicitWidth: bl.implicitWidth + 14; implicitHeight: 20; radius: 10
                    color: cov.live ? Theme.ok : Theme.warn
                    Txt { id: bl; anchors.centerIn: parent; text: cov.live ? "playing" : "update"; font.pixelSize: 10; font.bold: true; color: Theme.base }
                }
            }
            MouseArea {
                anchors.fill: frame
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.sel === cov.index ? Games.launch(cov.modelData) : root.sel = cov.index
                onDoubleClicked: Games.launch(cov.modelData)
            }
        }
        // wheel scrolls through games
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.NoButton
            onWheel: (w) => root.move(w.angleDelta.y > 0 || w.angleDelta.x > 0 ? -1 : 1)
        }
    }

    // keyboard: an invisible field takes the typing, arrows move
    TextInput {
        id: field
        width: 0; height: 0; opacity: 0
        onTextChanged: root.filter = text
        Keys.onLeftPressed: root.move(-1)
        Keys.onRightPressed: root.move(1)
        Keys.onTabPressed: root.move(1)
        Keys.onBacktabPressed: root.move(-1)
        Keys.onReturnPressed: Games.launch(root.game)
        Keys.onEnterPressed: Games.launch(root.game)
        Keys.onPressed: (e) => {
            if (e.key === Qt.Key_F && (e.modifiers & Qt.ControlModifier)) { Games.couch = !Games.couch; e.accepted = true; }
        }
    }
}
