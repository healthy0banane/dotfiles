import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.components

// Full-screen manga reader. Modes: right-to-left (manga), left-to-right,
// scroll (webtoon); optional two-page spreads; fit height or width.
// Keys: ←/→ turn pages (direction-aware), Space/↓ next, ↑ back, Home/End,
// N/P or ]/[ chapter, M mode, D spread, F fit, H help, Esc/Q back to library.
PanelWindow {
    id: root

    property var scr: null
    screen: scr
    visible: Manga.readerOpen
    color: "#0c0b0d"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "coil-manga-reader"
    WlrLayershell.keyboardFocus: Manga.readerOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    readonly property bool paged: Manga.mode !== "scroll"
    readonly property bool rtl: Manga.mode === "rtl"
    readonly property int step: Manga.spread && paged ? 2 : 1
    property bool fitWidth: false
    property bool hud: true
    property bool help: false

    Connections {
        target: Manga
        function onReaderOpenChanged() {
            if (Manga.readerOpen) { root.scr = Hypr.focusedScreen; root.poke(); keys.forceActiveFocus(); }
        }
        function onKeyRequest(name) {
            const map = { next: Qt.Key_Space, back: Qt.Key_Backspace, left: Qt.Key_Left, right: Qt.Key_Right,
                          mode: Qt.Key_M, spread: Qt.Key_D, fit: Qt.Key_F, help: Qt.Key_H, nextch: Qt.Key_N,
                          prevch: Qt.Key_P, end: Qt.Key_End, home: Qt.Key_Home, close: Qt.Key_Escape };
            if (map[name] !== undefined) root.press(map[name]);
        }
        function onPageChanged() { pv.contentY = 0; if (!root.paged) root.syncScroll(); }
        function onPagesChanged() { if (!root.paged) Qt.callLater(() => list.positionViewAtIndex(Manga.page, ListView.Beginning)); }
    }
    onPagedChanged: if (!paged) Qt.callLater(() => list.positionViewAtIndex(Manga.page, ListView.Beginning))

    function poke() { hud = true; hideHud.restart(); }
    Timer { id: hideHud; interval: 2600; onTriggered: if (!root.help) root.hud = false }

    function forward()  { Manga.next(step); }
    function backward() { Manga.prev(step); }
    function cycleMode() { Manga.mode = Manga.mode === "rtl" ? "ltr" : Manga.mode === "ltr" ? "scroll" : "rtl"; poke(); }

    // scroll mode: keep Manga.page in step with what's on screen (without
    // jumping the view back while you scroll)
    property bool scrolling: false
    function syncScroll() {
        if (scrolling) return;
        list.positionViewAtIndex(Manga.page, ListView.Beginning);
    }
    function scrollBy(dy) {
        const max = Math.max(0, list.contentHeight - list.height);
        scrollAnim.to = Math.max(0, Math.min(max, list.contentY + dy));
        scrollAnim.restart();
    }

    // ── paged view ───────────────────────────────────────
    component PageImg: Image {
        property int idx: -1
        property int count: 1
        source: idx >= 0 && idx < Manga.pages.length ? Manga.fileUrl(Manga.pages[idx]) : ""
        visible: source != ""
        fillMode: Image.PreserveAspectFit
        asynchronous: true
        smooth: true
        mipmap: true
        cache: true
        readonly property real ratio: implicitHeight > 0 ? implicitWidth / implicitHeight : 0.7
        width: root.fitWidth ? pv.width / count : Math.min(pv.width / count, pv.height * ratio)
        height: width / ratio
    }

    Flickable {
        id: pv
        anchors.fill: parent
        visible: root.paged && Manga.pages.length > 0
        contentWidth: width
        contentHeight: Math.max(height, spreadRow.height)
        boundsBehavior: Flickable.StopAtBounds
        interactive: root.fitWidth
        Row {
            id: spreadRow
            x: (pv.width - width) / 2
            y: Math.max(0, (pv.height - height) / 2)
            layoutDirection: root.rtl ? Qt.RightToLeft : Qt.LeftToRight
            PageImg { idx: Manga.page; count: root.step }
            PageImg { idx: root.step === 2 ? Manga.page + 1 : -1; count: 2 }
        }
    }
    // preload the next pages
    Repeater {
        model: 4
        Image {
            required property int index
            visible: false
            asynchronous: true
            cache: true
            readonly property int idx: Manga.page + root.step + index
            source: root.paged && idx < Manga.pages.length ? Manga.fileUrl(Manga.pages[idx]) : ""
        }
    }

    // ── scroll (webtoon) view ────────────────────────────
    ListView {
        id: list
        anchors.fill: parent
        visible: !root.paged && Manga.pages.length > 0
        model: root.paged ? 0 : Manga.pages.length
        cacheBuffer: 6000
        boundsBehavior: Flickable.StopAtBounds
        readonly property real colWidth: root.fitWidth ? width : Math.min(width, 980)
        delegate: Item {
            required property int index
            width: list.width
            height: img.height
            Image {
                id: img
                anchors.horizontalCenter: parent.horizontalCenter
                width: list.colWidth
                height: implicitHeight > 0 ? width * implicitHeight / implicitWidth : width * 1.45
                source: Manga.fileUrl(Manga.pages[parent.index])
                fillMode: Image.PreserveAspectFit
                asynchronous: true
                smooth: true
                cache: true
            }
        }
        onContentYChanged: {
            if (!visible) return;
            const i = indexAt(width / 2, contentY + height * 0.4);
            if (i >= 0 && i !== Manga.page) {
                root.scrolling = true;
                Manga.setPage(i);
                root.scrolling = false;
            }
            // reached the very end → offer the next chapter
            root.atEnd = contentY + height >= contentHeight - 4;
        }
        NumberAnimation on contentY { id: scrollAnim; duration: 180; easing.type: Easing.OutCubic; running: false }
    }
    property bool atEnd: false

    // ── mouse: click left / right side to turn, middle for the controls ──
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        propagateComposedEvents: true
        onPositionChanged: root.poke()
        onClicked: (e) => {
            keys.forceActiveFocus();
            if (!root.paged) { root.hud ? (root.hud = false) : root.poke(); return; }
            const third = width / 3;
            if (e.x < third) root.rtl ? root.forward() : root.backward();
            else if (e.x > width - third) root.rtl ? root.backward() : root.forward();
            else root.hud ? (root.hud = false) : root.poke();
        }
        onWheel: (w) => {
            if (!root.paged) { list.flick(0, w.angleDelta.y * 12); return; }
            if (root.fitWidth) {
                const max = pv.contentHeight - pv.height;
                if ((w.angleDelta.y < 0 && pv.contentY < max - 1) || (w.angleDelta.y > 0 && pv.contentY > 1)) {
                    pv.contentY = Math.max(0, Math.min(max, pv.contentY - w.angleDelta.y * 1.5));
                    return;
                }
            }
            w.angleDelta.y < 0 ? root.forward() : root.backward();
        }
    }

    // ── keys ─────────────────────────────────────────────
    Item {
        id: keys
        focus: true
        Keys.onPressed: (e) => { if (root.press(e.key)) e.accepted = true; }
    }
    function press(k) {
        {
            root.poke();
            if (k === Qt.Key_Escape || k === Qt.Key_Q) { if (root.help) root.help = false; else Manga.closeReader(); }
            else if (k === Qt.Key_H || k === Qt.Key_Question) root.help = !root.help;
            else if (k === Qt.Key_M) root.cycleMode();
            else if (k === Qt.Key_D) Manga.spread = !Manga.spread;
            else if (k === Qt.Key_F) root.fitWidth = !root.fitWidth;
            else if (k === Qt.Key_N || k === Qt.Key_BracketRight) Manga.nextChapter();
            else if (k === Qt.Key_P || k === Qt.Key_BracketLeft) Manga.prevChapter();
            else if (k === Qt.Key_Home) root.paged ? Manga.setPage(0) : list.positionViewAtBeginning();
            else if (k === Qt.Key_End) root.paged ? Manga.setPage(Manga.pages.length - 1) : list.positionViewAtEnd();
            else if (!root.paged) {
                if (k === Qt.Key_Down || k === Qt.Key_J || k === Qt.Key_Space || k === Qt.Key_PageDown) {
                    if (root.atEnd && Manga.hasNext) Manga.nextChapter(); else root.scrollBy(list.height * (k === Qt.Key_Down || k === Qt.Key_J ? 0.25 : 0.85));
                }
                else if (k === Qt.Key_Up || k === Qt.Key_K || k === Qt.Key_PageUp || k === Qt.Key_Backspace) root.scrollBy(-list.height * (k === Qt.Key_Up || k === Qt.Key_K ? 0.25 : 0.85));
                else if (k === Qt.Key_Right) list.positionViewAtIndex(Math.min(Manga.page + 1, Manga.pages.length - 1), ListView.Beginning);
                else if (k === Qt.Key_Left) list.positionViewAtIndex(Math.max(Manga.page - 1, 0), ListView.Beginning);
                else return false;
            }
            else if (k === Qt.Key_Right) root.rtl ? root.backward() : root.forward();
            else if (k === Qt.Key_Left) root.rtl ? root.forward() : root.backward();
            else if (k === Qt.Key_Space || k === Qt.Key_PageDown || k === Qt.Key_Down || k === Qt.Key_J) {
                const max = pv.contentHeight - pv.height;
                if (root.fitWidth && pv.contentY < max - 1) pv.contentY = Math.min(max, pv.contentY + pv.height * 0.85);
                else root.forward();
            }
            else if (k === Qt.Key_PageUp || k === Qt.Key_Up || k === Qt.Key_K || k === Qt.Key_Backspace) {
                if (root.fitWidth && pv.contentY > 1) pv.contentY = Math.max(0, pv.contentY - pv.height * 0.85);
                else root.backward();
            }
            else return false;
            return true;
        }
    }

    // ── loading / errors ─────────────────────────────────
    Column {
        anchors.centerIn: parent
        spacing: 14
        visible: Manga.pagesLoading || Manga.readerError !== ""
        Txt {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Manga.readerError ? "⚠" : "📖"
            font.pixelSize: 40
            color: Manga.readerError ? Theme.danger : Theme.accent
            SequentialAnimation on opacity {
                running: Manga.pagesLoading; loops: Animation.Infinite
                NumberAnimation { to: 0.35; duration: 600 } NumberAnimation { to: 1; duration: 600 }
            }
        }
        Txt {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Manga.readerError ? Manga.readerError : "loading " + Manga.chapterLabel(Manga.chapter) + "…"
            color: Manga.readerError ? Theme.danger : Theme.subtext
            font.pixelSize: 14
        }
    }

    // ── controls (fade out while reading) ────────────────
    Rectangle {
        id: topBar
        anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
        height: 64
        opacity: root.hud ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: Theme.anim } }
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.alpha("#000000", 0.85) }
            GradientStop { position: 1; color: "transparent" }
        }
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 22; anchors.rightMargin: 18
            spacing: 10
            Chip { glyph: "←"; label: "library"; tint: Theme.subtext; onClicked: Manga.closeReader() }
            Txt { text: Manga.series ? Manga.series.title : ""; font.bold: true; font.pixelSize: 15; Layout.maximumWidth: 520 }
            Txt { text: Manga.chapterLabel(Manga.chapter); color: Theme.subtext; font.pixelSize: 13; Layout.fillWidth: true }
            Repeater {
                model: [["rtl", "← manga"], ["ltr", "→ comic"], ["scroll", "↓ scroll"]]
                Chip {
                    required property var modelData
                    label: modelData[1]
                    active: Manga.mode === modelData[0]
                    tint: active ? Theme.accent : Theme.subtext
                    onClicked: Manga.mode = modelData[0]
                }
            }
            Chip { label: "2 pages"; visible: root.paged; active: Manga.spread; tint: active ? Theme.accent : Theme.subtext; onClicked: Manga.spread = !Manga.spread }
            Chip { label: "fit width"; active: root.fitWidth; tint: active ? Theme.accent : Theme.subtext; onClicked: root.fitWidth = !root.fitWidth }
            Chip { label: "?"; tint: Theme.subtext; onClicked: root.help = !root.help }
        }
    }

    Rectangle {
        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
        height: 70
        opacity: root.hud || (root.paged && Manga.page >= Manga.pages.length - root.step) || (!root.paged && root.atEnd) ? 1 : 0
        visible: opacity > 0 && Manga.pages.length > 0
        Behavior on opacity { NumberAnimation { duration: Theme.anim } }
        gradient: Gradient {
            GradientStop { position: 0; color: "transparent" }
            GradientStop { position: 1; color: Qt.alpha("#000000", 0.85) }
        }
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 22; anchors.rightMargin: 22; anchors.topMargin: 22
            spacing: 14
            Chip { glyph: "«"; label: "prev ch."; tint: Theme.subtext; visible: Manga.hasPrev; onClicked: Manga.prevChapter() }
            // page bar: click to jump (mirrored for right-to-left)
            Item {
                Layout.fillWidth: true
                height: 18
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width; height: 4; radius: 2
                    color: Qt.alpha(Theme.text, 0.18)
                    Rectangle {
                        readonly property real f: Manga.pages.length > 1 ? Manga.page / (Manga.pages.length - 1) : 1
                        height: parent.height; radius: 2
                        width: parent.width * f
                        x: root.rtl ? parent.width - width : 0
                        color: Theme.accent
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: (e) => {
                        let f = e.x / width;
                        if (root.rtl) f = 1 - f;
                        const i = Math.round(f * (Manga.pages.length - 1));
                        root.paged ? Manga.setPage(i) : list.positionViewAtIndex(i, ListView.Beginning);
                    }
                }
            }
            Txt { text: (Manga.page + 1) + (root.step === 2 && Manga.page + 1 < Manga.pages.length ? "–" + (Manga.page + 2) : "") + " / " + Manga.pages.length
                  font.pixelSize: 13; color: Theme.subtext }
            Chip {
                visible: Manga.hasNext
                label: "next: " + (Manga.hasNext ? Manga.chapterLabel(Manga.series.chapters[Manga.chapterIndex + 1]) : "") + " »"
                tint: (root.paged && Manga.page >= Manga.pages.length - root.step) || (!root.paged && root.atEnd) ? Theme.accent : Theme.subtext
                onClicked: Manga.nextChapter()
            }
            Txt { visible: !Manga.hasNext && Manga.page >= Manga.pages.length - root.step; text: "— the end (for now) —"; color: Theme.muted; font.pixelSize: 12 }
        }
    }

    // ── help ─────────────────────────────────────────────
    Rectangle {
        anchors.centerIn: parent
        visible: root.help
        width: helpCol.implicitWidth + 48
        height: helpCol.implicitHeight + 40
        radius: Theme.radius + 6
        color: Qt.alpha(Theme.base, 0.95)
        border.color: Theme.border
        Column {
            id: helpCol
            anchors.centerIn: parent
            spacing: 6
            Txt { text: "reader keys"; font.bold: true; font.pixelSize: 15; bottomPadding: 6 }
            Repeater {
                model: [
                    ["← →", "turn the page (← is forward in manga mode)"],
                    ["Space ↓ / ↑", "next / back (scrolls first in fit-width)"],
                    ["click left / right", "turn the page · middle: controls"],
                    ["N  P  or  ]  [", "next / previous chapter"],
                    ["Home End", "first / last page"],
                    ["M", "mode: manga → comic → scroll"],
                    ["D", "two pages side by side"],
                    ["F", "fit width / fit height"],
                    ["Esc  Q", "back to the library (progress is saved)"],
                ]
                Row {
                    required property var modelData
                    spacing: 16
                    Txt { text: modelData[0]; width: 150; color: Theme.accent; font.pixelSize: 12 }
                    Txt { text: modelData[1]; color: Theme.subtext; font.pixelSize: 12 }
                }
            }
        }
    }
}
