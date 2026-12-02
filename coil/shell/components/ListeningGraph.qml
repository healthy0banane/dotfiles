import QtQuick
import qs.services

// GitHub-style grid of the last weeks of listening (Listening.qml):
// one square per day, brighter = more music. Hover a day for its minutes.
Column {
    id: root
    property int weeks: 18
    spacing: 8
    readonly property real cell: Math.floor((width - (weeks - 1) * 3) / weeks)

    function hm(m) { return m >= 60 ? Math.floor(m / 60) + " h " + (m % 60) + " min" : m + " min"; }
    property string tip: ""

    Item {
        width: parent.width
        height: 18
        Txt {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: Listening.streak > 0 ? "🔥 " + Listening.streak + "-day streak" : "Listening"
            font.bold: true
            font.pixelSize: Theme.fontSize - 2
            color: Listening.streak > 0 ? Theme.accent : Theme.subtext
        }
        Txt {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: root.tip || ("this week " + root.hm(Listening.weekMinutes))
            font.pixelSize: Theme.fontSize - 4
            color: Theme.subtext
        }
    }

    Row {
        spacing: 3
        Repeater {
            model: root.weeks
            Column {
                id: wk
                required property int index
                spacing: 3
                Repeater {
                    model: 7
                    Rectangle {
                        id: day
                        required property int index
                        // last column ends today; rows are Mon..Sun
                        readonly property date d: {
                            const t = new Date();
                            const dow = (t.getDay() + 6) % 7;
                            const back = (root.weeks - 1 - wk.index) * 7 + (dow - index);
                            const x = new Date(t);
                            x.setDate(t.getDate() - back);
                            return x;
                        }
                        readonly property bool future: d > new Date()
                        readonly property int m: { Listening.version; return Listening.minutes(d); }
                        readonly property real level: m <= 0 ? 0 : Math.min(1, 0.25 + Math.log(1 + m) / Math.log(1 + Math.max(60, Listening.best)) * 0.75)
                        width: root.cell
                        height: root.cell
                        radius: Math.max(2, root.cell * 0.25)
                        visible: !future
                        color: m > 0 ? Qt.alpha(Theme.accent, level) : Qt.alpha(Theme.text, 0.06)
                        border.width: Qt.formatDate(d, "yyyyMMdd") === Qt.formatDate(new Date(), "yyyyMMdd") ? 1 : 0
                        border.color: Theme.accent
                        HoverHandler {
                            onHoveredChanged: root.tip = hovered ? Qt.formatDate(day.d, "ddd d MMM") + " · " + root.hm(day.m) : ""
                        }
                    }
                }
            }
        }
    }
}
