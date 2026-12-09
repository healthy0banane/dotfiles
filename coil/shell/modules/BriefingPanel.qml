import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.components

// Daily briefing (SUPER+U): weather, school, trading bot, manga, system, music.
Overlay {
    id: root
    panel: "briefing"
    cardWidth: Math.min(1000, (screen ? screen.width : 1600) * 0.6)
    cardHeight: Math.min(780, (screen ? screen.height : 1000) * 0.84)
    dim: 0.5

    readonly property var w: Briefing.weather
    readonly property var sc: Briefing.school
    onShownChanged: if (shown) Briefing.refresh(); else Briefing.stopSpeaking()

    function obsidian(note) {
        Panels.close();
        Quickshell.execDetached(["xdg-open", "obsidian://open?vault=" + encodeURIComponent(sc.vault) + "&file=" + encodeURIComponent(note)]);
    }

    component Btn: Rectangle {
        id: b
        property string text: ""
        signal clicked()
        implicitWidth: bt.implicitWidth + 26
        implicitHeight: 32
        radius: 16
        color: bma.containsMouse ? Theme.overlay : Theme.surface
        border.color: Theme.border
        Txt { id: bt; anchors.centerIn: parent; text: b.text; font.pixelSize: 12 }
        MouseArea { id: bma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: b.clicked() }
    }

    // a card with a small heading
    component Card: Rectangle {
        id: c
        property string title: ""
        property string glyph: ""
        property color tint: Theme.accent
        default property alias body: inner.data
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.preferredWidth: 1
        radius: Theme.radius + 2
        color: Theme.mantle
        border.color: Theme.border
        ColumnLayout {
            id: col
            anchors.fill: parent
            anchors.margins: 16
            spacing: 8
            Row {
                spacing: 8
                Txt { text: c.glyph; color: c.tint; font.pixelSize: 14 }
                Txt { text: c.title; color: Theme.subtext; font.pixelSize: 12; font.bold: true }
            }
            Column {
                id: inner
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 6
            }
        }
    }
    component Line: Txt {
        width: parent ? parent.width : 100
        font.pixelSize: 13
        wrapMode: Text.WordWrap
        elide: Text.ElideRight
        maximumLineCount: 2
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 22
        spacing: 14

        // ── header ────────────────────────────────────────
        RowLayout {
            Layout.fillWidth: true
            Column {
                Layout.fillWidth: true
                Txt { text: Briefing.greeting(); font.pixelSize: 26; font.bold: true }
                Txt { text: Qt.formatDate(new Date(), "dddd, d MMMM"); color: Theme.subtext; font.pixelSize: 13 }
            }
            Btn { text: "🔊  Read it to me"; onClicked: Briefing.speak() }
            Btn { text: Briefing.loading ? "…" : "↻"; onClicked: Briefing.refresh() }
        }

        // ── weather ───────────────────────────────────────
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 118
            radius: Theme.radius + 2
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Qt.alpha(Theme.accent, 0.22) }
                GradientStop { position: 1; color: Theme.mantle }
            }
            border.color: Theme.border
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 24; anchors.rightMargin: 24
                spacing: 22
                visible: root.w.temp !== undefined
                Txt { text: root.w.symbol || ""; font.pixelSize: 54 }
                Column {
                    Txt { text: (root.w.temp ?? "") + "°"; font.pixelSize: 40; font.bold: true }
                    Txt { text: (root.w.words || "") + " · feels " + root.w.feels + "°"; color: Theme.subtext; font.pixelSize: 12 }
                }
                Column {
                    spacing: 4
                    Txt { text: "↑ " + root.w.high + "°   ↓ " + root.w.low + "°"; font.pixelSize: 14 }
                    Txt { text: "☂ " + root.w.rain + "% rain   ·   wind " + root.w.wind + " km/h"; color: Theme.subtext; font.pixelSize: 12 }
                    Txt { text: "☀ " + root.w.sunrise + " – " + root.w.sunset; color: Theme.subtext; font.pixelSize: 12 }
                }
                Item { Layout.fillWidth: true }
                Column {
                    visible: !!root.w.tomorrow
                    Txt { text: "tomorrow"; color: Theme.muted; font.pixelSize: 11; anchors.right: parent.right }
                    Txt { text: root.w.tomorrow ? root.w.tomorrow.symbol + "  " + root.w.tomorrow.high + "° / " + root.w.tomorrow.low + "°" : ""; font.pixelSize: 15; anchors.right: parent.right }
                    Txt { text: root.w.tomorrow ? root.w.tomorrow.words + (root.w.tomorrow.rain >= 40 ? " · " + root.w.tomorrow.rain + "% rain" : "") : ""; color: Theme.subtext; font.pixelSize: 11; anchors.right: parent.right }
                }
                Txt { text: root.w.city || ""; color: Theme.muted; font.pixelSize: 11; Layout.alignment: Qt.AlignTop | Qt.AlignRight; topPadding: 12 }
            }
            Txt { anchors.centerIn: parent; visible: root.w.temp === undefined; color: Theme.muted
                  text: root.w.error ? "⚠ " + root.w.error : Briefing.loading ? "loading the weather…" : "" }
        }

        // ── cards ─────────────────────────────────────────
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 14

            Card {
                title: "school"
                glyph: "✎"
                visible: !!root.sc
                Item {
                    width: parent.width
                    height: 64
                    visible: !!(root.sc && root.sc.exam && root.sc.exam.days >= 0)
                    Row {
                        spacing: 12
                        Txt { text: root.sc && root.sc.exam ? String(root.sc.exam.days) : ""; font.pixelSize: 46; font.bold: true; color: Theme.accent }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            Txt { text: root.sc && root.sc.exam ? (root.sc.exam.days === 1 ? "day until the" : root.sc.exam.days === 0 ? "today:" : "days until the") : ""; color: Theme.subtext; font.pixelSize: 12 }
                            Txt { text: root.sc && root.sc.exam ? root.sc.exam.title : ""; font.pixelSize: 15; font.bold: true }
                        }
                    }
                }
                Txt { text: "today"; color: Theme.muted; font.pixelSize: 11; topPadding: 4; visible: !!(root.sc && root.sc.today) }
                Line {
                    visible: !!(root.sc && root.sc.today)
                    text: root.sc && root.sc.today ? (root.sc.today.done ? "✓ " : "☐ ") + root.sc.today.text : ""
                    color: root.sc && root.sc.today && root.sc.today.done ? Theme.ok : Theme.text
                    maximumLineCount: 3
                }
                Txt { text: "homework"; color: Theme.muted; font.pixelSize: 11; topPadding: 4; visible: !!(root.sc && root.sc.tasks.length) }
                Repeater {
                    model: root.sc ? root.sc.tasks.slice(0, 4) : []
                    Line { required property var modelData; text: "☐ " + modelData.text; font.pixelSize: 12; maximumLineCount: 1 }
                }
                Item { width: 1; height: 4 }
                Btn {
                    visible: !!(root.sc && (root.sc.today || root.sc.exam))
                    text: "Open the study plan"
                    onClicked: root.obsidian((root.sc.today || root.sc.exam).note)
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                spacing: 14

                Card {
                    title: "trading bot"
                    glyph: "▲"
                    visible: Trading.available
                    tint: Trading.dayPl < 0 ? Theme.danger : Theme.ok
                    Line {
                        text: !Trading.ok ? "can't reach the bot"
                            : Trading.halted ? "⚠ halted: " + Trading.data.halted
                            : "equity " + Trading.money(Trading.equity) + "  ·  today " + Trading.money(Trading.dayPl, true)
                        color: Trading.halted ? Theme.danger : Theme.text
                    }
                    Line {
                        readonly property var r: Trading.data.report || ({})
                        text: (r.orders || []).length ? (r.orders || []).map(o => o.side + " " + o.qty + " " + o.symbol).join(", ") + " at the open"
                            : (r.notes || [])[0] || "no orders planned"
                        color: Theme.subtext
                        font.pixelSize: 12
                    }
                    MouseArea { width: parent.width; height: 20; cursorShape: Qt.PointingHandCursor; onClicked: Panels.show("trading")
                                Txt { text: "open the dashboard →"; color: Theme.accent; font.pixelSize: 11 } }
                }
                Card {
                    title: "manga"
                    glyph: "📖"
                    Line { visible: !Briefing.newManga.length; text: "no new chapters"; color: Theme.subtext; font.pixelSize: 12 }
                    Repeater {
                        model: Briefing.newManga.slice(0, 3)
                        Line { required property var modelData; text: "NEW  " + modelData.title + (modelData.latestNum ? " · Ch. " + modelData.latestNum : ""); maximumLineCount: 1; font.pixelSize: 12 }
                    }
                    Line {
                        visible: Manga.continueList.length > 0
                        text: Manga.continueList.length ? "continue: " + Manga.continueList[0].title : ""
                        color: Theme.subtext; font.pixelSize: 12; maximumLineCount: 1
                    }
                    MouseArea { width: parent.width; height: 20; cursorShape: Qt.PointingHandCursor; onClicked: Panels.show("manga")
                                Txt { text: "open manga →"; color: Theme.accent; font.pixelSize: 11 } }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                spacing: 14

                Card {
                    id: pc
                    title: "this PC"
                    glyph: "⚙"
                    readonly property var ov: Portage.overview || ({})
                    Line {
                        text: OpenRC.crashedCount ? "⚠ " + OpenRC.crashedCount + " crashed " + (OpenRC.crashedCount === 1 ? "service" : "services") : "✓ all services running"
                        color: OpenRC.crashedCount ? Theme.danger : Theme.text; font.pixelSize: 12
                    }
                    Line {
                        visible: (pc.ov.newsUnread || 0) > 0 || Portage.cfgCount > 0
                        text: [(pc.ov.newsUnread ? pc.ov.newsUnread + (Distro.arch ? " Arch news" : " Gentoo news") : ""),
                               (Portage.cfgCount ? Portage.cfgCount + " config updates" : "")].filter(x => x).join(" · ")
                        color: Theme.warn; font.pixelSize: 12
                    }
                    Line {
                        text: pc.ov.lastSync ? "last sync " + Math.round((Date.now() / 1000 - pc.ov.lastSync) / 86400) + " days ago" : ""
                        color: Theme.subtext; font.pixelSize: 12
                    }
                    Repeater {
                        model: Briefing.data.disks || []
                        Line { required property var modelData; font.pixelSize: 12
                               text: modelData.label + ": " + Math.round(modelData.free / 1e9) + " GB free"
                               color: modelData.used > 0.9 ? Theme.danger : Theme.subtext }
                    }
                }
                Card {
                    title: "music"
                    glyph: "♪"
                    Line {
                        text: Listening.streak > 0 ? Listening.streak + (Listening.streak === 1 ? " day" : " days") + " in a row" : "no streak yet"
                        font.pixelSize: 13
                    }
                    Line {
                        text: Math.round(Listening.weekMinutes / 60 * 10) / 10 + " h this week" + (Notifs.count ? "  ·  " + Notifs.count + " notifications" : "")
                        color: Theme.subtext; font.pixelSize: 12
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Chip {
                label: (Briefing.auto ? "● " : "○ ") + "show every morning"
                active: Briefing.auto
                tint: Briefing.auto ? Theme.accent : Theme.subtext
                onClicked: Briefing.auto = !Briefing.auto
            }
            Item { Layout.fillWidth: true }
            Txt { text: "SUPER+U  ·  “hey coil, good morning”"; color: Theme.muted; font.pixelSize: 11 }
        }
    }
}
