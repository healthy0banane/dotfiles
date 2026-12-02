import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.components

// Wallpaper switcher: fullscreen cover-flow carousel over a blurred preview.
//   ← / →  or scroll   browse        Enter / click   apply
//   R                  random        T               cycle transition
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

    onShownChanged: if (shown) {
        Walls.rescan();
        const i = Walls.files.indexOf(Walls.current);
        view.currentIndex = Math.max(0, i);
        view.forceActiveFocus();
    }

    function apply() { if (selected) Walls.set(selected); }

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
            if (e.key === Qt.Key_R) { Walls.random(); view.currentIndex = Walls.files.indexOf(Walls.current); }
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
                Rectangle { width: 1; height: 26; color: Theme.border; anchors.verticalCenter: parent.verticalCenter }
                Chip {
                    glyph: "⚄"; label: "random"; tint: Theme.accent2
                    onClicked: { Walls.random(); view.currentIndex = Walls.files.indexOf(Walls.current); }
                }
            }
        }

        Txt {
            Layout.alignment: Qt.AlignHCenter
            text: "← → browse   ·   Enter apply   ·   R random   ·   T transition   ·   Esc close"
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
}
