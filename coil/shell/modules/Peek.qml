import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Widgets
import qs.services
import qs.components

// Window peek (SUPER+Tab): live previews of every window on every workspace.
//   Tab / arrows  move      Enter  go there      type  filter      Esc  close
Overlay {
    id: root
    panel: "peek"
    dim: 0.55
    cardWidth: (screen ? screen.width : 1600) * 0.86
    cardHeight: (screen ? screen.height : 1000) * 0.82

    property int sel: 0
    property string filter: ""

    readonly property var wins: {
        const q = filter.toLowerCase();
        return Hyprland.toplevels.values
            .filter(t => t.lastIpcObject && t.lastIpcObject.address && t.workspace && t.workspace.id > 0)
            .filter(t => !q || ((t.title || "") + " " + (t.lastIpcObject.class || "")).toLowerCase().includes(q))
            .sort((a, b) => a.workspace.id - b.workspace.id
                         || a.lastIpcObject.at[0] - b.lastIpcObject.at[0]
                         || a.lastIpcObject.at[1] - b.lastIpcObject.at[1]);
    }
    onWinsChanged: sel = Math.max(0, Math.min(sel, wins.length - 1))

    onShownChanged: if (shown) {
        Hyprland.refreshToplevels();
        filter = "";
        field.text = "";
        // start on the window after the focused one, like alt-tab
        const a = Hyprland.activeToplevel;
        const i = wins.findIndex(t => t === a);
        sel = wins.length > 1 && i >= 0 ? (i + 1) % wins.length : 0;
        field.forceActiveFocus();
    }

    function go(t) {
        if (!t) return;
        Panels.close();
        Hypr.dispatch('hl.dsp.focus({ window = "address:' + t.lastIpcObject.address + '" })');
    }
    function move(d) { if (wins.length) sel = (sel + d + wins.length) % wins.length; }

    // layout: as many columns as keep tiles near 16:10
    readonly property int n: Math.max(1, wins.length)
    readonly property real areaW: card.width - 48
    readonly property real areaH: card.height - 120
    readonly property int cols: {
        let best = 1, bestW = 0;
        for (let c = 1; c <= n; c++) {
            const rows = Math.ceil(n / c);
            const w = Math.min((areaW - (c - 1) * 18) / c, ((areaH - (rows - 1) * 18) / rows - 34) * 1.6);
            if (w > bestW) { bestW = w; best = c; }
        }
        return best;
    }
    readonly property real tileW: Math.min(560, Math.min((areaW - (cols - 1) * 18) / cols,
                                                      ((areaH - (Math.ceil(n / cols) - 1) * 18) / Math.ceil(n / cols) - 34) * 1.6))
    readonly property real tileH: tileW / 1.6 + 34

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 24
        spacing: 18

        RowLayout {
            Layout.fillWidth: true
            spacing: 12
            Txt { text: "◫"; font.family: Theme.symbols; font.pixelSize: 22; color: Theme.accent }
            Txt { text: "Windows"; font.pixelSize: 20; font.bold: true }
            Txt { text: root.wins.length + " open"; color: Theme.subtext; font.pixelSize: 12; Layout.alignment: Qt.AlignBottom; bottomPadding: 3 }
            Item { Layout.fillWidth: true }
            Txt { text: "Tab / arrows · Enter · type to filter · Esc"; color: Theme.muted; font.pixelSize: 11 }
            Rectangle {
                Layout.preferredWidth: 240; Layout.preferredHeight: 36
                radius: 18
                color: Theme.surface
                border.color: field.activeFocus ? Qt.alpha(Theme.accent, 0.6) : Theme.border
                TextInput {
                    id: field
                    anchors.fill: parent
                    anchors.leftMargin: 16; anchors.rightMargin: 16
                    verticalAlignment: TextInput.AlignVCenter
                    color: Theme.text
                    font.family: Theme.font
                    font.pixelSize: 13
                    clip: true
                    onTextEdited: root.filter = text
                    Keys.onTabPressed: root.move(1)
                    Keys.onBacktabPressed: root.move(-1)
                    Keys.onRightPressed: root.move(1)
                    Keys.onLeftPressed: root.move(-1)
                    Keys.onDownPressed: root.move(root.cols)
                    Keys.onUpPressed: root.move(-root.cols)
                    Keys.onReturnPressed: root.go(root.wins[root.sel])
                    Keys.onEnterPressed: root.go(root.wins[root.sel])
                    Txt { visible: !field.text; text: "filter…"; color: Theme.muted; anchors.verticalCenter: parent.verticalCenter }
                }
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            Flow {
                id: flow
                anchors.centerIn: parent
                width: Math.min(parent.width, root.cols * root.tileW + (root.cols - 1) * 18)
                spacing: 18

                Repeater {
                    model: root.wins
                    delegate: Item {
                        id: tile
                        required property var modelData
                        required property int index
                        readonly property bool picked: root.sel === index
                        readonly property bool focused: Hyprland.activeToplevel === modelData
                        width: root.tileW
                        height: root.tileH
                        scale: picked ? 1.0 : th.hovered ? 0.985 : 0.96
                        opacity: picked || th.hovered ? 1 : 0.78
                        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                        Behavior on opacity { NumberAnimation { duration: 180 } }

                        // pop in, staggered
                        transform: Translate { id: drop; y: 0 }
                        Component.onCompleted: intro.start()
                        SequentialAnimation {
                            id: intro
                            PropertyAction { target: drop; property: "y"; value: 22 }
                            PropertyAction { target: tile; property: "opacity"; value: 0 }
                            PauseAnimation { duration: Math.min(tile.index, 12) * 28 }
                            ParallelAnimation {
                                NumberAnimation { target: drop; property: "y"; to: 0; duration: 320; easing.type: Easing.OutCubic }
                                NumberAnimation { target: tile; property: "opacity"; to: tile.picked ? 1 : 0.78; duration: 260 }
                            }
                        }

                        Rectangle {
                            id: frame
                            width: parent.width
                            height: parent.height - 34
                            radius: 14
                            color: Theme.mantle
                            border.width: tile.picked ? 2 : 1
                            border.color: tile.picked ? Theme.accent : Theme.border
                            Behavior on border.color { ColorAnimation { duration: 150 } }

                            ClippingRectangle {
                                anchors.fill: parent
                                anchors.margins: 6
                                radius: 10
                                color: "transparent"
                                WindowThumb {
                                    anchors.fill: parent
                                    toplevel: tile.modelData
                                    live: root.shown
                                }
                            }
                            // glow under the picked one
                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: -6
                                radius: 18
                                z: -1
                                color: "transparent"
                                border.width: 6
                                border.color: Qt.alpha(Theme.accent, tile.picked ? 0.18 : 0)
                                Behavior on border.color { ColorAnimation { duration: 200 } }
                            }
                            // workspace badge
                            Rectangle {
                                anchors.left: parent.left; anchors.top: parent.top
                                anchors.margins: 12
                                width: 26; height: 22; radius: 8
                                color: Qt.alpha(Theme.base, 0.85)
                                border.color: tile.focused ? Theme.accent : Theme.border
                                Txt {
                                    anchors.centerIn: parent
                                    text: tile.modelData.workspace ? tile.modelData.workspace.id : "?"
                                    font.pixelSize: 11; font.bold: true
                                    color: tile.focused ? Theme.accent : Theme.text
                                }
                            }
                        }
                        Row {
                            anchors.top: frame.bottom; anchors.topMargin: 9
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: Math.min(implicitWidth, parent.width - 8)
                            spacing: 8
                            IconImage {
                                id: icon
                                implicitSize: 18
                                anchors.verticalCenter: parent.verticalCenter
                                readonly property var entry: DesktopEntries.heuristicLookup(tile.modelData.lastIpcObject.class || "")
                                source: entry ? Quickshell.iconPath(entry.icon, true) : ""
                                visible: source != ""
                            }
                            Txt {
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.min(implicitWidth, tile.width - 40)
                                text: tile.modelData.title || tile.modelData.lastIpcObject.class || ""
                                font.pixelSize: 12
                                font.bold: tile.picked
                                color: tile.picked ? Theme.text : Theme.subtext
                            }
                        }

                        HoverHandler { id: th; cursorShape: Qt.PointingHandCursor; onHoveredChanged: if (hovered) root.sel = tile.index }
                        TapHandler { onTapped: root.go(tile.modelData) }
                    }
                }
            }

            Txt {
                anchors.centerIn: parent
                visible: root.wins.length === 0
                text: root.filter ? "no window matches “" + root.filter + "”" : "no windows open"
                color: Theme.subtext
            }
        }
    }
}
