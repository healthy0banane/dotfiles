import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

// Fullscreen layer used by every popup panel: dims the screen, closes on
// outside click / Escape, and animates its card in. Put the card's content
// inside; position it with `cardAnchor`.
PanelWindow {
    id: root
    property string panel: ""
    property bool shown: Panels.open === panel
    property bool keyboard: true
    property real dim: 0.35
    default property alias content: card.data
    property alias card: card
    property int cardWidth: 420
    property int cardHeight: 420
    // "top-left" | "top-right" | "top" | "center"
    property string cardAnchor: "center"

    screen: Hypr.focusedScreen
    visible: shown || fade.running
    color: "transparent"

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "coil-" + panel
    WlrLayershell.keyboardFocus: shown && keyboard ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    Rectangle {
        anchors.fill: parent
        color: "black"
        opacity: root.shown ? root.dim : 0
        Behavior on opacity { NumberAnimation { id: fade; duration: Theme.anim } }
    }
    MouseArea { anchors.fill: parent; onClicked: Panels.close() }

    Rectangle {
        id: card
        width: root.cardWidth
        height: root.cardHeight
        radius: Theme.radius + 6
        color: Theme.base
        border.width: 1
        border.color: Theme.border
        clip: true

        x: root.cardAnchor === "top-left" ? 10
         : root.cardAnchor === "top-right" ? parent.width - width - 10
         : (parent.width - width) / 2
        y: (root.cardAnchor === "center" ? (parent.height - height) / 2 : Theme.barHeight + 8)
           + (root.shown ? 0 : -18)
        opacity: root.shown ? 1 : 0
        scale: root.shown ? 1 : 0.97
        Behavior on y { NumberAnimation { duration: Theme.anim; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: Theme.anim } }
        Behavior on scale { NumberAnimation { duration: Theme.anim; easing.type: Easing.OutCubic } }

        // swallow clicks so they don't close the panel
        MouseArea { anchors.fill: parent; z: -1 }
    }

    // set trapEscape to handle Escape yourself (e.g. to step back inside the panel)
    property bool trapEscape: false
    signal escapePressed()
    Shortcut {
        sequence: "Escape"
        enabled: root.shown
        onActivated: root.trapEscape ? root.escapePressed() : Panels.close()
    }
}
