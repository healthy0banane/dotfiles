import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.components

// Screen time (SUPER+K): today's apps and the last 7 days.
Overlay {
    id: root
    panel: "usage"
    cardWidth: Math.min(900, (screen ? screen.width : 1600) * 0.55)
    cardHeight: Math.min(700, (screen ? screen.height : 1000) * 0.78)
    dim: 0.45

    property int range: 1                       // 1 = today, 7 = this week
    readonly property var list: { AppUsage.days; return AppUsage.apps(range); }
    readonly property var week: { AppUsage.days; return AppUsage.week(); }
    readonly property real weekMax: Math.max(3600, ...week.map(d => d.secs))
    readonly property int totalSecs: list.reduce((s, a) => s + a.secs, 0)
    readonly property int gameSecs: list.filter(a => a.game).reduce((s, a) => s + a.secs, 0)
    onShownChanged: if (shown) AppUsage.save()

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 24
        spacing: 16

        RowLayout {
            Layout.fillWidth: true
            Column {
                Layout.fillWidth: true
                Txt { text: "screen time"; color: Theme.subtext; font.pixelSize: 12; font.bold: true }
                Txt { text: AppUsage.fmt(root.totalSecs); font.pixelSize: 34; font.bold: true }
                Txt {
                    text: (root.range === 1 ? "today" : "last 7 days · " + AppUsage.fmt(root.totalSecs / 7) + " a day")
                        + (root.gameSecs >= 60 ? "  ·  " + AppUsage.fmt(root.gameSecs) + " games" : "")
                    color: Theme.subtext; font.pixelSize: 12
                }
            }
            Chip { label: "today"; active: root.range === 1; tint: active ? Theme.accent : Theme.subtext; onClicked: root.range = 1 }
            Chip { label: "7 days"; active: root.range === 7; tint: active ? Theme.accent : Theme.subtext; onClicked: root.range = 7 }
        }

        // ── last 7 days (one series: time at the PC per day) ──
        Item {
            id: chart
            Layout.fillWidth: true
            Layout.preferredHeight: 150
            property int hover: -1
            Rectangle { anchors.left: parent.left; anchors.right: parent.right; y: 120; height: 1; color: Theme.border }
            Row {
                anchors.fill: parent
                Repeater {
                    model: root.week
                    Item {
                        id: day
                        required property var modelData
                        required property int index
                        width: chart.width / 7
                        height: chart.height
                        readonly property real h: Math.max(modelData.secs > 0 ? 3 : 0, 108 * modelData.secs / root.weekMax)
                        Rectangle {                                // rounded top, square at the baseline
                            x: (parent.width - width) / 2
                            width: Math.min(44, parent.width * 0.5)
                            y: 120 - day.h
                            height: day.h
                            radius: Math.min(4, day.h / 2)
                            color: day.index === 6 ? Theme.accent : Qt.alpha(Theme.accent, chart.hover === day.index ? 0.8 : 0.5)
                            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: Math.min(4, parent.height); color: parent.color; visible: day.h > 4 }
                        }
                        Txt {                                      // value only on today's bar
                            visible: day.index === 6 && day.modelData.secs >= 60
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 120 - day.h - 18
                            text: AppUsage.fmt(day.modelData.secs)
                            font.pixelSize: 11
                        }
                        Txt {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 126
                            text: day.modelData.label
                            color: day.index === 6 ? Theme.text : Theme.muted
                            font.pixelSize: 11
                        }
                        MouseArea { anchors.fill: parent; hoverEnabled: true; onEntered: chart.hover = day.index; onExited: if (chart.hover === day.index) chart.hover = -1 }
                    }
                }
            }
            // tooltip: that day's total + top 3 apps
            Rectangle {
                visible: chart.hover >= 0 && root.week[chart.hover] && root.week[chart.hover].secs > 0
                readonly property var d: chart.hover >= 0 ? root.week[chart.hover] : null
                readonly property var topApps: d ? Object.keys(d.parts).sort((a, b) => d.parts[b] - d.parts[a]).slice(0, 3) : []
                x: Math.min(chart.width - width, Math.max(0, (chart.hover + 0.5) * chart.width / 7 - width / 2))
                y: -6
                width: tipCol.implicitWidth + 20
                height: tipCol.implicitHeight + 14
                radius: 8
                color: Theme.surface
                border.color: Theme.border
                z: 5
                Column {
                    id: tipCol
                    anchors.centerIn: parent
                    Txt { text: parent.parent.d ? Qt.formatDate(parent.parent.d.date, "dddd d MMM") + " · " + AppUsage.fmt(parent.parent.d.secs) : ""; font.pixelSize: 12; font.bold: true }
                    Repeater {
                        model: parent.parent.topApps
                        Txt { required property string modelData
                              text: AppUsage.name(modelData) + "  " + AppUsage.fmt(tipCol.parent.d.parts[modelData]); color: Theme.subtext; font.pixelSize: 11 }
                    }
                }
            }
        }

        // ── apps ─────────────────────────────────────────
        ListView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 8
            model: root.list.slice(0, 30)
            boundsBehavior: Flickable.StopAtBounds
            Txt { anchors.centerIn: parent; visible: !root.list.length; color: Theme.muted
                  text: "Nothing counted yet. coil counts the app in focus while you're at the PC." }
            delegate: RowLayout {
                required property var modelData
                width: ListView.view.width
                spacing: 12
                Item {
                    Layout.preferredWidth: 26; Layout.preferredHeight: 26
                    Image { anchors.fill: parent; source: AppUsage.icon(modelData.key); sourceSize: Qt.size(52, 52); visible: status === Image.Ready }
                    Txt { anchors.centerIn: parent; visible: !AppUsage.icon(modelData.key); text: modelData.game ? "🎮" : "▪"; color: Theme.muted }
                }
                Column {
                    Layout.fillWidth: true
                    spacing: 4
                    RowLayout {
                        width: parent.width
                        Txt { text: modelData.name; font.pixelSize: 13; Layout.fillWidth: true; elide: Text.ElideRight }
                        Txt { text: AppUsage.fmt(modelData.secs); color: Theme.subtext; font.pixelSize: 12 }
                    }
                    Rectangle {
                        width: parent.width; height: 6; radius: 3
                        color: Qt.alpha(Theme.text, 0.06)
                        Rectangle {
                            width: Math.max(6, parent.width * modelData.secs / Math.max(1, root.list[0].secs))
                            height: parent.height; radius: 3
                            color: Theme.accent
                        }
                    }
                }
            }
        }
        Txt { text: "counted while you're active (idle after 3 min) · " + (AppUsage.current ? "now: " + AppUsage.name(AppUsage.current) : ""); color: Theme.muted; font.pixelSize: 11 }
    }
}
