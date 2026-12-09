import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.services
import qs.components

// Coil Settings (SUPER + I): the rice and the Gentoo system in one window.
//   Look      – wallpaper, palette, transitions
//   Effects   – every Fx toggle, night light, shell shortcuts
//   Gentoo    – sync age, pending updates, news and config counts, one-click
//               sync / update / clean-up with live progress
//   Packages  – search, details, USE flags (toggle → package.use/zz-coil + rebuild)
//   Config    – pending ._cfg files with a diff, keep mine / use new
//   News      – read Gentoo news
// Everything that needs root opens kitty through bin/coil-portage, so you see
// the exact command and type the password yourself.
Overlay {
    id: root
    panel: "settings"
    cardWidth: Math.min(1200, Math.max(980, (screen ? screen.width : 1600) * 0.62))
    cardHeight: Math.min(780, (screen ? screen.height : 1000) * 0.82)
    dim: 0.5

    property string page: "look"
    readonly property var pages: [
        { id: "look",     glyph: "✦", label: "Look" },
        { id: "effects",  glyph: "◈", label: "Effects" },
        { id: "gentoo",   glyph: "⬡", label: Distro.arch ? "System" : "Gentoo" },
        { id: "packages", glyph: "▤", label: "Packages" },
        { id: "config",   glyph: "⚠", label: "Config files" },
        { id: "news",     glyph: "✉", label: "News" }
    ]
    function badge(id) {
        if (id === "gentoo") return Portage.updateCount > 0 ? String(Portage.updateCount) : "";
        if (id === "config") return Portage.cfgCount ? String(Portage.cfgCount) : "";
        if (id === "news")   return Portage.newsUnread ? String(Portage.newsUnread) : "";
        return "";
    }

    onShownChanged: {
        Portage.watching = shown;
        if (shown) Portage.refresh();
    }

    IpcHandler {
        target: "settings"
        function open(page: string): void { root.page = page || "look"; Panels.show("settings"); }
    }

    // ── small building blocks ─────────────────────────────
    component Btn: Rectangle {
        id: btn
        property string text: ""
        property string glyph: ""
        property color tint: Theme.accent
        property bool primary: false
        signal clicked()
        implicitWidth: row.implicitWidth + 26
        implicitHeight: 34
        radius: 17
        opacity: enabled ? 1 : 0.4
        color: primary ? (ma.containsMouse && enabled ? Qt.lighter(tint, 1.1) : tint)
                       : (ma.containsMouse && enabled ? Theme.overlay : Theme.surface)
        border.color: primary ? "transparent" : Theme.border
        Behavior on color { ColorAnimation { duration: Theme.animFast } }
        Row {
            id: row
            anchors.centerIn: parent
            spacing: 7
            Txt { visible: btn.glyph !== ""; text: btn.glyph; font.family: Theme.symbols; font.pixelSize: 15
                  color: btn.primary ? Theme.base : btn.tint }
            Txt { text: btn.text; font.pixelSize: 13; font.bold: btn.primary
                  color: btn.primary ? Theme.base : Theme.text }
        }
        MouseArea {
            id: ma
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: btn.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: if (btn.enabled) btn.clicked()
        }
    }

    component Heading: Column {
        property string title: ""
        property string sub: ""
        spacing: 2
        Txt { text: parent.title; font.pixelSize: 22; font.bold: true }
        Txt { text: parent.sub; color: Theme.subtext; font.pixelSize: 12; visible: text !== "" }
    }

    component Section: Txt {
        font.bold: true
        color: Theme.subtext
        font.pixelSize: 12
        topPadding: 6
    }

    component Stat: Rectangle {
        id: st
        property string glyph: ""
        property string value: ""
        property string label: ""
        property color tint: Theme.accent
        signal clicked()
        Layout.fillWidth: true
        implicitHeight: 84
        radius: Theme.radius
        color: sma.containsMouse ? Theme.overlay : Theme.surface
        border.color: Theme.border
        Behavior on color { ColorAnimation { duration: Theme.animFast } }
        Column {
            anchors.left: parent.left; anchors.leftMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            Row {
                spacing: 8
                Txt { text: st.glyph; font.family: Theme.symbols; font.pixelSize: 18; color: st.tint }
                Txt { text: st.value; font.pixelSize: 20; font.bold: true; color: st.tint }
            }
            Txt { text: st.label; color: Theme.subtext; font.pixelSize: 11 }
        }
        MouseArea { id: sma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: st.clicked() }
    }

    component Field: Rectangle {
        id: fld
        property alias text: input.text
        property string placeholder: ""
        property alias input: input
        implicitHeight: 36
        radius: 18
        color: Theme.surface
        border.color: input.activeFocus ? Theme.accent : Theme.border
        TextInput {
            id: input
            anchors.fill: parent
            anchors.leftMargin: 16; anchors.rightMargin: 16
            verticalAlignment: TextInput.AlignVCenter
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: 13
            clip: true
            Txt { visible: !input.text; text: fld.placeholder; color: Theme.muted; anchors.verticalCenter: parent.verticalCenter }
        }
    }

    // ── layout ────────────────────────────────────────────
    RowLayout {
        anchors.fill: parent
        spacing: 0

        // sidebar
        Rectangle {
            Layout.fillHeight: true
            Layout.preferredWidth: 224
            color: Theme.mantle

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 4

                Row {
                    Layout.bottomMargin: 14
                    Layout.leftMargin: 6
                    spacing: 10
                    Txt { text: "◈"; font.family: Theme.symbols; font.pixelSize: 26; color: Theme.accent }
                    Column {
                        Txt { text: "coil"; font.pixelSize: 18; font.bold: true }
                        Txt { text: "settings"; color: Theme.subtext; font.pixelSize: 11 }
                    }
                }

                Repeater {
                    model: root.pages
                    delegate: Rectangle {
                        id: nav
                        required property var modelData
                        required property int index
                        readonly property bool active: root.page === modelData.id
                        readonly property string count: root.badge(modelData.id)
                        Layout.fillWidth: true
                        implicitHeight: 40
                        radius: 12
                        color: active ? Qt.alpha(Theme.accent, 0.16) : (nma.containsMouse ? Theme.surface : "transparent")
                        Behavior on color { ColorAnimation { duration: Theme.animFast } }
                        // the rice half and the system half
                        Rectangle {
                            visible: nav.index === 2
                            anchors.bottom: parent.top; anchors.bottomMargin: 6
                            anchors.left: parent.left; anchors.right: parent.right
                            anchors.leftMargin: 10; anchors.rightMargin: 10
                            height: 1; color: Theme.border
                        }
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12; anchors.rightMargin: 10
                            spacing: 10
                            Txt { text: nav.modelData.glyph; font.family: Theme.symbols; font.pixelSize: 16
                                  color: nav.active ? Theme.accent : Theme.subtext; Layout.preferredWidth: 20 }
                            Txt { text: nav.modelData.label; Layout.fillWidth: true
                                  color: nav.active ? Theme.text : Theme.subtext; font.bold: nav.active }
                            Rectangle {
                                visible: nav.count !== ""
                                implicitWidth: Math.max(22, bt.implicitWidth + 12); implicitHeight: 20; radius: 10
                                color: nav.modelData.id === "config" ? Theme.danger : Qt.alpha(Theme.accent, 0.25)
                                Txt { id: bt; anchors.centerIn: parent; text: nav.count; font.pixelSize: 10; font.bold: true
                                      color: nav.modelData.id === "config" ? Theme.base : Theme.accent }
                            }
                        }
                        MouseArea { id: nma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: root.page = nav.modelData.id }
                    }
                }

                Item { Layout.fillHeight: true }

                // running / last job
                Rectangle {
                    Layout.fillWidth: true
                    visible: !!Portage.job.label
                    implicitHeight: jobCol.implicitHeight + 20
                    radius: 12
                    color: Theme.surface
                    border.color: Portage.job.status === "failed" ? Theme.danger
                                : Portage.jobRunning ? Qt.alpha(Theme.accent, 0.6) : Theme.border
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.page = "gentoo" }
                    Column {
                        id: jobCol
                        anchors.left: parent.left; anchors.right: parent.right
                        anchors.top: parent.top; anchors.margins: 10
                        spacing: 6
                        Txt {
                            width: parent.width
                            text: (Portage.jobRunning ? "● " : Portage.job.status === "ok" ? "✓ " : "✗ ") + (Portage.job.label || "")
                            color: Portage.job.status === "failed" ? Theme.danger : Portage.jobRunning ? Theme.accent : Theme.ok
                            font.pixelSize: 12; font.bold: true
                        }
                        Rectangle {
                            visible: Portage.jobRunning && Portage.job.total > 0
                            width: parent.width; height: 6; radius: 3; color: Theme.overlay
                            Rectangle {
                                height: parent.height; radius: 3; color: Theme.accent
                                width: parent.width * (Portage.job.total ? Portage.job.done / Portage.job.total : 0)
                                Behavior on width { NumberAnimation { duration: Theme.anim } }
                            }
                        }
                        Txt {
                            width: parent.width
                            text: Portage.job.waiting ? "waiting for you in the terminal"
                                : Portage.jobRunning && Portage.job.total ? Portage.job.done + " / " + Portage.job.total + " · " + (Portage.job.package || "").split("::")[0]
                                : Portage.jobRunning ? "running…" : Portage.ago(Portage.job.ended)
                            color: Portage.job.waiting ? Theme.warn : Theme.subtext; font.pixelSize: 10
                        }
                    }
                }
            }
        }

        // pages
        StackLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.margins: 22
            currentIndex: root.pages.findIndex(p => p.id === root.page)

            // ── Look ──────────────────────────────────────
            ColumnLayout {
                spacing: 14
                Heading { title: "Look"; sub: "Colours come from the wallpaper, or from the cover of the song that's playing." }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 18
                    Rectangle {
                        Layout.preferredWidth: 400
                        Layout.preferredHeight: 225
                        radius: Theme.radius
                        color: Theme.surface
                        clip: true
                        Image {
                            anchors.fill: parent
                            source: Walls.current ? "file://" + Walls.current : ""
                            sourceSize.width: 800
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                        }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Panels.show("walls") }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 10
                        Txt { text: Walls.name(Walls.current) || "no wallpaper"; font.pixelSize: 17; font.bold: true; Layout.fillWidth: true }
                        Txt {
                            text: (Theme.fromSong ? "♫ following the song cover" : "following the wallpaper")
                                  + (Theme.colorful ? "" : " · black and white")
                            color: Theme.subtext; font.pixelSize: 12
                        }
                        Flow {
                            Layout.fillWidth: true
                            spacing: 8
                            Btn { glyph: "▧"; text: "Choose…"; primary: true; onClicked: Panels.show("walls") }
                            Btn { glyph: "⤨"; text: "Random"; onClicked: Walls.random() }
                            Btn { glyph: "◀"; text: ""; onClicked: Walls.step(-1) }
                            Btn { glyph: "▶"; text: ""; onClicked: Walls.step(1) }
                        }
                        Txt { text: Walls.files.length + " wallpapers in " + Walls.dir.replace(Quickshell.env("HOME"), "~"); color: Theme.muted; font.pixelSize: 11 }
                    }
                }

                Section { text: "Palette" }
                Flow {
                    Layout.fillWidth: true
                    spacing: 10
                    Repeater {
                        model: [["accent", "accent"], ["accent2", "accent 2"], ["base", "base"], ["surface", "surface"],
                                ["border", "border"], ["text", "text"], ["subtext", "subtext"], ["ok", "ok"], ["warn", "warn"], ["danger", "danger"]]
                        delegate: Column {
                            required property var modelData
                            spacing: 4
                            Rectangle {
                                width: 64; height: 40; radius: 10
                                color: Theme[modelData[0]]
                                border.color: Theme.border
                            }
                            Txt { text: parent.modelData[1]; font.pixelSize: 10; color: Theme.subtext }
                            Txt { text: Theme.hex(Theme[parent.modelData[0]]); font.pixelSize: 9; color: Theme.muted }
                        }
                    }
                }

                Section { text: "Wallpaper transition" }
                Flow {
                    Layout.fillWidth: true
                    spacing: 6
                    Repeater {
                        model: Walls.transitions
                        delegate: Chip {
                            required property string modelData
                            label: modelData
                            active: Walls.transition === modelData
                            tint: active ? Theme.accent : Theme.subtext
                            onClicked: Walls.transition = modelData
                        }
                    }
                }

                Section { text: "Change wallpaper automatically" }
                Flow {
                    Layout.fillWidth: true
                    spacing: 6
                    Repeater {
                        model: [[0, "off"], [10, "every 10 min"], [30, "every 30 min"], [60, "every hour"], [240, "every 4 h"]]
                        delegate: Chip {
                            required property var modelData
                            label: modelData[1]
                            active: Walls.rotateMinutes === modelData[0]
                            tint: active ? Theme.accent : Theme.subtext
                            onClicked: Walls.rotateMinutes = modelData[0]
                        }
                    }
                }
                Item { Layout.fillHeight: true }
            }

            // ── Effects ───────────────────────────────────
            Flickable {
                contentHeight: fxCol.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                ColumnLayout {
                    id: fxCol
                    width: parent.width
                    spacing: 14
                    Heading { title: "Effects"; sub: "Click to switch. Music effects only run while something plays." }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 3
                        columnSpacing: 10; rowSpacing: 10
                        Repeater {
                            model: Fx.names
                            delegate: Tile {
                                required property var modelData
                                readonly property var glyphs: ({
                                    songColors: "◐", visualizer: "▁▃▅", pulse: "◉", lyrics: "♪", crossfade: "⇄",
                                    drops: "⤢", daylight: "☀", living: "✧", history: "▦", flash: "✺",
                                    bounce: "⬡", pet: "☻", intro: "◈"
                                })
                                Layout.fillWidth: true
                                glyph: glyphs[modelData[0]] || "•"
                                title: modelData[1]
                                sub: Fx[modelData[0]] ? "on" : "off"
                                on: Fx[modelData[0]]
                                onClicked: Fx.toggle(modelData[0])
                            }
                        }
                    }

                    Section { text: "Night light" }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10
                        Tile {
                            Layout.fillWidth: true
                            glyph: "☾"; title: "Night light"
                            sub: NightLight.enabled ? "on" : "off"
                            on: NightLight.enabled
                            onClicked: NightLight.toggle()
                        }
                        Tile {
                            Layout.fillWidth: true
                            glyph: "◷"; title: "On a schedule"
                            sub: NightLight.startHour + ":00 – " + NightLight.endHour + ":00"
                            on: NightLight.scheduled
                            onClicked: {
                                if (NightLight.scheduled) NightLight.scheduled = false;
                                else { NightLight.scheduled = true; NightLight.setEnabled(NightLight.shouldBeOn()); }
                            }
                        }
                    }

                    Section { text: "Shell" }
                    Flow {
                        Layout.fillWidth: true
                        spacing: 8
                        Btn { glyph: "⌨"; text: "Shortcut sheet"; onClicked: Panels.show("keys") }
                        Btn { glyph: "⚙"; text: "OpenRC services"; onClicked: Panels.show("services") }
                        Btn { glyph: "◈"; text: "Replay intro"; onClicked: { Panels.close(); Quickshell.execDetached(["quickshell", "-c", "coil", "ipc", "call", "intro", "play"]); } }
                        Btn { glyph: "↻"; text: "Restart shell"; tint: Theme.warn
                              onClicked: Quickshell.execDetached(["sh", "-c", "$HOME/.local/bin/coild env; $HOME/.local/bin/coild restart"]) }
                    }
                }
            }

            // ── Gentoo ────────────────────────────────────
            ColumnLayout {
                spacing: 14
                Heading {
                    title: Distro.arch ? Distro.name : "Gentoo"
                    sub: (Portage.overview.profile || "") + "  ·  kernel " + (Portage.overview.kernel || "")
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    Stat {
                        glyph: "⟳"; value: Portage.ago(Portage.overview.lastSync); label: "last sync"
                        tint: Portage.overview.lastSync && Date.now() / 1000 - Portage.overview.lastSync > 14 * 86400 ? Theme.warn : Theme.accent
                    }
                    Stat {
                        glyph: "⬆"
                        value: Portage.checking ? "…" : Portage.updateCount < 0 ? "?" : String(Portage.updateCount)
                        label: Portage.checking ? "checking…" : Portage.updateCount < 0 ? "updates · click to check" : "pending changes"
                        tint: Portage.updateCount > 0 ? Theme.warn : Theme.accent
                        onClicked: Portage.checkUpdates()
                    }
                    Stat {
                        glyph: "▤"; value: String(Portage.overview.installed || 0)
                        label: (Portage.overview.world || 0) + " picked by you"
                        onClicked: root.page = "packages"
                    }
                    Stat {
                        glyph: "⚠"; value: String(Portage.cfgCount); label: "config files to review"
                        tint: Portage.cfgCount ? Theme.danger : Theme.ok
                        onClicked: root.page = "config"
                    }
                    Stat {
                        glyph: "✉"; value: String(Portage.newsUnread); label: "unread news"
                        tint: Portage.newsUnread ? Theme.info : Theme.ok
                        onClicked: root.page = "news"
                    }
                }

                // actions
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Btn { glyph: "⟳"; text: "Sync"; enabled: !Portage.jobRunning; onClicked: Portage.run(["sync"], "Sync") }
                    Btn { glyph: "⬆"; text: "Update everything"; primary: true; enabled: !Portage.jobRunning; onClicked: Portage.run(["world"], Distro.arch ? "Update everything" : "Update @world") }
                    Btn { glyph: "✂"; text: "Clean up"; enabled: !Portage.jobRunning; onClicked: Portage.run(["depclean"], "Clean up") }
                    Btn { glyph: "⌕"; text: Portage.checking ? "Checking…" : "Check for updates"; enabled: !Portage.checking; onClicked: Portage.checkUpdates() }
                    Item { Layout.fillWidth: true }
                    Txt { text: "opens a terminal · sudo asks for your password"; color: Theme.muted; font.pixelSize: 10 }
                }

                // job
                Rectangle {
                    Layout.fillWidth: true
                    visible: Portage.jobRunning
                    implicitHeight: 78
                    radius: Theme.radius
                    color: Theme.surface
                    border.color: Qt.alpha(Theme.accent, 0.5)
                    ColumnLayout {
                        anchors.fill: parent; anchors.margins: 14
                        spacing: 6
                        RowLayout {
                            Layout.fillWidth: true
                            Txt { text: Portage.job.label || ""; font.bold: true; Layout.fillWidth: true }
                            Txt { text: Portage.job.total ? Portage.job.done + " of " + Portage.job.total + " done" : ""; color: Theme.subtext; font.pixelSize: 12 }
                        }
                        Rectangle {
                            Layout.fillWidth: true; height: 8; radius: 4; color: Theme.overlay
                            Rectangle {
                                height: parent.height; radius: 4; color: Theme.accent
                                width: parent.width * (Portage.job.total ? (Portage.job.done + 0.5 * (Portage.job.current > Portage.job.done)) / Portage.job.total : 0)
                                Behavior on width { NumberAnimation { duration: Theme.anim } }
                            }
                        }
                        Txt {
                            Layout.fillWidth: true
                            text: Portage.job.waiting ? "⚠ waiting for you in the terminal"
                                : (Portage.job.package ? "building " + Portage.job.package.split("::")[0] + " · " : "") + (Portage.job.last || "")
                            color: Portage.job.waiting ? Theme.warn : Theme.muted; font.pixelSize: 11
                        }
                    }
                }

                // pending changes
                RowLayout {
                    Layout.fillWidth: true
                    Section { text: "Pending changes"; Layout.fillWidth: true }
                    Repeater {
                        model: ["upgrade", "new", "rebuild", "downgrade"]
                        delegate: Txt {
                            required property string modelData
                            readonly property int n: Portage.updates ? Portage.updates.items.filter(i => i.kind === modelData).length : 0
                            visible: n > 0
                            text: n + " " + modelData + (n === 1 ? "" : "s")
                            color: root.kindColor(modelData); font.pixelSize: 11
                        }
                    }
                    Txt { text: Portage.updates ? "checked " + Portage.ago(Portage.updates.time) : ""; color: Theme.muted; font.pixelSize: 11 }
                }
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: Theme.radius
                    color: Theme.mantle
                    border.color: Theme.border
                    clip: true
                    Txt {
                        anchors.centerIn: parent
                        visible: !Portage.updates || Portage.updates.items.length === 0
                        horizontalAlignment: Text.AlignHCenter
                        text: Portage.checking ? "asking Portage… (about 10 seconds)"
                            : !Portage.updates ? "Not checked yet — press “Check for updates”."
                            : Portage.updates.blocked ? "Portage reports a conflict. Run “Update everything” to see it in the terminal."
                            : "✓ Everything is up to date."
                        color: Portage.updates && !Portage.updates.blocked ? Theme.ok : Theme.subtext
                    }
                    ListView {
                        id: updList
                        anchors.fill: parent; anchors.margins: 6
                        model: Portage.updates ? Portage.updates.items : []
                        boundsBehavior: Flickable.StopAtBounds
                        delegate: RowLayout {
                            required property var modelData
                            width: updList.width
                            height: 28
                            spacing: 10
                            Rectangle {
                                Layout.leftMargin: 8
                                implicitWidth: 70; implicitHeight: 18; radius: 9
                                color: Qt.alpha(root.kindColor(parent.modelData.kind), 0.18)
                                Txt { anchors.centerIn: parent; text: parent.parent.modelData.kind; font.pixelSize: 10; color: root.kindColor(parent.parent.modelData.kind) }
                            }
                            Txt { text: parent.modelData.cpv; Layout.fillWidth: true; font.pixelSize: 12 }
                            Txt { text: parent.modelData.old ? "from " + parent.modelData.old : ""; color: Theme.muted; font.pixelSize: 11 }
                            Txt { text: parent.modelData.binary ? "binary" : ""; color: Theme.info; font.pixelSize: 10; Layout.rightMargin: 8 }
                        }
                    }
                }
            }

            // ── Packages ──────────────────────────────────
            RowLayout {
                spacing: 16
                ColumnLayout {
                    Layout.preferredWidth: 340
                    Layout.fillHeight: true
                    spacing: 10
                    Heading { title: "Packages"; sub: "Search everything in your repositories." }
                    Field {
                        id: pkgField
                        Layout.fillWidth: true
                        placeholder: "search packages…"
                        input.onTextChanged: searchLater.restart()
                        Timer { id: searchLater; interval: 280; onTriggered: Portage.search(pkgField.text) }
                    }
                    ListView {
                        id: resList
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        spacing: 2
                        model: Portage.results
                        boundsBehavior: Flickable.StopAtBounds
                        delegate: Rectangle {
                            id: res
                            required property var modelData
                            readonly property bool sel: Portage.info && Portage.info.atom === modelData.atom
                            width: resList.width
                            height: 50
                            radius: 10
                            color: sel ? Qt.alpha(Theme.accent, 0.16) : rma.containsMouse ? Theme.surface : "transparent"
                            Column {
                                anchors.left: parent.left; anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.leftMargin: 10; anchors.rightMargin: 10
                                Row {
                                    spacing: 6
                                    Txt { text: res.modelData.atom.split("/")[1]; font.bold: true; font.pixelSize: 13 }
                                    Txt { text: res.modelData.atom.split("/")[0]; color: Theme.muted; font.pixelSize: 11 }
                                    Txt { visible: res.modelData.installed; text: "● installed"; color: Theme.ok; font.pixelSize: 10 }
                                }
                                Txt { text: res.modelData.desc; color: Theme.subtext; font.pixelSize: 11; width: parent.width }
                            }
                            MouseArea { id: rma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: Portage.load(res.modelData.atom) }
                        }
                        Txt {
                            anchors.centerIn: parent
                            visible: !Portage.results.length
                            text: Portage.searching ? "searching…" : pkgField.text.length > 1 ? "nothing found" : "type at least two letters"
                            color: Theme.muted
                        }
                    }
                }

                Rectangle { Layout.fillHeight: true; width: 1; color: Theme.border }

                // details
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Txt {
                        anchors.centerIn: parent
                        visible: !Portage.info
                        text: Portage.loadingInfo ? "loading…" : "pick a package"
                        color: Theme.muted
                    }
                    ColumnLayout {
                        id: det
                        anchors.fill: parent
                        visible: !!Portage.info && !Portage.info.missing
                        spacing: 10
                        readonly property var p: Portage.info || ({})
                        readonly property bool inst: (p.installed || []).length > 0

                        RowLayout {
                            Layout.fillWidth: true
                            Column {
                                Layout.fillWidth: true
                                Txt { text: det.p.atom || ""; font.pixelSize: 19; font.bold: true }
                                Txt { text: det.p.desc || ""; color: Theme.subtext; font.pixelSize: 12; width: parent.width; wrapMode: Text.WordWrap; elide: Text.ElideNone }
                            }
                        }
                        Flow {
                            Layout.fillWidth: true
                            spacing: 14
                            Txt { text: det.inst ? "installed " + det.p.installed.join(", ") : "not installed"
                                  color: det.inst ? Theme.ok : Theme.muted; font.pixelSize: 12 }
                            Txt { text: det.p.best ? "newest " + det.p.best : "no stable version (testing only)"
                                  color: det.p.best && det.inst && det.p.installed.indexOf(det.p.best) < 0 ? Theme.warn : Theme.subtext
                                  font.pixelSize: 12 }
                            Txt { text: "licence " + (det.p.license || "?"); color: Theme.muted; font.pixelSize: 12 }
                            Txt { text: det.p.homepage || ""; color: Theme.info; font.pixelSize: 12
                                  MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                              onClicked: Quickshell.execDetached(["xdg-open", parent.text]) } }
                        }
                        RowLayout {
                            spacing: 8
                            Btn { visible: !det.inst; glyph: "⬇"; text: "Install"; primary: true; enabled: !Portage.jobRunning
                                  onClicked: Portage.run(["install", Portage.info.atom], "Install") }
                            Btn { visible: det.inst; glyph: "↻"; text: "Rebuild / update"; enabled: !Portage.jobRunning
                                  onClicked: Portage.run(["install", Portage.info.atom], "Update") }
                            Btn { visible: det.inst; glyph: "✕"; text: "Remove"; tint: Theme.danger; enabled: !Portage.jobRunning
                                  onClicked: Portage.run(["remove", Portage.info.atom], "Remove") }
                        }

                        Section { visible: !Distro.arch; text: "USE flags  ·  click to switch (saved in package.use/zz-coil, then rebuilt)" }
                        ListView {
                            id: flagList
                            visible: !Distro.arch
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            spacing: 4
                            model: Portage.info ? Portage.info.flags : []
                            boundsBehavior: Flickable.StopAtBounds
                            delegate: Rectangle {
                                id: fl
                                required property var modelData
                                readonly property bool mine: Portage.info && Portage.info.mine[modelData.name] !== undefined
                                width: flagList.width
                                height: Math.max(46, fdesc.implicitHeight + 28)
                                radius: 10
                                color: fma.containsMouse ? Theme.surface : "transparent"
                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10; anchors.rightMargin: 10
                                    spacing: 12
                                    // switch
                                    Rectangle {
                                        implicitWidth: 38; implicitHeight: 22; radius: 11
                                        color: fl.modelData.on ? Theme.accent : Theme.overlay
                                        Rectangle {
                                            width: 16; height: 16; radius: 8; y: 3
                                            x: fl.modelData.on ? parent.width - width - 3 : 3
                                            color: fl.modelData.on ? Theme.base : Theme.subtext
                                        }
                                    }
                                    Column {
                                        Layout.fillWidth: true
                                        Row {
                                            spacing: 8
                                            Txt { text: fl.modelData.name; font.bold: true; font.pixelSize: 13 }
                                            Txt { visible: fl.mine; text: "set by you"; color: Theme.accent2; font.pixelSize: 10 }
                                        }
                                        Txt { id: fdesc; text: fl.modelData.desc; color: Theme.subtext; font.pixelSize: 11
                                              width: parent.width; wrapMode: Text.WordWrap; elide: Text.ElideNone; visible: text !== "" }
                                    }
                                    Chip { visible: fl.mine; label: "reset"; tint: Theme.subtext
                                           onClicked: Portage.run(["use", Portage.info.atom, fl.modelData.name, "default"], "USE " + fl.modelData.name) }
                                }
                                MouseArea {
                                    id: fma
                                    anchors.fill: parent
                                    anchors.rightMargin: fl.mine ? 70 : 0
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    enabled: !Portage.jobRunning
                                    onClicked: Portage.run(["use", Portage.info.atom, fl.modelData.name, fl.modelData.on ? "off" : "on"],
                                                           "USE " + fl.modelData.name)
                                }
                            }
                            Txt { anchors.centerIn: parent; visible: Portage.info && !Portage.info.flags.length; text: "this package has no USE flags"; color: Theme.muted }
                        }
                    }
                }
            }

            // ── Config files ──────────────────────────────
            ColumnLayout {
                id: cfgPage
                spacing: 12
                property var sel: null
                readonly property var list: Portage.overview.cfg || []
                onListChanged: if (!sel || !list.some(c => c.path === sel.path)) sel = list.length ? list[0] : null
                onSelChanged: { diffProc.running = false; diffText = ""; if (sel) { diffProc.command = ["diff", "-u", sel.target, sel.path]; diffProc.running = true; } }
                property string diffText: ""
                // files where a blind "use new" can lock you out or break the boot
                readonly property var risky: ["display-manager", "fstab", "make.conf", "sudoers", "passwd", "shadow", "group",
                                              "hostname", "net", "locale.gen", "grub", "pam.d", "ssh", "hosts", "dracut"]
                function isRisky(p) { return risky.some(r => p.indexOf(r) >= 0); }

                Process {
                    id: diffProc
                    stdout: StdioCollector { onStreamFinished: cfgPage.diffText = text }
                }

                Heading { title: "Config files"; sub: "Updates brought new versions of these files. Your own version stays in use until you choose." }

                Txt {
                    visible: !cfgPage.list.length
                    text: "✓ Nothing to review — all config files are up to date."
                    color: Theme.ok
                    Layout.topMargin: 20
                }

                RowLayout {
                    visible: cfgPage.list.length > 0
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 14

                    ListView {
                        id: cfgList
                        Layout.preferredWidth: 280
                        Layout.fillHeight: true
                        clip: true
                        spacing: 4
                        model: cfgPage.list
                        delegate: Rectangle {
                            id: ci
                            required property var modelData
                            width: cfgList.width
                            height: 48
                            radius: 10
                            color: cfgPage.sel && cfgPage.sel.path === modelData.path ? Qt.alpha(Theme.accent, 0.16) : cma.containsMouse ? Theme.surface : "transparent"
                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: parent.left; anchors.leftMargin: 10
                                width: parent.width - 20
                                Txt { text: (cfgPage.isRisky(ci.modelData.target) ? "⚠ " : "") + ci.modelData.target.split("/").pop()
                                      font.bold: true; color: cfgPage.isRisky(ci.modelData.target) ? Theme.warn : Theme.text }
                                Txt { text: ci.modelData.target; color: Theme.muted; font.pixelSize: 10; width: parent.width }
                            }
                            MouseArea { id: cma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: cfgPage.sel = ci.modelData }
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 10
                        Rectangle {
                            Layout.fillWidth: true
                            visible: cfgPage.sel && cfgPage.isRisky(cfgPage.sel.target)
                            implicitHeight: warnTxt.implicitHeight + 20
                            radius: 10
                            color: Qt.alpha(Theme.warn, 0.12)
                            border.color: Qt.alpha(Theme.warn, 0.5)
                            Txt {
                                id: warnTxt
                                anchors.fill: parent; anchors.margins: 10
                                wrapMode: Text.WordWrap; elide: Text.ElideNone
                                font.pixelSize: 12; color: Theme.warn
                                text: "Careful: this file decides how your system boots or logs in. Read the red (−) lines: they are your settings that “Use new” would remove. When unsure, keep yours."
                            }
                        }
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 10
                            color: Theme.mantle
                            border.color: Theme.border
                            clip: true
                            ListView {
                                id: diffList
                                anchors.fill: parent; anchors.margins: 10
                                model: cfgPage.diffText.split("\n")
                                boundsBehavior: Flickable.StopAtBounds
                                delegate: Txt {
                                    required property string modelData
                                    width: diffList.width
                                    text: modelData || " "
                                    font.pixelSize: 12
                                    elide: Text.ElideNone
                                    wrapMode: Text.WrapAnywhere
                                    color: modelData.startsWith("+++") || modelData.startsWith("---") ? Theme.muted
                                         : modelData.startsWith("+") ? Theme.ok
                                         : modelData.startsWith("-") ? Theme.danger
                                         : modelData.startsWith("@@") ? Theme.info : Theme.subtext
                                }
                            }
                        }
                        RowLayout {
                            spacing: 8
                            Txt { text: "− yours   + new"; color: Theme.muted; font.pixelSize: 11; Layout.fillWidth: true }
                            Btn { glyph: "✓"; text: "Keep mine"; primary: true; enabled: !!cfgPage.sel && !Portage.jobRunning
                                  onClicked: Portage.run(["cfg-keep", cfgPage.sel.path], "Keep mine") }
                            Btn { glyph: "⇄"; text: "Use new"; tint: Theme.warn; enabled: !!cfgPage.sel && !Portage.jobRunning
                                  onClicked: Portage.run(["cfg-new", cfgPage.sel.path], "Use new") }
                        }
                    }
                }
                Item { Layout.fillHeight: true; visible: !cfgPage.list.length }
            }

            // ── News ──────────────────────────────────────
            ColumnLayout {
                id: newsPage
                spacing: 12
                property var sel: null
                onSelChanged: newsFile.path = sel ? sel.path : ""
                readonly property string body: {
                    const t = newsFile.ready ? newsFile.text() : "";
                    const i = t.indexOf("\n\n");
                    return i >= 0 ? t.slice(i + 2) : t;
                }
                FileView { id: newsFile; property bool ready: false; onLoaded: ready = true; onPathChanged: ready = false }

                RowLayout {
                    Layout.fillWidth: true
                    Heading { title: "News"; sub: Distro.arch ? "Arch Linux news: changes that may need you to do something when you update." : "Messages from the Gentoo developers about changes that can affect you."; Layout.fillWidth: true }
                    Btn { glyph: "✓"; text: "Mark all read"; visible: Portage.newsUnread > 0; enabled: !Portage.jobRunning
                          onClicked: Portage.run(["news-read"], "Mark news read") }
                }
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 14
                    ListView {
                        id: newsList
                        Layout.preferredWidth: 320
                        Layout.fillHeight: true
                        clip: true
                        spacing: 2
                        model: Portage.news
                        boundsBehavior: Flickable.StopAtBounds
                        delegate: Rectangle {
                            id: ni
                            required property var modelData
                            width: newsList.width
                            height: 50
                            radius: 10
                            color: newsPage.sel && newsPage.sel.name === modelData.name ? Qt.alpha(Theme.accent, 0.16) : nima.containsMouse ? Theme.surface : "transparent"
                            Row {
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: parent.left; anchors.leftMargin: 10
                                spacing: 8
                                Rectangle { width: 7; height: 7; radius: 4; anchors.verticalCenter: parent.verticalCenter
                                            color: ni.modelData.unread ? Theme.info : "transparent" }
                                Column {
                                    width: newsList.width - 40
                                    Txt { text: ni.modelData.title; width: parent.width; font.pixelSize: 12; font.bold: ni.modelData.unread }
                                    Txt { text: ni.modelData.date; color: Theme.muted; font.pixelSize: 10 }
                                }
                            }
                            MouseArea { id: nima; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: newsPage.sel = ni.modelData }
                        }
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 10
                        color: Theme.mantle
                        border.color: Theme.border
                        clip: true
                        Txt { anchors.centerIn: parent; visible: !newsPage.sel; text: "pick a news item"; color: Theme.muted }
                        Flickable {
                            anchors.fill: parent; anchors.margins: 16
                            visible: !!newsPage.sel
                            contentHeight: newsCol.implicitHeight
                            boundsBehavior: Flickable.StopAtBounds
                            Column {
                                id: newsCol
                                width: parent.width
                                spacing: 10
                                Txt { text: newsPage.sel ? newsPage.sel.title : ""; font.pixelSize: 17; font.bold: true; width: parent.width; wrapMode: Text.WordWrap; elide: Text.ElideNone }
                                Txt { text: newsPage.sel ? newsPage.sel.date : ""; color: Theme.muted; font.pixelSize: 11 }
                                TextEdit {
                                    width: parent.width
                                    text: newsPage.body
                                    readOnly: true
                                    selectByMouse: true
                                    wrapMode: Text.WordWrap
                                    color: Theme.text
                                    selectionColor: Qt.alpha(Theme.accent, 0.4)
                                    font.family: Theme.font
                                    font.pixelSize: 13
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    function kindColor(k) {
        return k === "upgrade" ? Theme.accent : k === "new" ? Theme.ok : k === "downgrade" ? Theme.danger : Theme.subtext;
    }
}
