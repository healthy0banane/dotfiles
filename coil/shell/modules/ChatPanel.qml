import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.components

// Type to coil instead of talking (SUPER+X). Everything coil did, by voice or
// typed, with undo / again; reminders and routines on the side.
Overlay {
    id: root
    panel: "chat"
    cardWidth: Math.min(1040, (screen ? screen.width : 1600) * 0.62)
    cardHeight: Math.min(760, (screen ? screen.height : 1000) * 0.82)
    dim: 0.45

    property int editing: -1          // routine being edited (-1 = none, -2 = new)
    onShownChanged: if (shown) { input.text = ""; root.editing = -1; input.forceActiveFocus(); list.positionViewAtEnd(); }

    function send() {
        const t = input.text.trim();
        if (!t) return;
        Assistant.send(t);
        input.text = "";
        pending = t;
    }
    property string pending: ""       // typed, not in the history yet
    Connections {
        target: Assistant
        function onHistoryChanged() {
            if (root.pending && Assistant.history.length && Assistant.history[Assistant.history.length - 1].text === root.pending)
                root.pending = "";
            Qt.callLater(list.positionViewAtEnd);
        }
    }

    component Btn: Rectangle {
        id: b
        property string text: ""
        property color tint: Theme.text
        signal clicked()
        implicitWidth: bt.implicitWidth + 18
        implicitHeight: 24
        radius: 12
        color: bma.containsMouse ? Theme.overlay : "transparent"
        border.color: Theme.border
        Txt { id: bt; anchors.centerIn: parent; text: b.text; font.pixelSize: 11; color: b.tint }
        MouseArea { id: bma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: b.clicked() }
    }

    RowLayout {
        anchors.fill: parent
        anchors.margins: 20
        spacing: 18

        // ── conversation ─────────────────────────────────
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 12

            RowLayout {
                Layout.fillWidth: true
                Txt { text: "coil"; font.pixelSize: 22; font.bold: true }
                Txt { text: "type what you'd say to “hey coil”"; color: Theme.muted; font.pixelSize: 12; Layout.leftMargin: 8; Layout.alignment: Qt.AlignBottom; bottomPadding: 3 }
                Item { Layout.fillWidth: true }
                Txt {
                    text: Voice.state === "thinking" ? (Voice.viaClaude ? "asking Claude…" : "…") : Voice.state === "listening" ? "🎙 listening" : ""
                    color: Theme.accent; font.pixelSize: 12
                }
            }

            ListView {
                id: list
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 14
                model: Assistant.history
                boundsBehavior: Flickable.StopAtBounds
                Txt {
                    anchors.centerIn: parent
                    visible: !Assistant.history.length
                    horizontalAlignment: Text.AlignHCenter
                    color: Theme.muted
                    text: "Nothing yet. Try:\n“remind me in 20 minutes to take the pizza out”\n“gaming time”  ·  “volume 30”  ·  “undo”  ·  “what's on my calendar”"
                }
                delegate: Column {
                    id: row
                    required property var modelData
                    required property int index
                    readonly property var e: modelData
                    width: ListView.view.width
                    spacing: 5
                    // what was said / typed
                    Rectangle {
                        anchors.right: parent.right
                        width: Math.min(parent.width * 0.75, said.implicitWidth + 28)
                        height: said.implicitHeight + 14
                        radius: 14
                        color: Qt.alpha(Theme.accent, 0.2)
                        Txt {
                            id: said
                            anchors.centerIn: parent
                            width: Math.min(row.width * 0.75 - 28, implicitWidth)
                            text: (row.e.source === "voice" ? "🎙 " : "") + row.e.text
                            wrapMode: Text.WordWrap
                            font.pixelSize: 13
                        }
                    }
                    // coil's answer
                    Rectangle {
                        width: Math.min(parent.width * 0.8, ans.implicitWidth + 28)
                        height: ans.implicitHeight + 14
                        radius: 14
                        color: Theme.mantle
                        border.color: row.e.ok ? Theme.border : Qt.alpha(Theme.danger, 0.5)
                        opacity: row.e.undone ? 0.5 : 1
                        Txt {
                            id: ans
                            anchors.centerIn: parent
                            width: Math.min(row.width * 0.8 - 28, implicitWidth)
                            text: (row.e.undone ? "↶ undone · " : "") + (row.e.reply || "✓")
                            color: row.e.ok ? Theme.text : Theme.danger
                            font.strikeout: !!row.e.undone
                            wrapMode: Text.WordWrap
                            font.pixelSize: 13
                        }
                    }
                    Row {
                        spacing: 6
                        Txt {
                            anchors.verticalCenter: parent.verticalCenter
                            text: Qt.formatTime(new Date(row.e.time * 1000), "HH:mm") + (row.e.via === "claude" ? "  ·  understood by Claude" : row.e.via === "routine" ? "  ·  routine" : "")
                            color: Theme.muted; font.pixelSize: 10
                        }
                        Btn { visible: !!(row.e.undo && row.e.undo.length && !row.e.undone); text: "↶ undo"; onClicked: Assistant.undo(row.e) }
                        Btn { text: "↻ again"; onClicked: Assistant.send(row.e.text) }
                    }
                }
                footer: Item {
                    width: list.width
                    height: root.pending ? 40 : 0
                    Rectangle {
                        visible: !!root.pending
                        anchors.right: parent.right; anchors.bottom: parent.bottom
                        width: pt.implicitWidth + 28; height: 30; radius: 14
                        color: Qt.alpha(Theme.accent, 0.12)
                        Txt { id: pt; anchors.centerIn: parent; text: root.pending + "  …"; color: Theme.subtext; font.pixelSize: 13 }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 46
                radius: 23
                color: Theme.surface
                border.color: input.activeFocus ? Theme.accent : Theme.border
                TextInput {
                    id: input
                    anchors.fill: parent
                    anchors.leftMargin: 20; anchors.rightMargin: 20
                    verticalAlignment: TextInput.AlignVCenter
                    color: Theme.text
                    selectionColor: Theme.accent
                    font.family: Theme.font
                    font.pixelSize: 15
                    clip: true
                    Keys.onReturnPressed: root.send()
                    Keys.onEnterPressed: root.send()
                    Keys.onUpPressed: {          // previous thing you typed, like a shell
                        const h = Assistant.history.filter(e => e.source === "text");
                        if (h.length) text = h[h.length - 1].text;
                    }
                    Txt { visible: !input.text; anchors.verticalCenter: parent.verticalCenter
                          text: "open discord and play everlong…   (↑ last command · enter to send)"; color: Theme.muted; font.pixelSize: 14 }
                }
            }
        }

        // ── side: reminders + routines ───────────────────
        Rectangle {
            Layout.preferredWidth: 300
            Layout.fillHeight: true
            radius: Theme.radius + 2
            color: Theme.mantle
            border.color: Theme.border

            Flickable {
                anchors.fill: parent
                anchors.margins: 16
                contentHeight: side.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                Column {
                    id: side
                    width: parent.width
                    spacing: 8

                    Txt { text: "⏰  reminders"; color: Theme.subtext; font.bold: true; font.pixelSize: 12 }
                    Txt { visible: !Assistant.reminders.length; text: "none — say “remind me at 6 to …”"; color: Theme.muted; font.pixelSize: 12; width: parent.width; wrapMode: Text.WordWrap }
                    Repeater {
                        model: Assistant.reminders
                        RowLayout {
                            required property var modelData
                            width: side.width
                            Column {
                                Layout.fillWidth: true
                                Txt { text: Assistant.when(modelData.due) + (modelData.kind === "timer" ? "  ⏱" : ""); color: Theme.accent; font.pixelSize: 11 }
                                Txt { text: modelData.text; width: parent.width; wrapMode: Text.WordWrap; font.pixelSize: 13 }
                            }
                            Btn { text: "✕"; tint: Theme.muted; onClicked: Assistant.deleteReminder(modelData.id) }
                        }
                    }

                    Item { width: 1; height: 12 }
                    Txt { text: "✎  notes"; color: Theme.subtext; font.bold: true; font.pixelSize: 12 }
                    Repeater {
                        model: Assistant.notes
                        RowLayout {
                            required property var modelData
                            width: side.width
                            spacing: 6
                            Txt {
                                text: modelData.done ? "☑" : "☐"; font.pixelSize: 14; color: modelData.done ? Theme.ok : Theme.subtext
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Assistant.setNote(modelData, !modelData.done) }
                            }
                            Txt { text: modelData.text; Layout.fillWidth: true; wrapMode: Text.WordWrap; font.pixelSize: 12
                                  font.strikeout: modelData.done; color: modelData.done ? Theme.muted : Theme.text }
                            Btn { text: "✕"; tint: Theme.muted; onClicked: Assistant.deleteNote(modelData) }
                        }
                    }
                    Rectangle {
                        width: side.width; height: 30; radius: 15
                        color: Theme.surface
                        border.color: noteIn.activeFocus ? Theme.accent : Theme.border
                        TextInput {
                            id: noteIn
                            anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12
                            verticalAlignment: TextInput.AlignVCenter
                            color: Theme.text; font.family: Theme.font; font.pixelSize: 12; selectionColor: Theme.accent; clip: true
                            Keys.onReturnPressed: { Assistant.addNote(text); text = ""; }
                            Txt { visible: !noteIn.text; anchors.verticalCenter: parent.verticalCenter
                                  text: "new note… or say “note: …”"; color: Theme.muted; font.pixelSize: 12 }
                        }
                    }

                    Item { width: 1; height: 12 }
                    RowLayout {
                        width: side.width
                        Txt { text: "▶  routines"; color: Theme.subtext; font.bold: true; font.pixelSize: 12; Layout.fillWidth: true }
                        Btn { text: "+ new"; onClicked: { root.editing = -2; nameIn.text = ""; stepsIn.text = ""; nameIn.forceActiveFocus(); } }
                    }
                    Txt { text: "say the name (“gaming time”) to run it"; color: Theme.muted; font.pixelSize: 11 }
                    Repeater {
                        model: Assistant.routines
                        Rectangle {
                            id: rt
                            required property var modelData
                            required property int index
                            width: side.width
                            height: rc.implicitHeight + 16
                            radius: 10
                            color: rma.containsMouse ? Theme.surface : "transparent"
                            border.color: Theme.border
                            visible: root.editing !== index
                            MouseArea { id: rma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: { root.editing = rt.index; nameIn.text = rt.modelData.name; stepsIn.text = rt.modelData.steps.join("\n"); } }
                            Column {
                                id: rc
                                anchors.fill: parent; anchors.margins: 8
                                spacing: 2
                                RowLayout {
                                    width: parent.width
                                    Txt { text: rt.modelData.name; font.bold: true; font.pixelSize: 13; Layout.fillWidth: true }
                                    Btn { text: "▶ run"; tint: Theme.accent; onClicked: Assistant.send(rt.modelData.name) }
                                }
                                Txt { text: rt.modelData.steps.join("  →  "); color: Theme.subtext; font.pixelSize: 11; width: parent.width; wrapMode: Text.WordWrap }
                            }
                        }
                    }

                    // editor (shared by "new" and editing an existing one)
                    Rectangle {
                        visible: root.editing !== -1
                        width: side.width
                        height: ed.implicitHeight + 20
                        radius: 10
                        color: Theme.surface
                        border.color: Theme.accent
                        Column {
                            id: ed
                            anchors.fill: parent; anchors.margins: 10
                            spacing: 6
                            Txt { text: "name (what you say)"; color: Theme.muted; font.pixelSize: 10 }
                            TextInput { id: nameIn; width: parent.width; color: Theme.text; font.family: Theme.font; font.pixelSize: 13; selectionColor: Theme.accent; clip: true
                                        KeyNavigation.tab: stepsIn }
                            Rectangle { width: parent.width; height: 1; color: Theme.border }
                            Txt { text: "steps, one per line — anything you'd say to coil"; color: Theme.muted; font.pixelSize: 10 }
                            TextEdit { id: stepsIn; width: parent.width; color: Theme.text; font.family: Theme.font; font.pixelSize: 12; selectionColor: Theme.accent
                                       wrapMode: TextEdit.Wrap; Rectangle { anchors.fill: parent; color: "transparent"; border.color: Theme.border; anchors.margins: -4; radius: 4; z: -1 }
                                       height: Math.max(80, contentHeight) }
                            Item { width: 1; height: 4 }
                            Row {
                                spacing: 6
                                Btn { text: "save"; tint: Theme.accent; onClicked: {
                                    const list = Assistant.routines.slice();
                                    const r = { name: nameIn.text.trim().toLowerCase(), steps: stepsIn.text.split("\n").map(s => s.trim()).filter(s => s) };
                                    if (root.editing === -2) list.push(r); else list[root.editing] = r;
                                    Assistant.saveRoutines(list);
                                    root.editing = -1;
                                } }
                                Btn { text: "cancel"; onClicked: root.editing = -1 }
                                Btn { visible: root.editing >= 0; text: "delete"; tint: Theme.danger; onClicked: {
                                    const list = Assistant.routines.slice(); list.splice(root.editing, 1);
                                    Assistant.saveRoutines(list); root.editing = -1;
                                } }
                            }
                        }
                    }
                    Item { width: 1; height: 12 }
                    Txt { text: "▦  window layouts"; color: Theme.subtext; font.bold: true; font.pixelSize: 12 }
                    Txt { text: "say “coding layout” to arrange the windows"; color: Theme.muted; font.pixelSize: 11 }
                    Repeater {
                        model: Object.keys(Assistant.layouts)
                        RowLayout {
                            required property string modelData
                            readonly property var lay: Assistant.layouts[modelData]
                            width: side.width
                            Column {
                                Layout.fillWidth: true
                                Txt { text: modelData; font.bold: true; font.pixelSize: 13 }
                                Txt { text: "workspace " + lay.workspace + " · " + lay.windows.map(w => w.class).join(", ")
                                      color: Theme.subtext; font.pixelSize: 11; width: parent.width; elide: Text.ElideRight }
                            }
                            Btn { text: "▶"; tint: Theme.accent; onClicked: Assistant.applyLayout(modelData) }
                            Btn { text: "✕"; tint: Theme.muted; onClicked: Assistant.deleteLayout(modelData) }
                        }
                    }
                    Rectangle {
                        width: side.width; height: 30; radius: 15
                        color: Theme.surface
                        border.color: layIn.activeFocus ? Theme.accent : Theme.border
                        TextInput {
                            id: layIn
                            anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12
                            verticalAlignment: TextInput.AlignVCenter
                            color: Theme.text; font.family: Theme.font; font.pixelSize: 12; selectionColor: Theme.accent; clip: true
                            Keys.onReturnPressed: { Assistant.saveLayout(text); text = ""; }
                            Txt { visible: !layIn.text; anchors.verticalCenter: parent.verticalCenter
                                  text: "save this workspace as… (enter)"; color: Theme.muted; font.pixelSize: 12 }
                        }
                    }

                }
            }
        }
    }
}
