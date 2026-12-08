import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.components

// Manga library (SUPER+B): continue reading, followed MangaDex series, your own
// files in ~/Manga, MangaDex search, and a series page with chapters.
// Reading happens in MangaReader.qml.
Overlay {
    id: root
    panel: "manga"
    cardWidth: Math.min(1320, (screen ? screen.width : 1600) * 0.78)
    cardHeight: Math.min(860, (screen ? screen.height : 1000) * 0.85)
    dim: 0.55

    property string tab: "library"      // "library" | "discover"

    onShownChanged: if (shown) {
        Manga.refreshLocal();
        if (!Manga.results.length) Manga.search("");
        if (!Manga.detail) field.forceActiveFocus();
    }

    component Btn: Rectangle {
        id: b
        property string text: ""
        property color tint: Theme.text
        property bool primary: false
        signal clicked()
        implicitWidth: bt.implicitWidth + 28
        implicitHeight: 34
        radius: 17
        opacity: enabled ? 1 : 0.4
        color: primary ? (bma.containsMouse ? Qt.lighter(Theme.accent, 1.1) : Theme.accent) : (bma.containsMouse ? Theme.overlay : Theme.surface)
        border.color: primary ? "transparent" : Theme.border
        Txt { id: bt; anchors.centerIn: parent; text: b.text; font.pixelSize: 13; font.bold: b.primary; color: b.primary ? Theme.base : b.tint }
        MouseArea { id: bma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: b.clicked() }
    }

    // a cover card: cover image, title, a line under it, optional progress / badge
    component Cover: Item {
        id: cv
        property string cover: ""
        property string title: ""
        property string sub: ""
        property real progress: -1
        property string badge: ""
        signal clicked()
        signal rightClicked()
        width: 150
        height: 262
        Rectangle {
            id: art
            width: parent.width
            height: 214
            radius: 10
            color: Theme.surface
            border.color: cma.containsMouse ? Theme.accent : Theme.border
            border.width: cma.containsMouse ? 2 : 1
            clip: true
            scale: cma.containsMouse ? 1.03 : 1
            Behavior on scale { NumberAnimation { duration: Theme.animFast } }
            Image {
                anchors.fill: parent
                anchors.margins: 1
                source: Manga.fileUrl(cv.cover)
                sourceSize.width: 300
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: true
            }
            Txt { anchors.centerIn: parent; visible: !cv.cover; text: "📖"; font.pixelSize: 36 }
            Rectangle {
                visible: cv.progress >= 0
                anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right
                height: 5
                color: Qt.alpha(Theme.base, 0.8)
                Rectangle { height: parent.height; width: parent.width * Math.max(0, Math.min(1, cv.progress)); color: Theme.accent }
            }
            Rectangle {
                visible: cv.badge !== ""
                anchors.top: parent.top; anchors.right: parent.right; anchors.margins: 6
                width: bdg.implicitWidth + 12; height: 20; radius: 10
                color: Theme.accent
                Txt { id: bdg; anchors.centerIn: parent; text: cv.badge; color: Theme.base; font.pixelSize: 10; font.bold: true }
            }
        }
        Txt {
            anchors.top: art.bottom; anchors.topMargin: 6
            width: parent.width
            text: cv.title
            font.pixelSize: 12
            font.bold: true
            maximumLineCount: 1
        }
        Txt {
            anchors.top: art.bottom; anchors.topMargin: 24
            width: parent.width
            text: cv.sub
            color: Theme.subtext
            font.pixelSize: 11
        }
        MouseArea {
            id: cma
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: (e) => e.button === Qt.RightButton ? cv.rightClicked() : cv.clicked()
        }
    }

    component Heading: Txt { font.bold: true; font.pixelSize: 14; color: Theme.subtext; topPadding: 6 }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 20
        spacing: 14

        // ── header ────────────────────────────────────────
        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Txt { text: "📖"; font.pixelSize: 24 }
            Txt { text: "manga"; font.pixelSize: 20; font.bold: true }
            Item { width: 12 }
            Repeater {
                model: [["library", "Library"], ["discover", "Discover"]]
                Chip {
                    required property var modelData
                    label: modelData[1]
                    active: root.tab === modelData[0] && !Manga.detail
                    tint: active ? Theme.accent : Theme.subtext
                    onClicked: { Manga.closeSeries(); root.tab = modelData[0]; }
                }
            }
            Item { Layout.fillWidth: true }
            // search MangaDex
            Rectangle {
                Layout.preferredWidth: 340
                height: 36
                radius: 18
                color: Theme.surface
                border.color: field.activeFocus ? Theme.accent : Theme.border
                Txt { anchors.left: parent.left; anchors.leftMargin: 14; anchors.verticalCenter: parent.verticalCenter
                      text: "⌕"; color: Theme.muted; font.pixelSize: 16 }
                TextInput {
                    id: field
                    anchors.fill: parent
                    anchors.leftMargin: 36
                    anchors.rightMargin: 14
                    verticalAlignment: TextInput.AlignVCenter
                    color: Theme.text
                    font.family: Theme.font
                    font.pixelSize: 13
                    clip: true
                    selectByMouse: true
                    onAccepted: { Manga.closeSeries(); root.tab = "discover"; Manga.search(text); }
                    Txt { anchors.fill: parent; visible: !parent.text; text: "search MangaDex…"; color: Theme.muted; font.pixelSize: 13 }
                }
            }
            // translation language
            Repeater {
                model: ["en", "de"]
                Chip {
                    required property string modelData
                    label: modelData.toUpperCase()
                    active: Manga.lang === modelData
                    tint: active ? Theme.accent : Theme.subtext
                    onClicked: { Manga.lang = modelData; Manga.search(Manga.query); if (Manga.detail) Manga.openSeries(Manga.detail.id); }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            visible: Manga.error !== ""
            implicitHeight: 36
            radius: 10
            color: Qt.alpha(Theme.danger, 0.12)
            border.color: Qt.alpha(Theme.danger, 0.5)
            Txt { anchors.fill: parent; anchors.leftMargin: 12; text: "⚠ " + Manga.error; color: Theme.danger; font.pixelSize: 12 }
        }

        // ── library ───────────────────────────────────────
        Flickable {
            id: libView
            visible: root.tab === "library" && !Manga.detail && !Manga.detailLoading
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            contentHeight: lib.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            Column {
                id: lib
                width: libView.width
                spacing: 12

                Heading { text: "continue reading"; visible: Manga.continueList.length > 0 }
                Flickable {
                    width: parent.width
                    height: 262
                    visible: Manga.continueList.length > 0
                    contentWidth: contRow.implicitWidth
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    Row {
                        id: contRow
                        spacing: 16
                        Repeater {
                            model: Manga.continueList.slice(0, 12)
                            Cover {
                                required property var modelData
                                cover: modelData.cover
                                title: modelData.title
                                sub: (modelData.num !== "" ? "Ch. " + modelData.num : modelData.chapterTitle) + " · p. " + (modelData.page + 1) + "/" + modelData.pages
                                progress: modelData.chapters > 0 ? ((modelData.chapterIndex || 0) + (modelData.page + 1) / Math.max(1, modelData.pages)) / modelData.chapters : -1
                                onClicked: Manga.resumeId(modelData.id)
                                onRightClicked: Manga.forget(modelData.id)
                            }
                        }
                    }
                }

                Heading { text: "following" + (Manga.newCount ? "  ·  " + Manga.newCount + " new" : ""); visible: Manga.follows.length > 0 }
                Flow {
                    width: parent.width
                    spacing: 16
                    visible: Manga.follows.length > 0
                    Repeater {
                        model: Manga.follows
                        Cover {
                            required property var modelData
                            cover: modelData.cover
                            title: modelData.title
                            sub: modelData.latestNum ? "latest Ch. " + modelData.latestNum : "MangaDex"
                            badge: modelData.latest && modelData.latest !== modelData.seenLatest ? "NEW" : ""
                            onClicked: Manga.openSeries(modelData.id)
                        }
                    }
                }

                Heading { text: "on this PC  ·  ~/Manga" }
                Flow {
                    width: parent.width
                    spacing: 16
                    Repeater {
                        model: Manga.local
                        Cover {
                            required property var modelData
                            cover: modelData.cover
                            title: modelData.title
                            sub: modelData.chapterCount + (modelData.chapterCount === 1 ? " chapter" : " chapters")
                            progress: Manga.progress[modelData.id] ? ((Manga.progress[modelData.id].chapterIndex || 0) + 1) / modelData.chapterCount : -1
                            onClicked: Manga.openSeries(modelData.id)
                        }
                    }
                }
                Rectangle {
                    visible: !Manga.local.length
                    width: parent.width
                    height: 90
                    radius: 12
                    color: Theme.mantle
                    border.color: Theme.border
                    Column {
                        anchors.centerIn: parent
                        spacing: 6
                        Txt { anchors.horizontalCenter: parent.horizontalCenter; text: "No manga on this PC yet"; color: Theme.subtext }
                        Txt { anchors.horizontalCenter: parent.horizontalCenter; font.pixelSize: 11; color: Theme.muted
                              text: "Put a folder per series in ~/Manga, with chapters as .cbz / .cbr / .pdf or image folders" }
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: { Panels.close(); Quickshell.execDetached(["xdg-open", Quickshell.env("HOME") + "/Manga"]); } }
                }
            }
        }

        // ── discover ──────────────────────────────────────
        ColumnLayout {
            visible: root.tab === "discover" && !Manga.detail && !Manga.detailLoading
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 10
            Heading {
                text: Manga.searching ? "searching…"
                    : Manga.query ? Manga.results.length + " results for “" + Manga.query + "”"
                    : "most followed on MangaDex · " + Manga.lang.toUpperCase()
            }
            GridView {
                id: grid
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                cellWidth: 166
                cellHeight: 280
                boundsBehavior: Flickable.StopAtBounds
                model: Manga.results
                delegate: Cover {
                    required property var modelData
                    cover: modelData.cover
                    title: modelData.title
                    sub: (modelData.langs.indexOf(Manga.lang) >= 0 ? "" : "no " + Manga.lang.toUpperCase() + " · ")
                         + (modelData.status || "") + (modelData.year ? " · " + modelData.year : "")
                    onClicked: Manga.openSeries(modelData.id)
                }
            }
        }

        // ── series page ───────────────────────────────────
        Item {
            visible: Manga.detailLoading && !Manga.detail
            Layout.fillWidth: true
            Layout.fillHeight: true
            Txt { anchors.centerIn: parent; text: "loading…"; color: Theme.subtext }
        }
        RowLayout {
            id: page
            visible: !!Manga.detail
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 22
            readonly property var s: Manga.detail || ({ chapters: [], tags: [], authors: [] })
            readonly property var prog: Manga.progress[s.id]
            readonly property int readable: s.chapters.filter(c => !c.external).length

            ColumnLayout {
                Layout.preferredWidth: 300
                Layout.maximumWidth: 300
                Layout.fillHeight: true
                spacing: 10
                Btn { text: "← back"; onClicked: Manga.closeSeries() }
                Rectangle {
                    Layout.preferredWidth: 300
                    Layout.preferredHeight: 428
                    radius: 12
                    color: Theme.surface
                    clip: true
                    Image { anchors.fill: parent; source: Manga.fileUrl(page.s.cover); fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize.width: 600 }
                }
                Btn {
                    Layout.fillWidth: true
                    primary: true
                    enabled: page.readable > 0
                    text: page.readable === 0 ? "no chapters to read here"
                        : page.prog ? "Continue · " + (page.prog.num !== "" ? "Ch. " + page.prog.num : page.prog.chapterTitle) + ", p. " + (page.prog.page + 1)
                        : "Start reading"
                    onClicked: { Panels.close(); Manga.resume(page.s); }
                }
                Btn {
                    Layout.fillWidth: true
                    visible: page.s.source === "mangadex"
                    text: Manga.isFollowed(page.s.id) ? "✓ Following" : "+ Follow (new-chapter alerts)"
                    tint: Manga.isFollowed(page.s.id) ? Theme.accent : Theme.text
                    onClicked: Manga.follow(page.s)
                }
                Item { Layout.fillHeight: true }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 8
                Txt { Layout.fillWidth: true; text: page.s.title || ""; font.pixelSize: 22; font.bold: true; wrapMode: Text.WordWrap; elide: Text.ElideNone; maximumLineCount: 2 }
                Txt {
                    Layout.fillWidth: true
                    text: [page.s.authors.join(", "), page.s.status, page.s.year].filter(x => x).join("  ·  ")
                    color: Theme.subtext; font.pixelSize: 12
                }
                Flow {
                    Layout.fillWidth: true
                    spacing: 6
                    Repeater {
                        model: page.s.tags
                        Rectangle {
                            required property string modelData
                            width: tg.implicitWidth + 16; height: 22; radius: 11
                            color: Qt.alpha(Theme.accent, 0.14)
                            Txt { id: tg; anchors.centerIn: parent; text: parent.modelData; color: Theme.accent; font.pixelSize: 10 }
                        }
                    }
                }
                Txt {
                    Layout.fillWidth: true
                    visible: !!page.s.description
                    text: (page.s.description || "").replace(/\[([^\]]+)\]\([^)]+\)/g, "$1").replace(/[*_#>]/g, "").split("\n---")[0]
                    color: Theme.subtext; font.pixelSize: 12
                    wrapMode: Text.WordWrap; elide: Text.ElideRight; maximumLineCount: 5
                }
                RowLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: 6
                    Heading { text: page.s.chapters.length + " chapters" + (page.s.source === "mangadex" ? " · " + Manga.lang.toUpperCase() : "")
                              + (page.readable < page.s.chapters.length ? "  ·  " + (page.s.chapters.length - page.readable) + " only on the publisher's site ↗" : "") }
                    Item { Layout.fillWidth: true }
                    Chip { id: newest; property bool on: true; label: on ? "newest first" : "oldest first"; tint: Theme.subtext; onClicked: on = !on }
                }
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 10
                    color: Theme.mantle
                    border.color: Theme.border
                    clip: true
                    ListView {
                        id: chList
                        anchors.fill: parent
                        anchors.margins: 6
                        boundsBehavior: Flickable.StopAtBounds
                        model: newest.on ? page.s.chapters.map((c, i) => i).reverse() : page.s.chapters.map((c, i) => i)
                        delegate: Rectangle {
                            id: crow
                            required property int modelData
                            readonly property var c: page.s.chapters[modelData]
                            readonly property bool done: Manga.isRead(page.s.id, c.id)
                            readonly property bool here: page.prog && page.prog.chapter === c.id
                            width: chList.width
                            height: 36
                            radius: 8
                            color: here ? Qt.alpha(Theme.accent, 0.14) : rma.containsMouse ? Theme.surface : "transparent"
                            RowLayout {
                                anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
                                spacing: 12
                                Txt { text: crow.done ? "✓" : crow.here ? "▸" : ""; color: Theme.accent; Layout.preferredWidth: 14 }
                                Txt {
                                    Layout.fillWidth: true
                                    text: page.s.source === "local" ? crow.c.title
                                        : (crow.c.volume ? "Vol. " + crow.c.volume + "  " : "") + (crow.c.num !== "" ? "Ch. " + crow.c.num : "") + (crow.c.title ? (crow.c.num !== "" ? " — " : "") + crow.c.title : "")
                                    color: crow.c.external ? Theme.muted : crow.done ? Theme.subtext : Theme.text
                                    font.pixelSize: 12
                                }
                                Txt { text: crow.c.external ? "publisher site ↗" : crow.c.group; color: Theme.muted; font.pixelSize: 11; Layout.maximumWidth: 220 }
                                Txt { text: crow.c.date; color: Theme.muted; font.pixelSize: 11; visible: text !== "" }
                            }
                            MouseArea {
                                id: rma
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (!crow.c.external) Panels.close();
                                    Manga.readAt(page.s, crow.modelData, crow.here ? page.prog.page : 0);
                                }
                            }
                        }
                        Txt { anchors.centerIn: parent; visible: !page.s.chapters.length; color: Theme.muted
                              text: page.s.source === "mangadex" ? "no " + Manga.lang.toUpperCase() + " chapters on MangaDex — try the other language" : "no chapters found" }
                    }
                }
            }
        }
    }

    // Backspace (outside the search field) goes back from a series page
    Shortcut { sequence: "Backspace"; enabled: root.shown && !!Manga.detail && !field.activeFocus; onActivated: Manga.closeSeries() }
}
