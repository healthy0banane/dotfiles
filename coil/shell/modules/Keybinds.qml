import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.services
import qs.components

// Shortcut sheet (SUPER + / or SUPER + F1). Reads the *live* binds from
// Hyprland, grouped by the "Category: text" convention in their description.
//   left:   categories — click to jump, the one in view is highlighted
//   middle: every shortcut, with section headers; type to search
//   bottom: a keyboard map — hover a shortcut to light up its keys,
//           click a key to show only the shortcuts that use it
// Colours are shades of the current theme accent (wallpaper / song).
Overlay {
    id: root
    panel: "keys"
    cardWidth: Math.min(1420, Math.max(980, (screen ? screen.width : 1600) * 0.6))
    cardHeight: Math.min(940, (screen ? screen.height : 1000) * 0.8)
    dim: 0.55

    // ── data ──────────────────────────────────────────────
    property string raw: ""
    property var all: []            // [{ cat, text, keys: [labels], ids: [key ids], hay }]
    property var cats: []           // category names in order
    property var keyCount: ({})     // key id → number of shortcuts using it
    property string search: ""
    property string keyFilter: ""   // pinned keyboard key
    property var hoverIds: []       // keys of the hovered shortcut
    property string hoverKey: ""    // keyboard key under the mouse
    property string current: ""     // section in view

    readonly property var order: ["Coil", "Music", "Wallpaper", "Apps", "Windows", "Workspaces", "Media", "Mouse", "Rice", "Session"]
    readonly property var glyphs: ({
        Coil: "◈", Music: "♫", Wallpaper: "▧", Apps: "▶", Windows: "▣", Workspaces: "⬡",
        Media: "♪", Mouse: "⇱", Rice: "✦", Session: "⏻", Other: "•"
    })
    // shades of the accent, one per category, so the sheet follows the theme
    function catColor(name) {
        const i = Math.max(0, cats.indexOf(name)), n = Math.max(1, cats.length);
        if (!Theme.colorful) return Qt.hsla(0, 0, 0.95 - 0.35 * i / n, 1);
        const h = ((Theme.hue + (i - n / 2) * 0.045) % 1 + 1) % 1;
        return Qt.hsla(h, 0.62, 0.72, 1);
    }

    onShownChanged: if (shown) {
        search = ""; keyFilter = ""; hoverIds = []; hoverKey = "";
        binds.running = true;
        field.forceActiveFocus();
    }

    Process {
        id: binds
        command: ["hyprctl", "-j", "binds"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (text === root.raw) return;          // unchanged since last time: keep everything
                root.raw = text;
                try { root.build(JSON.parse(text)); }
                catch (e) { root.raw = ""; console.warn("keybinds:", e); }   // try again next time
            }
        }
    }

    function mods(mask) {
        const out = [];
        if (mask & 64) out.push("SUPER");
        if (mask & 4)  out.push("CTRL");
        if (mask & 8)  out.push("ALT");
        if (mask & 1)  out.push("SHIFT");
        return out;
    }
    readonly property var labels: ({
        "mouse:272": "LMB", "mouse:273": "RMB", "mouse:274": "MMB", mouse_down: "Scroll ↓", mouse_up: "Scroll ↑",
        left: "←", right: "→", up: "↑", down: "↓", LEFT: "←", RIGHT: "→", UP: "↑", DOWN: "↓",
        SLASH: "/", slash: "/", SPACE: "Space", space: "Space", ESCAPE: "Esc", Escape: "Esc", RETURN: "Enter", Return: "Enter",
        XF86AudioRaiseVolume: "Vol +", XF86AudioLowerVolume: "Vol −", XF86AudioMute: "Mute", XF86AudioMicMute: "Mic",
        XF86MonBrightnessUp: "☀ +", XF86MonBrightnessDown: "☀ −",
        XF86AudioNext: "⏭", XF86AudioPrev: "⏮", XF86AudioPlay: "⏯", XF86AudioPause: "⏯"
    })
    readonly property var ids: ({
        left: "LEFT", right: "RIGHT", up: "UP", down: "DOWN", SLASH: "/", slash: "/", space: "SPACE",
        ESCAPE: "ESC", Escape: "ESC", RETURN: "ENTER", Return: "ENTER", TAB: "TAB", Tab: "TAB",
        minus: "-", equal: "=", comma: ",", period: ".", grave: "`", semicolon: ";", apostrophe: "'",
        bracketleft: "[", bracketright: "]", backslash: "\\", BACKSPACE: "BKSP", BackSpace: "BKSP",
        XF86AudioRaiseVolume: "VOLUP", XF86AudioLowerVolume: "VOLDOWN", XF86AudioMute: "MUTE", XF86AudioMicMute: "MIC",
        XF86MonBrightnessUp: "BRIUP", XF86MonBrightnessDown: "BRIDOWN",
        XF86AudioNext: "NEXT", XF86AudioPrev: "PREV", XF86AudioPlay: "PLAY", XF86AudioPause: "PLAY"
    })
    function label(k) { return labels[k] ?? (k.length === 1 ? k.toUpperCase() : k); }
    function keyId(k) { return ids[k] ?? k.toUpperCase(); }

    function build(list) {
        const g = {};
        for (const b of list) {
            let cat = "Other";
            let text = ((b.dispatcher || "").match(/\(([^)]*)\)/) || [, b.dispatcher])[1].replace(/[._]/g, " ");
            if (b.has_description && b.description) {
                const i = b.description.indexOf(":");
                if (i > 0) { cat = b.description.slice(0, i).trim(); text = b.description.slice(i + 1).trim(); }
                else text = b.description;
            }
            const m = mods(b.modmask);
            (g[cat] = g[cat] || []).push({ cat, text, keys: [...m, label(b.key)], ids: [...m, keyId(b.key)] });
        }
        const counts = {};
        const out = [];
        const names = Object.keys(g).sort((a, b) => {
            const ia = order.indexOf(a), ib = order.indexOf(b);
            return (ia < 0 ? 99 : ia) - (ib < 0 ? 99 : ib) || a.localeCompare(b);
        });
        for (const cat of names) {
            const seen = {};
            const rows = [];
            for (const r of g[cat]) {
                for (const id of r.ids) counts[id] = (counts[id] || 0) + 1;
                // "Go to workspace 1..10" → one row
                const last = r.keys[r.keys.length - 1];
                if (/\s\d+$/.test(r.text) && /^\d$/.test(last)) {
                    const id = r.text.replace(/\s\d+$/, "") + "|" + r.keys.slice(0, -1).join("+");
                    if (!seen[id]) {
                        const keys = [...r.keys.slice(0, -1), "1 – 0"];
                        seen[id] = { cat, text: r.text.replace(/\s\d+$/, " 1–10"), keys: keys, alts: [keys],
                                     ids: [...r.ids.slice(0, -1), "1", "2", "3", "4", "5", "6", "7", "8", "9", "0"] };
                        rows.push(seen[id]);
                    }
                    continue;
                }
                // same action on several keys → one row ("◆ R  or  ◆ Space");
                // exact duplicates (play + pause doing the same thing) are dropped
                const twin = rows.find(o => o.text === r.text);
                if (!twin) { r.alts = [r.keys]; rows.push(r); }
                else if (!twin.alts.some(k => k.join() === r.keys.join())) {
                    twin.alts.push(r.keys);
                    twin.ids = [...new Set([...twin.ids, ...r.ids])];
                }
            }
            for (const r of rows) {
                r.hay = (r.cat + " " + r.text + " " + r.alts.map(k => k.join(" ")).join(" ")).toLowerCase();
                out.push(r);
            }
        }
        keyCount = counts;
        cats = names;
        all = out;
    }

    readonly property var rows: {
        const q = search.trim().toLowerCase(), kf = keyFilter;
        return all.filter(r => (!q || q.split(/\s+/).every(w => r.hay.includes(w))) && (!kf || r.ids.includes(kf)));
    }
    onRowsChanged: {
        model.clear();
        for (const r of rows) model.append({ cat: r.cat, text: r.text, keys: r.alts.map(k => k.join("\u0001")).join("\u0002"), kids: r.ids.join("\u0001") });
        list.contentY = list.originY;
    }
    ListModel { id: model }

    function countIn(cat) { return rows.filter(r => r.cat === cat).length; }
    function jump(cat) {
        for (let i = 0; i < model.count; i++) {
            if (model.get(i).cat !== cat) continue;
            const from = list.contentY;
            list.positionViewAtIndex(i, ListView.Beginning);
            const to = Math.max(list.originY, list.contentY - 38);   // show the section header too
            list.contentY = from;
            scroll.to = to;
            scroll.restart();
            return;
        }
    }

    // ── look ──────────────────────────────────────────────
    // soft accent glow in the corners
    Rectangle {
        anchors.fill: parent
        radius: parent.radius
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: Qt.alpha(Theme.accent, 0.08) }
            GradientStop { position: 0.45; color: "transparent" }
            GradientStop { position: 1.0; color: Qt.alpha(Theme.accent2, 0.07) }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 22
        spacing: 16

        // ── header ────────────────────────────────────────
        RowLayout {
            Layout.fillWidth: true
            spacing: 14

            Rectangle {
                Layout.preferredWidth: 44; Layout.preferredHeight: 44
                radius: 14
                color: Qt.alpha(Theme.accent, 0.14)
                border.color: Qt.alpha(Theme.accent, 0.45)
                Txt { anchors.centerIn: parent; text: "⌨"; font.family: Theme.symbols; font.pixelSize: 22; color: Theme.accent }
            }
            Column {
                spacing: 2
                Txt { text: "Shortcuts"; font.pixelSize: 21; font.bold: true }
                Txt {
                    text: root.rows.length === root.all.length
                        ? root.all.length + " shortcuts · " + root.cats.length + " groups · live from Hyprland"
                        : root.rows.length + " of " + root.all.length + " shortcuts"
                    color: Theme.subtext
                    font.pixelSize: 12
                }
            }
            Item { Layout.fillWidth: true }

            // pinned key, from the keyboard map
            Rectangle {
                visible: root.keyFilter !== ""
                Layout.preferredHeight: 34
                Layout.preferredWidth: pinRow.implicitWidth + 24
                radius: 17
                color: Qt.alpha(Theme.accent, 0.14)
                border.color: Qt.alpha(Theme.accent, 0.5)
                Row {
                    id: pinRow
                    anchors.centerIn: parent
                    spacing: 8
                    Txt { text: "key"; color: Theme.subtext; font.pixelSize: 12; anchors.verticalCenter: parent.verticalCenter }
                    KeyCap { label: root.keyFilter; lit: true; anchors.verticalCenter: parent.verticalCenter }
                    Txt { text: "✕"; color: Theme.subtext; font.pixelSize: 12; anchors.verticalCenter: parent.verticalCenter }
                }
                TapHandler { onTapped: root.keyFilter = "" }
                HoverHandler { cursorShape: Qt.PointingHandCursor }
            }

            // search
            Rectangle {
                Layout.preferredWidth: 320
                Layout.preferredHeight: 40
                radius: 20
                color: Theme.surface
                border.color: field.activeFocus ? Qt.alpha(Theme.accent, 0.7) : Theme.border
                Behavior on border.color { ColorAnimation { duration: Theme.animFast } }
                Txt {
                    anchors.left: parent.left; anchors.leftMargin: 15
                    anchors.verticalCenter: parent.verticalCenter
                    text: "⌕"; font.family: Theme.symbols; font.pixelSize: 16; color: Theme.muted
                }
                TextInput {
                    id: field
                    anchors.left: parent.left; anchors.leftMargin: 40
                    anchors.right: parent.right; anchors.rightMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    color: Theme.text
                    font.family: Theme.font
                    font.pixelSize: 14
                    clip: true
                    focus: root.shown
                    text: root.search
                    onTextEdited: root.search = text
                    Keys.onUpPressed: root.step(-1)
                    Keys.onDownPressed: root.step(1)
                    Keys.onTabPressed: root.step(1)
                    Keys.onBacktabPressed: root.step(-1)
                    Txt { visible: !field.text; text: "type to search…"; color: Theme.muted }
                }
            }
        }

        // ── body: sections + list ─────────────────────────
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 18

            // sections
            Column {
                Layout.preferredWidth: 196
                Layout.alignment: Qt.AlignTop
                spacing: 3

                Repeater {
                    model: root.cats
                    delegate: Item {
                        id: sec
                        required property string modelData
                        readonly property int n: root.countIn(modelData)
                        readonly property bool here: root.current === modelData
                        readonly property color c: root.catColor(modelData)
                        width: 196
                        height: 34
                        opacity: n ? 1 : 0.35
                        Behavior on opacity { NumberAnimation { duration: Theme.animFast } }

                        Rectangle {
                            anchors.fill: parent
                            radius: 11
                            color: sec.here ? Qt.alpha(sec.c, 0.14) : sh.hovered ? Theme.surface : "transparent"
                            Behavior on color { ColorAnimation { duration: Theme.anim } }
                        }
                        Rectangle {                     // marker for the section in view
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            width: 3
                            height: sec.here ? 18 : 0
                            radius: 2
                            color: sec.c
                            Behavior on height { NumberAnimation { duration: Theme.anim; easing.type: Easing.OutBack } }
                        }
                        Txt {
                            x: 14
                            anchors.verticalCenter: parent.verticalCenter
                            width: 18
                            horizontalAlignment: Text.AlignHCenter
                            text: root.glyphs[sec.modelData] ?? "•"
                            font.family: Theme.symbols
                            color: sec.c
                        }
                        Txt {
                            x: 40
                            anchors.verticalCenter: parent.verticalCenter
                            text: sec.modelData
                            font.pixelSize: 13
                            font.bold: sec.here
                            color: sec.here ? Theme.text : Theme.subtext
                        }
                        Txt {
                            anchors.right: parent.right; anchors.rightMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            text: sec.n
                            font.pixelSize: 11
                            color: sec.here ? sec.c : Theme.muted
                        }
                        HoverHandler { id: sh; cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: root.jump(sec.modelData) }
                    }
                }
            }

            // every shortcut, grouped
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                ListView {
                    id: list
                    anchors.fill: parent
                    clip: true
                    model: model
                    spacing: 2
                    boundsBehavior: Flickable.StopAtBounds
                    cacheBuffer: 400
                    reuseItems: true

                    section.property: "cat"
                    section.delegate: Item {
                        required property string section
                        width: list.width
                        height: 38
                        Row {
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 8
                            x: 8
                            spacing: 9
                            Txt { text: root.glyphs[section] ?? "•"; font.family: Theme.symbols; color: root.catColor(section) }
                            Txt { text: section.toUpperCase(); font.pixelSize: 11; font.bold: true; font.letterSpacing: 1.6; color: root.catColor(section) }
                        }
                        Rectangle {
                            anchors.bottom: parent.bottom; anchors.bottomMargin: 4
                            x: 8; width: parent.width - 16; height: 1
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0; color: Qt.alpha(root.catColor(section), 0.45) }
                                GradientStop { position: 1; color: "transparent" }
                            }
                        }
                    }

                    delegate: Rectangle {
                        id: row
                        required property int index
                        required property string cat
                        required property string text
                        required property string keys
                        required property string kids
                        readonly property color c: root.catColor(cat)
                        readonly property bool hot: rh.hovered
                        width: list.width
                        height: 36
                        radius: 10
                        color: hot ? Qt.alpha(c, 0.10) : "transparent"
                        Behavior on color { ColorAnimation { duration: Theme.animFast } }

                        Rectangle {
                            anchors.left: parent.left; anchors.leftMargin: 2
                            anchors.verticalCenter: parent.verticalCenter
                            width: 3; height: row.hot ? 18 : 6; radius: 2
                            color: row.c
                            opacity: row.hot ? 1 : 0.35
                            Behavior on height { NumberAnimation { duration: Theme.animFast } }
                        }
                        Txt {
                            anchors.left: parent.left; anchors.leftMargin: 16
                            anchors.right: caps.left; anchors.rightMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            text: row.text
                            font.pixelSize: 13
                            color: row.hot ? Theme.text : Qt.tint(Theme.subtext, Qt.alpha(Theme.text, 0.55))
                        }
                        Row {
                            id: caps
                            anchors.right: parent.right; anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 4
                            // each way to trigger it, "or" between them
                            Repeater {
                                model: row.keys.split("\u0002")
                                delegate: Row {
                                    id: combo
                                    required property string modelData
                                    required property int index
                                    spacing: 4
                                    Txt {
                                        visible: combo.index > 0
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "or "
                                        font.pixelSize: 11
                                        color: Theme.muted
                                    }
                                    Repeater {
                                        model: combo.modelData.split("\u0001")
                                        delegate: KeyCap {
                                            required property string modelData
                                            label: modelData
                                            tint: row.c
                                            lit: row.hot
                                        }
                                    }
                                }
                            }
                        }
                        HoverHandler {
                            id: rh
                            onHoveredChanged: root.hoverIds = hovered ? row.kids.split("\u0001") : []
                        }

                        // rows slide in, staggered
                        ListView.onPooled: { opacity = 1; tx.x = 0; }
                        Component.onCompleted: if (index < 24) intro.start()
                        transform: Translate { id: tx }
                        ParallelAnimation {
                            id: intro
                            PropertyAction { target: row; property: "opacity"; value: 0 }
                            PropertyAction { target: tx; property: "x"; value: 14 }
                            SequentialAnimation {
                                PauseAnimation { duration: Math.max(0, row.index) * 14 }
                                ParallelAnimation {
                                    NumberAnimation { target: row; property: "opacity"; to: 1; duration: 260; easing.type: Easing.OutCubic }
                                    NumberAnimation { target: tx; property: "x"; to: 0; duration: 340; easing.type: Easing.OutCubic }
                                }
                            }
                        }
                    }

                    onContentYChanged: {
                        const it = itemAt(20, contentY + 46);
                        if (it && it.cat) root.current = it.cat;
                    }
                    onCountChanged: Qt.callLater(() => { const it = itemAt(20, contentY + 46); root.current = it && it.cat ? it.cat : ""; })

                    NumberAnimation { id: scroll; target: list; property: "contentY"; duration: 380; easing.type: Easing.OutCubic }
                }

                // fade at the top and bottom edges
                Rectangle {
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                    height: 28
                    gradient: Gradient {
                        GradientStop { position: 0; color: "transparent" }
                        GradientStop { position: 1; color: Theme.base }
                    }
                }

                // nothing matches
                Column {
                    anchors.centerIn: parent
                    visible: root.rows.length === 0 && root.all.length > 0
                    spacing: 6
                    Txt { anchors.horizontalCenter: parent.horizontalCenter; text: "∅"; font.pixelSize: 32; color: Theme.muted }
                    Txt {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.keyFilter ? "nothing uses " + root.keyFilter + (root.search ? " and matches “" + root.search + "”" : "")
                                             : "no shortcut matches “" + root.search + "”"
                        color: Theme.subtext
                    }
                }
            }
        }

        // ── keyboard map ──────────────────────────────────
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: map.height + 44
            radius: Theme.radius
            color: Qt.alpha(Theme.mantle, 0.7)
            border.color: Theme.border

            Item {
                id: map
                anchors.centerIn: parent
                anchors.verticalCenterOffset: 8
                width: Math.min(parent.width - 40, 900)
                // [id, label, width in key units]; id "" is a gap
                readonly property var layout: [
                    [["ESC", "Esc", 1], ["", "", 0.5], ["F1", "F1", 1], ["F2", "F2", 1], ["F3", "F3", 1], ["F4", "F4", 1], ["", "", 0.25],
                     ["F5", "F5", 1], ["F6", "F6", 1], ["F7", "F7", 1], ["F8", "F8", 1], ["", "", 0.25], ["F9", "F9", 1], ["F10", "F10", 1],
                     ["F11", "F11", 1], ["F12", "F12", 1], ["", "", 0.5], ["PREV", "⏮", 1], ["PLAY", "⏯", 1], ["NEXT", "⏭", 1]],
                    [["`", "`", 1], ["1", "1", 1], ["2", "2", 1], ["3", "3", 1], ["4", "4", 1], ["5", "5", 1], ["6", "6", 1], ["7", "7", 1],
                     ["8", "8", 1], ["9", "9", 1], ["0", "0", 1], ["-", "-", 1], ["=", "=", 1], ["BKSP", "⌫", 2], ["", "", 0.5],
                     ["VOLDOWN", "🔉", 1], ["VOLUP", "🔊", 1], ["MUTE", "🔇", 1]],
                    [["TAB", "Tab", 1.5], ["Q", "Q", 1], ["W", "W", 1], ["E", "E", 1], ["R", "R", 1], ["T", "T", 1], ["Y", "Y", 1], ["U", "U", 1],
                     ["I", "I", 1], ["O", "O", 1], ["P", "P", 1], ["[", "[", 1], ["]", "]", 1], ["\\", "\\", 1.5], ["", "", 0.5],
                     ["BRIDOWN", "☀−", 1], ["BRIUP", "☀+", 1], ["MIC", "Mic", 1]],
                    [["CAPS", "Caps", 1.75], ["A", "A", 1], ["S", "S", 1], ["D", "D", 1], ["F", "F", 1], ["G", "G", 1], ["H", "H", 1], ["J", "J", 1],
                     ["K", "K", 1], ["L", "L", 1], [";", ";", 1], ["'", "'", 1], ["ENTER", "Enter", 2.25]],
                    [["SHIFT", "Shift", 2.25], ["Z", "Z", 1], ["X", "X", 1], ["C", "C", 1], ["V", "V", 1], ["B", "B", 1], ["N", "N", 1], ["M", "M", 1],
                     [",", ",", 1], [".", ".", 1], ["/", "/", 1], ["SHIFT", "Shift", 2.75], ["", "", 1.5], ["UP", "↑", 1]],
                    [["CTRL", "Ctrl", 1.25], ["SUPER", "◆", 1.25], ["ALT", "Alt", 1.25], ["SPACE", "", 6.25], ["ALT", "Alt", 1.25],
                     ["SUPER", "◆", 1.25], ["", "", 1.25], ["CTRL", "Ctrl", 1.25], ["", "", 0.5], ["LEFT", "←", 1], ["DOWN", "↓", 1], ["RIGHT", "→", 1]]
                ]
                readonly property real units: 18.5
                readonly property real u: width / units
                readonly property real gap: Math.max(3, u * 0.09)
                height: layout.length * u * 0.82

                Repeater {
                    model: map.layout.length
                    Row {
                        id: kr
                        required property int index
                        y: index * map.u * 0.82
                        Repeater {
                            model: map.layout[kr.index]
                            Item {
                                id: key
                                required property var modelData
                                readonly property string kid: modelData[0]
                                readonly property int n: kid ? (root.keyCount[kid] || 0) : 0
                                readonly property bool inRow: kid !== "" && root.hoverIds.includes(kid)
                                readonly property bool pinned: kid !== "" && root.keyFilter === kid
                                width: map.u * modelData[2]
                                height: map.u * 0.82

                                Rectangle {
                                    visible: key.kid !== ""
                                    anchors.fill: parent
                                    anchors.margins: map.gap / 2
                                    radius: Math.min(8, map.u * 0.16)
                                    color: key.inRow || key.pinned ? Qt.alpha(Theme.accent, 0.34)
                                         : kh.hovered ? Theme.overlay
                                         : key.n ? Qt.alpha(Theme.accent, Math.min(0.22, 0.05 + key.n * 0.035))
                                         : Qt.alpha(Theme.surface, 0.6)
                                    border.width: 1
                                    border.color: key.inRow || key.pinned ? Theme.accent
                                                : key.n ? Qt.alpha(Theme.accent, 0.25) : Qt.alpha(Theme.border, 0.6)
                                    Behavior on color { ColorAnimation { duration: 120 } }
                                    Behavior on border.color { ColorAnimation { duration: 120 } }
                                    scale: key.inRow ? 1.06 : 1
                                    Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }

                                    Txt {
                                        anchors.centerIn: parent
                                        text: key.modelData[1]
                                        font.pixelSize: Math.max(9, map.u * (key.modelData[1].length > 2 ? 0.2 : 0.27))
                                        font.family: /[⏮⏯⏭🔉🔊🔇☀◆]/.test(key.modelData[1]) ? Theme.symbols : Theme.font
                                        font.bold: key.n > 0
                                        color: key.inRow || key.pinned ? Theme.text : key.n ? Theme.text : Theme.muted
                                    }
                                    // used-by dots
                                    Row {
                                        anchors.bottom: parent.bottom; anchors.bottomMargin: 3
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        spacing: 2
                                        visible: key.n > 0 && !["SUPER", "ALT", "SHIFT", "CTRL"].includes(key.kid)
                                        Repeater {
                                            model: Math.min(key.n, 4)
                                            Rectangle { width: 3; height: 3; radius: 1.5; color: Qt.alpha(Theme.accent, 0.8) }
                                        }
                                    }
                                }
                                HoverHandler {
                                    id: kh
                                    enabled: key.kid !== ""
                                    cursorShape: key.n ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onHoveredChanged: root.hoverKey = hovered ? key.kid : (root.hoverKey === key.kid ? "" : root.hoverKey)
                                }
                                TapHandler {
                                    enabled: key.n > 0
                                    onTapped: root.keyFilter = root.keyFilter === key.kid ? "" : key.kid
                                }
                            }
                        }
                    }
                }
            }

            // what's under the mouse / help
            Txt {
                anchors.left: parent.left; anchors.leftMargin: 16
                anchors.top: parent.top; anchors.topMargin: 10
                text: root.hoverKey
                    ? root.hoverKey + " · " + (root.keyCount[root.hoverKey] || 0) + " shortcut" + ((root.keyCount[root.hoverKey] || 0) === 1 ? "" : "s") + " · click to filter"
                    : "hover a shortcut to see its keys · click a key to filter"
                font.pixelSize: 11
                color: Theme.muted
            }
            Txt {
                anchors.right: parent.right; anchors.rightMargin: 16
                anchors.top: parent.top; anchors.topMargin: 10
                text: "↑↓ sections · Esc close"
                font.pixelSize: 11
                color: Theme.muted
            }
        }
    }

    function step(d) {
        const present = cats.filter(c => countIn(c) > 0);
        if (!present.length) return;
        const i = present.indexOf(current);
        jump(present[Math.max(0, Math.min(present.length - 1, (i < 0 ? 0 : i + d)))]);
    }
}
