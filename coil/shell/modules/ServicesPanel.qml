import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.components

// systemd service manager panel (system + user units).
// User services are controlled directly; system services go through pkexec.
Overlay {
    id: root
    panel: "services"
    cardAnchor: "center"
    cardWidth: 620
    cardHeight: 560

    property string scope: "user"    // user | system
    property string filter: "all"    // all | started | crashed | default
    property string search: ""

    onShownChanged: if (shown) { Systemd.refresh(); field.text = ""; field.forceActiveFocus(); }

    readonly property var rows: {
        let src;
        if (scope === "user") {
            // merge every installed user script with its status
            const st = {};
            for (const s of Systemd.userServices) st[s.name] = s.state;
            const names = new Set([...Systemd.userAvailable, ...Object.keys(st)]);
            src = [...names].sort().map(n => ({ name: n, state: st[n] || "stopped" }));
        } else {
            src = Systemd.systemServices.map(s => Systemd.crashed.includes(s.name) ? { name: s.name, state: "crashed" } : s);
        }
        return src.filter(s =>
            (filter === "all"
             || (filter === "started" && s.state === "started")
             || (filter === "crashed" && s.state === "crashed")
             || (filter === "enabled" && Systemd.defaultRunlevel.includes(s.name)))
            && (!search || s.name.includes(search.toLowerCase())));
    }

    function act(name, action) {
        if (scope === "user") Systemd.userAction(name, action);
        else Systemd.systemAction(name, action);
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Txt { text: "⚙"; font.family: Theme.symbols; font.pixelSize: 22; color: Theme.accent }
            Column {
                Layout.fillWidth: true
                Txt { text: "systemd"; font.pixelSize: 18; font.bold: true }
                Txt {
                    text: Systemd.systemServices.filter(s => s.state === "started").length + " system up · "
                          + Systemd.userStarted + " user up · "
                          + (Systemd.crashedCount ? Systemd.crashedCount + " crashed" : "nothing crashed")
                    color: Systemd.crashedCount ? Theme.danger : Theme.subtext
                    font.pixelSize: 11
                }
            }
            // scope switch
            Rectangle {
                implicitWidth: sw.implicitWidth + 8; implicitHeight: 32; radius: 16
                color: Theme.surface; border.color: Theme.border
                Row {
                    id: sw
                    anchors.centerIn: parent
                    Repeater {
                        model: ["user", "system"]
                        delegate: Chip {
                            required property string modelData
                            label: modelData
                            active: root.scope === modelData
                            tint: active ? Theme.accent : Theme.subtext
                            onClicked: root.scope = modelData
                        }
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 32; radius: 16
                color: Theme.surface
                border.color: field.activeFocus ? Theme.accent : Theme.border
                TextInput {
                    id: field
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    verticalAlignment: TextInput.AlignVCenter
                    color: Theme.text
                    font.family: Theme.font
                    font.pixelSize: 13
                    onTextChanged: root.search = text
                    Txt { visible: !field.text; text: "filter services…"; color: Theme.muted; anchors.verticalCenter: parent.verticalCenter }
                }
            }
            Repeater {
                model: root.scope === "system" ? ["all", "started", "enabled", "crashed"] : ["all", "started"]
                delegate: Chip {
                    required property string modelData
                    label: modelData
                    active: root.filter === modelData
                    tint: modelData === "crashed" && Systemd.crashedCount ? Theme.danger : (active ? Theme.accent : Theme.subtext)
                    onClicked: root.filter = modelData
                }
            }
        }

        ListView {
            id: lv
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 4
            model: root.rows
            boundsBehavior: Flickable.StopAtBounds

            delegate: Rectangle {
                id: row
                required property var modelData
                width: lv.width
                height: 42
                radius: 12
                color: hover.hovered ? Theme.surface : "transparent"

                HoverHandler { id: hover }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 8
                    spacing: 10

                    Rectangle {
                        width: 9; height: 9; radius: 5
                        color: Systemd.stateColor(row.modelData.state)
                        SequentialAnimation on opacity {
                            running: row.modelData.state === "crashed" || row.modelData.state === "starting"
                            loops: Animation.Infinite
                            NumberAnimation { to: 0.25; duration: 600 }
                            NumberAnimation { to: 1; duration: 600 }
                        }
                    }
                    Txt { text: row.modelData.name; Layout.fillWidth: true }
                    Txt {
                        visible: root.scope === "system" && Systemd.defaultRunlevel.includes(row.modelData.name)
                        text: "enabled"; color: Theme.muted; font.pixelSize: 10
                    }
                    Txt {
                        text: row.modelData.state
                        color: Systemd.stateColor(row.modelData.state)
                        font.pixelSize: 11
                        Layout.preferredWidth: 64
                    }
                    Row {
                        opacity: hover.hovered ? 1 : 0.35
                        Behavior on opacity { NumberAnimation { duration: Theme.animFast } }
                        Chip {
                            visible: row.modelData.state !== "started"
                            glyph: "⏵"; tint: Theme.ok
                            onClicked: root.act(row.modelData.name, row.modelData.state === "crashed" ? "restart" : "start")
                        }
                        Chip {
                            visible: row.modelData.state === "started"
                            glyph: "↻"; tint: Theme.accent2
                            onClicked: root.act(row.modelData.name, "restart")
                        }
                        Chip {
                            visible: row.modelData.state === "started" || row.modelData.state === "crashed"
                            glyph: "■"; tint: Theme.danger
                            onClicked: root.act(row.modelData.name, "stop")
                        }
                    }
                }
            }
        }

        Txt {
            Layout.fillWidth: true
            text: root.scope === "system" ? "system actions ask for your password via polkit (pkexec)" : "user units live in ~/.config/systemd/user and /usr/lib/systemd/user"
            color: Theme.muted
            font.pixelSize: 10
            horizontalAlignment: Text.AlignHCenter
        }
    }
}
