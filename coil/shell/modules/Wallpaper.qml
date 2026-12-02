import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.components

// Wallpaper layer with animated transitions (fade / wipe / grow / slide / zoom).
// `base` always holds the settled wallpaper; `incoming` animates the new one in
// on top, then hands over to `base` once that has loaded (no flash).
PanelWindow {
    id: root
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: Theme.base
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "coil-wallpaper"

    property string kind: "fade"     // transition in progress
    property real p: 1               // 0..1 progress
    property bool busy: false
    property string pending: ""

    function url(path) { return path ? "file://" + path : ""; }

    function change(path) {
        if (!path) return;
        if (!base.source.toString()) { base.source = url(path); return; }   // first load: no anim
        if (busy) { pending = path; return; }
        kind = Walls.pickTransition();
        incImg.source = url(path);
        if (incImg.status === Image.Ready) go();
    }
    // finish the hand-over once `base` shows the new image (also covers the
    // cached case where status is already Ready and never changes)
    function settle() {
        if (!busy || anim.running) return;
        if (base.status !== Image.Ready || base.source.toString() !== incImg.source.toString()) return;
        incoming.visible = false;
        busy = false;
        p = 1;
        if (pending) { const n = pending; pending = ""; change(n); }
    }
    function go() {
        busy = true;
        incoming.visible = true;
        p = 0;
        anim.restart();
    }

    Connections {
        target: Walls
        function onCurrentChanged() { root.change(Walls.current); }
    }
    Component.onCompleted: change(Walls.current)

    // both images, recoloured with the song on black-and-white wallpapers
    // and graded by the time of day
    Item {
        id: scene
        width: parent.width
        height: parent.height
        // parallax: drift a little away from the mouse (Fx.parallax)
        readonly property bool here: Fx.parallax && root.screen
            && Cursor.x >= root.screen.x && Cursor.x < root.screen.x + root.screen.width
            && Cursor.y >= root.screen.y && Cursor.y < root.screen.y + root.screen.height
        readonly property real rx: here ? (Cursor.x - root.screen.x) / root.screen.width - 0.5 : 0
        readonly property real ry: here ? (Cursor.y - root.screen.y) / root.screen.height - 0.5 : 0
        scale: Fx.parallax ? 1.035 : 1
        x: -rx * width * 0.025
        y: -ry * height * 0.025
        Behavior on x { SmoothedAnimation { velocity: 40 } }
        Behavior on y { SmoothedAnimation { velocity: 40 } }
        Behavior on scale { NumberAnimation { duration: 600 } }
        layer.enabled: Theme.wallTint > 0.001 || Daylight.active
        layer.effect: WallTint {}

        // ── settled image ───────────────────────────────────────
        Image {
            id: base
            width: root.width; height: root.height
            x: root.busy && root.kind === "slide" ? -root.width * 0.3 * root.p : 0
            scale: root.busy && root.kind === "zoom" ? 1 + 0.06 * root.p : 1
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: true
            onStatusChanged: root.settle()
        }

        // ── incoming image, clipped by a moving window ─────────
        Item {
            id: incoming
            visible: false
            clip: true
            readonly property real w: root.width
            readonly property real h: root.height
            x: root.kind === "slide" ? w * (1 - root.p) : root.kind === "grow" ? w / 2 * (1 - root.p) : 0
            y: root.kind === "grow" ? h / 2 * (1 - root.p) : 0
            width: root.kind === "wipe" ? w * root.p : root.kind === "grow" ? w * root.p : w
            height: root.kind === "grow" ? h * root.p : h
            opacity: root.kind === "fade" || root.kind === "zoom" ? root.p : 1

            Image {
                id: incImg
                // stay pinned to the screen while the clip window moves
                x: root.kind === "slide" ? 0 : -incoming.x
                y: -incoming.y
                width: root.width; height: root.height
                scale: root.kind === "zoom" ? 1.18 - 0.18 * root.p : 1
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: true
                onStatusChanged: if (status === Image.Ready && !root.busy && source.toString()) root.go()
            }

            // glowing leading edge for wipe / grow
            Rectangle {
                visible: root.kind === "wipe"
                anchors.right: parent.right
                width: 3; height: parent.height
                color: Theme.accent
                opacity: 0.9 * (1 - root.p)
            }
            Rectangle {
                visible: root.kind === "grow"
                anchors.fill: parent
                color: "transparent"
                border.width: 3
                border.color: Theme.accent
                opacity: 0.9 * (1 - root.p)
            }
        }
    }

    // grain + dust on black-and-white wallpapers (Fx.living)
    Living {}
    // the current lyric line (Fx.lyrics)
    DesktopLyrics {}
    // music visualizer along the bottom edge (Fx.visualizer)
    Visualizer {}

    NumberAnimation {
        id: anim
        target: root; property: "p"
        from: 0; to: 1
        duration: root.kind === "fade" ? 900 : 1100
        easing.type: root.kind === "slide" ? Easing.InOutQuart : Easing.InOutCubic
        onFinished: { base.source = incImg.source; Qt.callLater(root.settle); }
    }
}
