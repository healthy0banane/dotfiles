import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.services
import qs.components

// Keybind cheat sheet (SUPER + /). Reads the *live* binds from Hyprland, so
// anything added to hyprland.lua shows up automatically. Binds are grouped by
// the "Category: text" convention in their `description`.
Overlay {
    id: root
    panel: "keys"
    cardWidth: Math.min(1180, (screen ? screen.width : 1400) - 60)
    cardHeight: Math.min(780, (screen ? screen.height : 900) - 80)
    dim: 0.5

    property var groups: []      // [{ name, binds: [{ keys:[...], text }] }]
    property string search: ""

    // category -> [glyph, colour]
    readonly property var style: ({
        "Coil":       ["◈", Theme.accent],
        "Apps":       ["▶", Theme.info],
        "Windows":    ["▣", Theme.accent2],
        "Workspaces": ["⬡", Theme.ok],
        "Wallpaper":  ["▧", "#9ad0ff"],
        "Media":      ["♪", "#c792ea"],
        "Mouse":      ["⇱", Theme.warn],
        "Session":    ["⏻", Theme.danger],
        "Rice":       ["✦", "#f78fb3"],
    })
    readonly property var order: ["Coil", "Wallpaper", "Apps", "Windows", "Workspaces", "Media", "Mouse", "Rice", "Session"]

    onShownChanged: if (shown) { binds.running = true; field.text = ""; field.forceActiveFocus(); }

    function mods(mask) {
        const out = [];
        if (mask & 64) out.push("SUPER");
        if (mask & 4)  out.push("CTRL");
        if (mask & 8)  out.push("ALT");
        if (mask & 1)  out.push("SHIFT");
        return out;
    }
    function keyName(k) {
        const map = {
            "mouse:272": "LMB", "mouse:273": "RMB", "mouse:274": "MMB",
            "mouse_down": "Scroll ↓", "mouse_up": "Scroll ↑",
            "left": "←", "right": "→", "up": "↑", "down": "↓",
            "LEFT": "←", "RIGHT": "→", "UP": "↑", "DOWN": "↓",
            "SLASH": "/", "slash": "/", "SPACE": "Space", "ESCAPE": "Esc", "RETURN": "Enter",
            "XF86AudioRaiseVolume": "Vol +", "XF86AudioLowerVolume": "Vol −",
            "XF86AudioMute": "Mute", "XF86AudioMicMute": "Mic Mute",
            "XF86MonBrightnessUp": "Bright +", "XF86MonBrightnessDown": "Bright −",
            "XF86AudioNext": "⏭", "XF86AudioPrev": "⏮", "XF86AudioPlay": "⏵", "XF86AudioPause": "⏸",
        };
        return map[k] || (k.length === 1 ? k.toUpperCase() : k);
    }
    function fallbackText(b) {
        const m = (b.dispatcher || "").match(/\(([^)]*)\)/);
        return m ? m[1].replace(/[._]/g, " ") : b.dispatcher;
    }

    function build(list) {
        const g = {};
        for (const b of list) {
            let cat = "Other", text = fallbackText(b);
            if (b.has_description && b.description) {
                const i = b.description.indexOf(":");
                if (i > 0) { cat = b.description.slice(0, i).trim(); text = b.description.slice(i + 1).trim(); }
                else text = b.description;
            }
            const keys = [...mods(b.modmask), keyName(b.key)];
            (g[cat] = g[cat] || []).push({ keys: keys, text: text });
        }
        // collapse "Go to workspace 1..10" style runs into one row
        for (const cat in g) {
            const rows = g[cat], seen = {}, out = [];
            for (const r of rows) {
                const base = r.text.replace(/\s\d+$/, " N");
                const kbase = r.keys.slice(0, -1).join("+");
                if (base !== r.text && /^\d$/.test(r.keys[r.keys.length - 1])) {
                    const id = base + "|" + kbase;
                    if (!seen[id]) { seen[id] = { keys: [...r.keys.slice(0, -1), "1 – 0"], text: base.replace(/ N$/, " 1–10") }; out.push(seen[id]); }
                    continue;
                }
                // drop exact duplicates (e.g. play + pause doing the same thing)
                if (!out.some(o => o.text === r.text && o.keys.join() === r.keys.join())) out.push(r);
            }
            g[cat] = out;
        }
        const names = Object.keys(g).sort((a, b) => {
            const ia = order.indexOf(a), ib = order.indexOf(b);
            return (ia < 0 ? 99 : ia) - (ib < 0 ? 99 : ib) || a.localeCompare(b);
        });
        groups = names.map(n => ({ name: n, binds: g[n] }));
    }

    readonly property var filtered: {
        const q = search.trim().toLowerCase();
        if (!q) return groups;
        return groups.map(gr => ({
            name: gr.name,
            binds: gr.binds.filter(b => (gr.name + " " + b.text + " " + b.keys.join(" ")).toLowerCase().includes(q))
        })).filter(gr => gr.binds.length);
    }

    Process {
        id: binds
        command: ["hyprctl", "-j", "binds"]
        stdout: StdioCollector {
            onStreamFinished: { try { root.build(JSON.parse(text)); } catch (e) { console.warn("keybinds:", e); } }
        }
    }

    // subtle diagonal glow behind the content
    Rectangle {
        anchors.fill: parent
        radius: parent.radius
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: Qt.alpha(Theme.accent, 0.07) }
            GradientStop { position: 0.5; color: "transparent" }
            GradientStop { position: 1.0; color: Qt.alpha(Theme.accent2, 0.06) }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 22
        spacing: 16

        // header
        RowLayout {
            Layout.fillWidth: true
            spacing: 14
            Rectangle {
                width: 46; height: 46; radius: 14
                color: Qt.alpha(Theme.accent, 0.15)
                border.color: Qt.alpha(Theme.accent, 0.5)
                Txt { anchors.centerIn: parent; text: "⌨"; font.family: Theme.symbols; font.pixelSize: 24; color: Theme.accent }
            }
            Column {
                Txt { text: "Keybinds"; font.pixelSize: 22; font.bold: true }
                Txt {
                    text: root.groups.reduce((n, g) => n + g.binds.length, 0) + " shortcuts · live from Hyprland"
                    color: Theme.subtext; font.pixelSize: 12
                }
            }
            Item { Layout.fillWidth: true }
            Rectangle {
                Layout.preferredWidth: 300
                implicitHeight: 40; radius: 20
                color: Theme.surface
                border.color: field.activeFocus ? Theme.accent : Theme.border
                Row {
                    anchors.fill: parent; anchors.leftMargin: 14; spacing: 8
                    Txt { text: "⌕"; font.family: Theme.symbols; font.pixelSize: 16; color: Theme.muted; anchors.verticalCenter: parent.verticalCenter }
                    TextInput {
                        id: field
                        width: parent.width - 40
                        anchors.verticalCenter: parent.verticalCenter
                        color: Theme.text
                        font.family: Theme.font
                        font.pixelSize: 14
                        onTextChanged: root.search = text
                        Txt { visible: !field.text; text: "search shortcuts…"; color: Theme.muted }
                    }
                }
            }
        }

        // category cards in a masonry-ish flow
        Flickable {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            contentHeight: flow.implicitHeight
            boundsBehavior: Flickable.StopAtBounds

            Flow {
                id: flow
                width: parent.width
                spacing: 14
                readonly property int cols: Math.max(1, Math.floor((width + spacing) / 360))
                readonly property real colW: (width - spacing * (cols - 1)) / cols

                Repeater {
                    model: root.filtered
                    delegate: Rectangle {
                        id: card
                        required property var modelData
                        required property int index
                        readonly property var st: root.style[modelData.name] || ["•", Theme.subtext]

                        width: flow.colW
                        height: body.implicitHeight + 26
                        radius: Theme.radius
                        color: Theme.mantle
                        border.width: 1
                        border.color: Qt.alpha(st[1], 0.28)

                        // pop-in, staggered per card
                        opacity: 0
                        scale: 0.96
                        Component.onCompleted: appear.start()
                        ParallelAnimation {
                            id: appear
                            PauseAnimation { duration: card.index * 35 }
                            NumberAnimation { target: card; property: "opacity"; to: 1; duration: Theme.anim; easing.type: Easing.OutCubic }
                            NumberAnimation { target: card; property: "scale"; to: 1; duration: Theme.anim; easing.type: Easing.OutBack }
                        }

                        // coloured top edge
                        Rectangle {
                            anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: 16; rightMargin: 16 }
                            height: 2; radius: 1
                            color: card.st[1]
                            opacity: 0.7
                        }

                        Column {
                            id: body
                            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 14; topMargin: 16 }
                            spacing: 6

                            Row {
                                spacing: 8
                                bottomPadding: 4
                                Txt { text: card.st[0]; font.family: Theme.symbols; font.pixelSize: 16; color: card.st[1] }
                                Txt { text: card.modelData.name; font.bold: true; font.pixelSize: 15; color: card.st[1] }
                                Txt { text: card.modelData.binds.length; color: Theme.muted; font.pixelSize: 11; anchors.verticalCenter: parent.verticalCenter }
                            }

                            Repeater {
                                model: card.modelData.binds
                                delegate: Rectangle {
                                    id: rowItem
                                    required property var modelData
                                    width: body.width
                                    height: 32
                                    radius: 8
                                    color: rh.hovered ? Theme.surface : "transparent"
                                    HoverHandler { id: rh }

                                    Txt {
                                        anchors.left: parent.left; anchors.leftMargin: 6
                                        anchors.right: caps.left; anchors.rightMargin: 8
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: rowItem.modelData.text
                                        color: rh.hovered ? Theme.text : Theme.subtext
                                        font.pixelSize: 13
                                    }
                                    Row {
                                        id: caps
                                        anchors.right: parent.right; anchors.rightMargin: 4
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 4
                                        Repeater {
                                            model: rowItem.modelData.keys
                                            delegate: KeyCap {
                                                required property string modelData
                                                label: modelData
                                                tint: card.st[1]
                                                lit: rh.hovered
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        Txt {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: "Esc to close · add  { description = \"Category: what it does\" }  to a bind in hyprland.lua to list it here"
            color: Theme.muted
            font.pixelSize: 11
        }
    }
}
