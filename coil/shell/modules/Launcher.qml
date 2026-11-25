import QtQuick
import Quickshell
import qs.services
import qs.components

// App launcher. Prefixes:  ">" run a shell command,  "rc " jump to services,
// "=" quick calculator.
Overlay {
    id: root
    panel: "launcher"
    cardAnchor: "top-left"
    cardWidth: 460
    cardHeight: 520

    property string query: ""
    property int sel: 0

    readonly property var apps: {
        const q = query.trim().toLowerCase();
        const all = DesktopEntries.applications.values.filter(e => !e.noDisplay);
        if (!q || q.startsWith(">") || q.startsWith("=")) return q ? [] : all.slice().sort((x, y) => x.name.localeCompare(y.name)).slice(0, 60);
        const scored = [];
        for (const e of all) {
            const hay = [e.name, e.genericName || "", (e.keywords || []).join(" "), e.comment || ""].join(" ").toLowerCase();
            const n = e.name.toLowerCase();
            let s = n.startsWith(q) ? 0 : n.includes(q) ? 1 : hay.includes(q) ? 2 : -1;
            if (s < 0) {
                // fuzzy subsequence
                let i = 0;
                for (const ch of n) if (ch === q[i]) i++;
                if (i === q.length) s = 3;
            }
            if (s >= 0) scored.push({ e: e, s: s });
        }
        return scored.sort((x, y) => x.s - y.s || x.e.name.localeCompare(y.e.name)).map(x => x.e).slice(0, 60);
    }

    readonly property string calc: {
        if (!query.startsWith("=")) return "";
        const expr = query.slice(1);
        if (!/^[0-9+\-*/().%\s^]+$/.test(expr)) return "";
        try { return String(Function("return (" + expr.replace(/\^/g, "**") + ")")()); } catch (e) { return ""; }
    }

    onShownChanged: if (shown) { query = ""; input.text = ""; sel = 0; input.forceActiveFocus(); }
    onQueryChanged: sel = 0

    function launch() {
        const q = query.trim();
        if (q.startsWith(">")) {
            Quickshell.execDetached(["sh", "-c", q.slice(1)]);
        } else if (q === "rc" || q.startsWith("rc ")) {
            Panels.show("services"); return;
        } else if (apps.length) {
            apps[Math.min(sel, apps.length - 1)].execute();
        }
        Panels.close();
    }

    Column {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 10

        Rectangle {
            width: parent.width
            height: 46
            radius: 23
            color: Theme.surface
            border.color: input.activeFocus ? Theme.accent : Theme.border
            Row {
                anchors.fill: parent
                anchors.leftMargin: 16
                spacing: 10
                Txt { text: "◈"; color: Theme.accent; font.pixelSize: 16; anchors.verticalCenter: parent.verticalCenter }
                TextInput {
                    id: input
                    width: parent.width - 50
                    anchors.verticalCenter: parent.verticalCenter
                    color: Theme.text
                    selectionColor: Theme.accent
                    font.family: Theme.font
                    font.pixelSize: 15
                    onTextChanged: root.query = text
                    Keys.onDownPressed: root.sel = Math.min(root.sel + 1, root.apps.length - 1)
                    Keys.onUpPressed: root.sel = Math.max(root.sel - 1, 0)
                    Keys.onTabPressed: root.sel = (root.sel + 1) % Math.max(1, root.apps.length)
                    Keys.onReturnPressed: root.launch()
                    Keys.onEnterPressed: root.launch()
                    Txt {
                        visible: !input.text
                        text: "search apps   > cmd   = math   rc services"
                        color: Theme.muted
                        font.pixelSize: 14
                    }
                }
            }
        }

        Txt {
            visible: root.calc !== ""
            text: "= " + root.calc
            font.pixelSize: 22
            color: Theme.accent2
            leftPadding: 10
        }

        ListView {
            id: list
            width: parent.width
            height: parent.height - 56
            clip: true
            spacing: 2
            model: root.apps
            currentIndex: root.sel
            highlightMoveDuration: Theme.animFast
            boundsBehavior: Flickable.StopAtBounds
            highlight: Rectangle { radius: 12; color: Qt.alpha(Theme.accent, 0.14); border.color: Qt.alpha(Theme.accent, 0.4) }

            delegate: Item {
                id: entry
                required property var modelData
                required property int index
                width: list.width
                height: 44
                Row {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    spacing: 12
                    Image {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 28; height: 28
                        sourceSize: Qt.size(28, 28)
                        source: Quickshell.iconPath(entry.modelData.icon, "application-x-executable")
                    }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 60
                        Txt { text: entry.modelData.name; width: parent.width; color: entry.index === root.sel ? Theme.accent : Theme.text }
                        Txt {
                            text: entry.modelData.genericName || entry.modelData.comment || ""
                            visible: text !== ""
                            width: parent.width
                            color: Theme.muted
                            font.pixelSize: 11
                        }
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    onEntered: root.sel = entry.index
                    onClicked: { root.sel = entry.index; root.launch(); }
                }
            }
        }
    }
}
