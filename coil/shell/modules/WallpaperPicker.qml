import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.components

// Wallpaper switcher: fullscreen cover-flow carousel over a blurred preview.
//   ← / →  or scroll   browse        Enter / click   apply
//   R                  random        T               cycle transition
//   N                  new ones from Wallhaven (search, click to download + apply)
//   Esc                close
Overlay {
    id: root
    panel: "walls"
    dim: 0.0
    cardWidth: screen ? screen.width : 1920
    cardHeight: screen ? screen.height : 1080
    card.radius: 0
    card.border.width: 0
    card.color: "transparent"

    readonly property string selected: Walls.files[view.currentIndex] || ""

    readonly property bool studio: Walls.studio
    trapEscape: studio
    onEscapePressed: closeStudio()
    onShownChanged: if (shown) {
        if (!Walls.studio) Walls.rescan();
        const i = Walls.files.indexOf(Walls.current);
        view.currentIndex = Math.max(0, i);
        view.forceActiveFocus();
    }

    function apply() { if (selected) Walls.set(selected); }
    function openStudio() {
        Walls.studio = true;
        Qt.callLater(() => { whInput.forceActiveFocus(); whInput.selectAll(); });
        if (!Walls.hits.length) Walls.search("*");      // start with the year's top list
    }
    function closeStudio() { Walls.studio = false; view.forceActiveFocus(); }
    onStudioChanged: if (studio && shown) openStudio()
    Connections { target: Panels; function onOpenChanged() { if (Panels.open !== "walls") Walls.studio = false; } }

    // the list re-sorts by colour as new wallpapers get analysed: stay on the same one
    property string keep: ""
    onSelectedChanged: if (selected) keep = selected
    Connections {
        target: Walls
        function onFilesChanged() {
            const i = Walls.files.indexOf(root.keep || Walls.current);
            if (i >= 0) view.currentIndex = i;
        }
    }

    // ── blurred backdrop of the selected wallpaper ─────────
    Image {
        id: backdropImg
        anchors.fill: parent
        source: root.selected ? "file://" + root.selected : ""
        sourceSize.width: 640
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        visible: false
    }
    MultiEffect {
        anchors.fill: parent
        source: backdropImg
        blurEnabled: true
        blur: 1.0
        blurMax: 64
        brightness: -0.35
        saturation: -0.2
        opacity: root.shown ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.animSlow } }
    }
    // vignette
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.65) }
            GradientStop { position: 0.35; color: Qt.rgba(0, 0, 0, 0.15) }
            GradientStop { position: 0.7; color: Qt.rgba(0, 0, 0, 0.25) }
            GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.85) }
        }
    }

    // ── header ─────────────────────────────────────────────
    ColumnLayout {
        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.topMargin: parent.height * 0.07
        spacing: 6
        opacity: root.shown ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.anim } }

        Txt {
            Layout.alignment: Qt.AlignHCenter
            text: "W A L L P A P E R S"
            font.pixelSize: 15
            font.letterSpacing: 4
            color: Theme.accent
        }
        Txt {
            Layout.alignment: Qt.AlignHCenter
            text: Walls.name(root.selected)
            font.pixelSize: 34
            font.bold: true
            color: Theme.text
        }
        Txt {
            Layout.alignment: Qt.AlignHCenter
            text: (view.currentIndex + 1) + " / " + Walls.files.length
                  + (root.selected === Walls.current ? "   ·   ● current" : "")
            color: Theme.subtext
            font.pixelSize: 13
        }
    }

    // ── cover-flow carousel ────────────────────────────────
    PathView {
        id: view
        anchors.centerIn: parent
        width: parent.width
        height: parent.height * 0.48
        model: Walls.files
        pathItemCount: Math.min(7, Math.max(1, Walls.files.length))
        preferredHighlightBegin: 0.5
        preferredHighlightEnd: 0.5
        highlightRangeMode: PathView.StrictlyEnforceRange
        highlightMoveDuration: 380
        snapMode: PathView.SnapToItem
        focus: true
        clip: false

        readonly property real itemW: height * 16 / 9 * 0.78
        readonly property real itemH: height * 0.78

        path: Path {
            startX: -view.itemW * 0.2; startY: view.height / 2
            PathAttribute { name: "itemScale"; value: 0.55 }
            PathAttribute { name: "itemAngle"; value: 52 }
            PathAttribute { name: "itemOpacity"; value: 0.0 }
            PathAttribute { name: "itemZ"; value: 0 }
            PathLine { x: view.width * 0.5; y: view.height / 2 }
            PathAttribute { name: "itemScale"; value: 1.0 }
            PathAttribute { name: "itemAngle"; value: 0 }
            PathAttribute { name: "itemOpacity"; value: 1.0 }
            PathAttribute { name: "itemZ"; value: 100 }
            PathLine { x: view.width + view.itemW * 0.2; y: view.height / 2 }
            PathAttribute { name: "itemScale"; value: 0.55 }
            PathAttribute { name: "itemAngle"; value: -52 }
            PathAttribute { name: "itemOpacity"; value: 0.0 }
            PathAttribute { name: "itemZ"; value: 0 }
        }

        Keys.onLeftPressed: decrementCurrentIndex()
        Keys.onRightPressed: incrementCurrentIndex()
        Keys.onReturnPressed: root.apply()
        Keys.onEnterPressed: root.apply()
        Keys.onPressed: (e) => {
            if (e.key === Qt.Key_N) { root.openStudio(); e.accepted = true; }
            else if (e.key === Qt.Key_R) { Walls.random(); view.currentIndex = Walls.files.indexOf(Walls.current); }
            else if (e.key === Qt.Key_T) {
                const t = Walls.transitions;
                Walls.transition = t[(t.indexOf(Walls.transition) + 1) % t.length];
            }
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.NoButton
            onWheel: (w) => w.angleDelta.y > 0 ? view.decrementCurrentIndex() : view.incrementCurrentIndex()
        }

        delegate: Item {
            id: cell
            required property string modelData
            required property int index
            readonly property bool isCurrent: PathView.isCurrentItem
            readonly property bool isActive: modelData === Walls.current

            width: view.itemW
            height: view.itemH
            z: PathView.itemZ
            scale: PathView.itemScale
            opacity: PathView.itemOpacity
            transform: Rotation {
                origin.x: cell.width / 2; origin.y: cell.height / 2
                axis { x: 0; y: 1; z: 0 }
                angle: cell.PathView.itemAngle
            }

            // drop shadow
            RectangularShadow {
                anchors.fill: frame
                radius: frame.radius
                blur: 40
                spread: 4
                offset.y: 16
                color: Qt.rgba(0, 0, 0, 0.7)
            }

            Image {
                id: thumb
                anchors.fill: parent
                source: "file://" + cell.modelData
                sourceSize.width: 960
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                visible: false
            }
            Rectangle {
                id: maskRect
                anchors.fill: parent
                radius: 22
                visible: false
                layer.enabled: true
            }
            MultiEffect {
                anchors.fill: parent
                source: thumb
                maskEnabled: true
                maskSource: maskRect
                brightness: cell.isCurrent ? 0 : -0.25
                Behavior on brightness { NumberAnimation { duration: Theme.anim } }
            }
            // loading shimmer
            Rectangle {
                anchors.fill: parent
                radius: 22
                color: Theme.surface
                visible: thumb.status !== Image.Ready
                Txt { anchors.centerIn: parent; text: "…"; color: Theme.muted; font.pixelSize: 30 }
            }

            Rectangle {
                id: frame
                anchors.fill: parent
                radius: 22
                color: "transparent"
                border.width: cell.isCurrent ? 3 : 1
                border.color: cell.isActive ? Theme.accent : (cell.isCurrent ? Theme.text : Qt.rgba(1, 1, 1, 0.15))
                Behavior on border.color { ColorAnimation { duration: Theme.anim } }
            }

            // "current" badge
            Rectangle {
                visible: cell.isActive
                anchors { top: parent.top; right: parent.right; margins: 16 }
                width: badge.implicitWidth + 20; height: 28; radius: 14
                color: Theme.accent
                Txt { id: badge; anchors.centerIn: parent; text: "● ACTIVE"; color: Theme.base; font.bold: true; font.pixelSize: 11 }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: cell.isCurrent ? root.apply() : (view.currentIndex = cell.index)
            }
        }
    }

    // ── footer controls ────────────────────────────────────
    ColumnLayout {
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottomMargin: parent.height * 0.06
        spacing: 18
        opacity: root.shown ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.anim } }

        // big apply button
        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: applyRow.implicitWidth + 44
            implicitHeight: 50
            radius: 25
            readonly property bool same: root.selected === Walls.current
            color: same ? Theme.surface : (applyMa.containsMouse ? Qt.lighter(Theme.accent, 1.15) : Theme.accent)
            border.color: same ? Theme.border : "transparent"
            Behavior on color { ColorAnimation { duration: Theme.animFast } }
            Row {
                id: applyRow
                anchors.centerIn: parent
                spacing: 10
                Txt { text: parent.parent.same ? "✓" : "⏎"; font.family: Theme.symbols; font.pixelSize: 18; color: parent.parent.same ? Theme.accent : Theme.base }
                Txt { text: parent.parent.same ? "Applied" : "Set wallpaper"; font.bold: true; font.pixelSize: 15; color: parent.parent.same ? Theme.subtext : Theme.base }
            }
            MouseArea { id: applyMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.apply() }
        }

        // options row
        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: opts.implicitWidth + 24
            implicitHeight: 52
            radius: 26
            color: Qt.alpha(Theme.base, 0.75)
            border.color: Theme.border

            Row {
                id: opts
                anchors.centerIn: parent
                spacing: 6

                Txt { text: "transition"; color: Theme.muted; font.pixelSize: 12; anchors.verticalCenter: parent.verticalCenter; rightPadding: 4 }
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
                Rectangle { width: 1; height: 26; color: Theme.border; anchors.verticalCenter: parent.verticalCenter }
                Txt { text: "rotate"; color: Theme.muted; font.pixelSize: 12; anchors.verticalCenter: parent.verticalCenter; leftPadding: 6; rightPadding: 4 }
                Repeater {
                    model: [0, 10, 30, 60]
                    delegate: Chip {
                        required property int modelData
                        label: modelData === 0 ? "off" : modelData < 60 ? modelData + "m" : "1h"
                        active: Walls.rotateMinutes === modelData
                        tint: active ? Theme.accent2 : Theme.subtext
                        onClicked: Walls.rotateMinutes = modelData
                    }
                }
                Chip {
                    label: (Walls.byTime ? "● " : "○ ") + "match time & weather"
                    active: Walls.byTime
                    tint: active ? Theme.accent2 : Theme.subtext
                    onClicked: Walls.byTime = !Walls.byTime
                }
                Rectangle { width: 1; height: 26; color: Theme.border; anchors.verticalCenter: parent.verticalCenter }
                Chip {
                    glyph: "+"; label: "new from Wallhaven"; tint: Theme.accent
                    onClicked: root.openStudio()
                }
                Chip {
                    glyph: "⚄"; label: "random"; tint: Theme.accent2
                    onClicked: { Walls.random(); view.currentIndex = Walls.files.indexOf(Walls.current); }
                }
            }
        }

        Txt {
            Layout.alignment: Qt.AlignHCenter
            text: "← → browse   ·   Enter apply   ·   R random   ·   T transition   ·   N new   ·   Esc close"
            color: Theme.muted
            font.pixelSize: 12
        }
    }

    // arrows
    Repeater {
        model: [-1, 1]
        delegate: Rectangle {
            required property int modelData
            anchors.verticalCenter: parent.verticalCenter
            x: modelData < 0 ? 40 : parent.width - width - 40
            width: 56; height: 56; radius: 28
            color: arrowMa.containsMouse ? Qt.alpha(Theme.accent, 0.25) : Qt.alpha(Theme.base, 0.6)
            border.color: arrowMa.containsMouse ? Theme.accent : Theme.border
            opacity: root.shown ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.anim } }
            Txt { anchors.centerIn: parent; text: parent.modelData < 0 ? "‹" : "›"; font.pixelSize: 34; color: Theme.text }
            MouseArea {
                id: arrowMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: parent.modelData < 0 ? view.decrementCurrentIndex() : view.incrementCurrentIndex()
            }
        }
    }

    // ── studio: new wallpapers from Wallhaven ──────────────
    Rectangle {
        id: studioBox
        visible: root.studio
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.55)
        MouseArea { anchors.fill: parent; onClicked: root.closeStudio() }
        Rectangle {
            anchors.centerIn: parent
            width: Math.min(parent.width * 0.78, 1700)
            height: parent.height * 0.8
            radius: Theme.radius + 6
            color: Qt.alpha(Theme.base, 0.96)
            border.color: Theme.border
            MouseArea { anchors.fill: parent }          // clicks inside don't close it
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 22
                spacing: 14
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12
                    Txt { text: "new wallpapers"; font.pixelSize: 22; font.bold: true }
                    Txt { text: "wallhaven.cc · safe for work · at least your screen size"; color: Theme.muted; font.pixelSize: 12; Layout.alignment: Qt.AlignBottom; bottomPadding: 3 }
                    Item { Layout.fillWidth: true }
                    Txt { text: "Esc back"; color: Theme.muted; font.pixelSize: 12 }
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 42
                        radius: 21
                        color: Theme.surface
                        border.color: whInput.activeFocus ? Theme.accent : Theme.border
                        TextInput {
                            id: whInput
                            anchors.fill: parent
                            anchors.leftMargin: 18; anchors.rightMargin: 18
                            verticalAlignment: TextInput.AlignVCenter
                            color: Theme.text; selectionColor: Theme.accent
                            font.family: Theme.font; font.pixelSize: 15
                            clip: true
                            text: Walls.query === "*" ? "" : Walls.query
                            Keys.onReturnPressed: Walls.search(text || "*")
                            Keys.onEnterPressed: Walls.search(text || "*")
                            Txt { visible: !whInput.text; anchors.verticalCenter: parent.verticalCenter
                                  text: "cyberpunk city, mountains at night, studio ghibli… (enter)"; color: Theme.muted; font.pixelSize: 14 }
                        }
                    }
                    Repeater {
                        model: ["cyberpunk", "anime", "mountains", "space", "rainy city", "minimal"]
                        Chip { required property string modelData; label: modelData; onClicked: { whInput.text = modelData; Walls.search(modelData); } }
                    }
                }
                GridView {
                    id: grid
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    model: Walls.hits
                    readonly property int cols: Math.max(2, Math.floor(width / 330))
                    cellWidth: width / cols
                    cellHeight: cellWidth * 9 / 16 + 30
                    boundsBehavior: Flickable.StopAtBounds
                    onAtYEndChanged: if (atYEnd && Walls.hits.length && !Walls.searching && Walls.page < Walls.lastPage) Walls.search(Walls.query, true)
                    delegate: Item {
                        id: hit
                        required property var modelData
                        width: grid.cellWidth
                        height: grid.cellHeight
                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 6
                            anchors.bottomMargin: 24
                            radius: Theme.radius
                            color: modelData.colors && modelData.colors.length ? modelData.colors[0] : Theme.surface
                            border.width: hma.containsMouse ? 2 : 0
                            border.color: Theme.accent
                            clip: true
                            Image {
                                anchors.fill: parent
                                anchors.margins: parent.border.width
                                source: hit.modelData.thumb
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                sourceSize.width: 400
                            }
                            Rectangle {
                                anchors.fill: parent
                                color: Qt.rgba(0, 0, 0, 0.55)
                                visible: Walls.fetching === hit.modelData.id
                                Txt { anchors.centerIn: parent; text: "downloading…"; font.pixelSize: 13 }
                            }
                            Rectangle {
                                visible: hit.modelData.have
                                anchors.top: parent.top; anchors.right: parent.right; anchors.margins: 8
                                width: hv.implicitWidth + 14; height: 22; radius: 11
                                color: Qt.alpha(Theme.ok, 0.85)
                                Txt { id: hv; anchors.centerIn: parent; text: "✓ yours"; color: Theme.base; font.pixelSize: 11; font.bold: true }
                            }
                            MouseArea {
                                id: hma
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Walls.download(hit.modelData)
                            }
                        }
                        Txt {
                            anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.leftMargin: 8
                            text: hit.modelData.res + "   ♥ " + hit.modelData.favorites
                            color: Theme.muted; font.pixelSize: 11
                        }
                    }
                    Txt {
                        anchors.centerIn: parent
                        visible: !Walls.hits.length
                        text: Walls.searching ? "searching…" : Walls.searchError
                        color: Theme.muted
                    }
                }
                Txt { text: "click one to download it and set it  ·  it's added to your wallpapers (" + Walls.dir.replace(Quickshell.env("HOME"), "~") + ")"; color: Theme.muted; font.pixelSize: 11 }
            }
        }
    }
}
