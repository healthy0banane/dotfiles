import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.components

// The voice control bubble under the bar: listening (with a level ring),
// thinking, then what was heard and what happened.
PanelWindow {
    id: root

    readonly property bool active: Voice.state === "listening" || Voice.state === "thinking" || Voice.state === "confirm"
                                   || (Voice.state === "done" && Voice.recent)
    screen: Hypr.focusedScreen
    visible: active || fade.running
    color: "transparent"
    anchors.top: true
    margins.top: Theme.barHeight + 10
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "coil-voice"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    implicitWidth: Math.max(260, row.implicitWidth + 40)
    implicitHeight: Math.max(64, row.implicitHeight + 30)

    Rectangle {
        anchors.fill: parent
        anchors.margins: 4
        radius: Math.min(height / 2, 28)
        color: Theme.base
        border.width: 1
        border.color: Voice.state === "done" ? (Voice.ok ? Qt.alpha(Theme.ok, 0.6) : Qt.alpha(Theme.danger, 0.6)) : Qt.alpha(Theme.accent, 0.6)
        opacity: root.active ? 1 : 0
        scale: root.active ? 1 : 0.92
        Behavior on opacity { NumberAnimation { id: fade; duration: Theme.anim } }
        Behavior on scale { NumberAnimation { duration: Theme.anim; easing.type: Easing.OutBack } }

        Rectangle {
            id: countdown
            visible: Voice.state === "confirm"
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 6
            x: parent.radius
            height: 3
            radius: 2
            color: Theme.accent
            property real full: parent.width - parent.radius * 2
            width: full
            NumberAnimation on width {
                id: shrink
                running: false
                from: countdown.full; to: 0; duration: 2600
            }
            onVisibleChanged: if (visible) shrink.restart()
        }
        RowLayout {
            id: row
            anchors.centerIn: parent
            spacing: 14

            // mic dot: grows with your voice while listening, spins while thinking
            Item {
                Layout.preferredWidth: 30
                Layout.preferredHeight: 30
                Rectangle {
                    anchors.centerIn: parent
                    width: 30 * (1 + (Voice.state === "listening" ? Math.min(0.7, Voice.level * 3) : 0))
                    height: width
                    radius: width / 2
                    color: Qt.alpha(Theme.accent, 0.22)
                    visible: Voice.state === "listening"
                    Behavior on width { NumberAnimation { duration: 90 } }
                }
                Rectangle {
                    anchors.centerIn: parent
                    width: 22; height: 22; radius: 11
                    color: Voice.state === "done" ? (Voice.ok ? Theme.ok : Theme.danger) : Theme.accent
                    Txt {
                        anchors.centerIn: parent
                        text: Voice.state === "done" ? (Voice.ok ? "✓" : "✕") : Voice.state === "thinking" ? "…"
                            : Voice.state === "confirm" ? "✳" : "●"
                        color: Theme.base
                        font.pixelSize: 12
                        font.bold: true
                    }
                    RotationAnimation on rotation {
                        running: Voice.state === "thinking"; loops: Animation.Infinite
                        from: 0; to: 360; duration: 900
                    }
                }
            }
            Column {
                spacing: 1
                Txt {
                    text: Voice.state === "listening" ? (Voice.followup ? "Anything else?" : "Listening…")
                        : Voice.state === "thinking" ? (Voice.viaClaude ? "Asking Claude…" : "Thinking…")
                        : Voice.reply
                    font.pixelSize: 14
                    font.bold: true
                    color: Voice.state === "done" && !Voice.ok ? Theme.danger : Theme.text
                    width: Math.min(implicitWidth, 720)
                    wrapMode: Text.WordWrap
                    elide: Text.ElideRight
                    maximumLineCount: 4
                }
                Txt {
                    visible: text !== ""
                    text: Voice.state === "listening" ? Voice.followup ? "ask a follow-up, or stay quiet" : (Voice.wakeLive ? "say a command" : "say a command · SUPER+Y again to stop")
                        : Voice.state === "confirm" ? "“" + Voice.heard + "”  ·  say “cancel” to stop"
                        : Voice.state === "done" && Voice.heard ? "“" + Voice.heard + "”" + (Voice.viaClaude ? "  ·  understood by Claude" : "") : ""
                    font.pixelSize: 11
                    color: Theme.subtext
                    width: Math.min(implicitWidth, 720)
                    wrapMode: Text.WordWrap
                    elide: Text.ElideRight
                    maximumLineCount: 2
                }
            }
        }
    }
}
