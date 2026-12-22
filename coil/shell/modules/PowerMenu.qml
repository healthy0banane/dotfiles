import QtQuick
import Quickshell
import qs.services
import qs.components

// Session menu: systemctl on systemd, loginctl (elogind) on OpenRC — systemd's own
// loginctl has no suspend / reboot / poweroff.
Overlay {
    id: root
    panel: "power"
    cardWidth: 520
    cardHeight: 170
    dim: 0.55

    property int sel: 0
    property string armed: ""   // action awaiting a second press

    readonly property var actions: [
        { id: "lock",     glyph: "⚿", label: "Lock",     cmd: ["sh", "-c", "quickshell -c coil ipc call lock lock || hyprlock"] },
        { id: "logout",   glyph: "⇥", label: "Logout",   cmd: null },
        { id: "suspend",  glyph: "☾", label: "Suspend",  cmd: power("suspend", "quickshell -c coil ipc call lock lock || pidof hyprlock >/dev/null || { hyprlock & }; sleep 1; ") },
        { id: "reboot",   glyph: "↻", label: "Reboot",   cmd: power("reboot") },
        { id: "poweroff", glyph: "⏻", label: "Shutdown", cmd: power("poweroff") },
    ]

    // `before` runs first (suspend locks, so waking the PC asks for the password)
    function power(verb, before) {
        return ["sh", "-c", (before || "") + "if [ -d /run/systemd/system ]; then exec systemctl " + verb + "; else exec loginctl " + verb + "; fi"];
    }

    onShownChanged: if (shown) { armed = ""; sel = 0; }

    function run(a) {
        // destructive actions need a confirming second press
        if ((a.id === "reboot" || a.id === "poweroff" || a.id === "logout") && armed !== a.id) {
            armed = a.id; return;
        }
        Panels.close();
        if (a.id === "logout") {
            Quickshell.execDetached(["coild", "stop"]);
            Hypr.exit();
        } else Quickshell.execDetached(a.cmd);
    }

    Row {
        anchors.centerIn: parent
        spacing: 12
        Repeater {
            model: root.actions
            delegate: Rectangle {
                id: btn
                required property var modelData
                required property int index
                readonly property bool isArmed: root.armed === modelData.id
                width: 86; height: 110; radius: 20
                color: isArmed ? Qt.alpha(Theme.danger, 0.22) : (root.sel === index ? Theme.overlay : Theme.surface)
                border.width: 1
                border.color: isArmed ? Theme.danger : (root.sel === index ? Theme.accent : Theme.border)
                Behavior on color { ColorAnimation { duration: Theme.animFast } }

                Column {
                    anchors.centerIn: parent
                    spacing: 8
                    Txt {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: btn.modelData.glyph
                        font.family: Theme.symbols
                        font.pixelSize: 30
                        color: btn.isArmed ? Theme.danger : btn.index === 4 ? Theme.danger : Theme.accent
                    }
                    Txt {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: btn.isArmed ? "again?" : btn.modelData.label
                        color: btn.isArmed ? Theme.danger : Theme.subtext
                        font.pixelSize: 11
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onEntered: root.sel = btn.index
                    onClicked: root.run(btn.modelData)
                }
            }
        }
    }

    Item {
        focus: root.shown
        Keys.onLeftPressed: root.sel = (root.sel + 4) % 5
        Keys.onRightPressed: root.sel = (root.sel + 1) % 5
        Keys.onReturnPressed: root.run(root.actions[root.sel])
    }
}
