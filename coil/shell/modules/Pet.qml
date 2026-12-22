import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io
import qs.services

// Coily, the desktop pet (Fx.pet): a little pixel blob in the accent colour.
// It sits on the focused window's top edge and wanders along it, hops over
// when you switch windows, dances to the bass, watches your mouse, falls
// asleep when nothing happens, and loves being clicked.
Scope {
    id: pet

    // ── state (global, in Hyprland's layout coordinates) ──
    readonly property int px: 3                         // screen pixels per art pixel
    readonly property int w: 16 * px
    readonly property int h: 13 * px
    property real x: 400
    property real y: 400                                // feet
    property real vy: 0
    property bool airborne: false
    property real targetX: 400
    property int dir: 1                                 // facing: 1 right, -1 left
    property string mood: "idle"                        // idle | walk | dance | sleep | happy
    property real lastActive: Date.now()
    property real happyUntil: 0
    property int frame: 0
    property real squash: 1

    // the surface it stands on: top edge of the focused window, else the screen floor
    readonly property var mon: Hyprland.focusedMonitor
    // only a window on the workspace you're looking at (an empty workspace keeps the old one "active")
    readonly property var win: {
        const t = Hyprland.activeToplevel, o = t && t.lastIpcObject;
        if (!o || !o.at || !o.workspace) return null;
        return mon && mon.activeWorkspace && o.workspace.id === mon.activeWorkspace.id ? o : null;
    }
    readonly property real floorY: mon ? mon.y + mon.height / (mon.scale || 1) - 6 : 1000
    readonly property real surfL: win ? win.at[0] + 14 : (mon ? mon.x + 40 : 0)
    readonly property real surfR: win ? win.at[0] + win.size[0] - w - 14 : (mon ? mon.x + mon.width / (mon.scale || 1) - w - 40 : 800)
    readonly property real surfY: win && !win.fullscreen ? win.at[1] + 1 : floorY      // feet on the top border

    onSurfYChanged: hop()
    onSurfLChanged: if (x < surfL || x > surfR) hop()

    function hop() {
        if (!Fx.pet) return;
        airborne = true;
        vy = -520;
        targetX = surfL + Math.random() * Math.max(1, surfR - surfL);
    }
    function wake() { lastActive = Date.now(); }
    function poke() {
        wake();
        happyUntil = Date.now() + 2200;
        if (!airborne) { airborne = true; vy = -330; }
        heartAnim.restart();
    }
    property real heartT: 1
    NumberAnimation { id: heartAnim; target: pet; property: "heartT"; from: 0; to: 1; duration: 1300; easing.type: Easing.OutCubic }

    Connections {
        target: Cursor
        function onXChanged() {
            if (Math.abs(Cursor.x - pet.x - pet.w / 2) < 260 && Math.abs(Cursor.y - pet.y) < 220) pet.wake();
        }
    }

    // ── simulation, 30 fps ────────────────────────────────
    Timer {
        interval: 33
        repeat: true
        running: Fx.pet
        onTriggered: {
            const dt = 0.033, now = Date.now();
            pet.frame++;

            // falling / hopping
            if (pet.airborne) {
                pet.vy += 1500 * dt;
                pet.y += pet.vy * dt;
                pet.x += (pet.targetX - pet.x) * Math.min(1, dt * 4);
                if (pet.vy > 0 && pet.y >= pet.surfY) {
                    pet.y = pet.surfY; pet.vy = 0; pet.airborne = false;
                    pet.squash = 0.7;                              // landing squish
                }
            } else {
                pet.y = pet.surfY;
                pet.x = Math.max(pet.surfL, Math.min(pet.surfR, pet.x));
            }
            pet.squash += (1 - pet.squash) * 0.2;

            // mood
            if (now < pet.happyUntil) pet.mood = "happy";
            else if (Music.playing && Fx.bars.length) { pet.mood = "dance"; pet.lastActive = now; }
            else if (now - pet.lastActive > 90000) pet.mood = "sleep";
            else if (Math.abs(pet.targetX - pet.x) > 3) pet.mood = "walk";
            else pet.mood = "idle";

            // wander now and then
            if (!pet.airborne && pet.mood === "idle" && Math.random() < 0.006)
                pet.targetX = pet.surfL + Math.random() * Math.max(1, pet.surfR - pet.surfL);
            if (!pet.airborne && pet.mood === "walk") {
                const step = 55 * dt * Math.sign(pet.targetX - pet.x);
                pet.dir = step > 0 ? 1 : -1;
                pet.x += Math.abs(step) > Math.abs(pet.targetX - pet.x) ? pet.targetX - pet.x : step;
            }
            // dancing: little hops on big kicks
            if (pet.mood === "dance" && !pet.airborne && Fx.kick > 0.95 && Math.random() < 0.35) {
                pet.airborne = true; pet.vy = -260; pet.targetX = pet.x + (Math.random() - 0.5) * 30;
            }
        }
    }

    // ── one transparent layer per screen; only the pet takes clicks ──
    Variants {
        model: Fx.pet ? Quickshell.screens : []
        delegate: Component {
            PanelWindow {
                id: layer
                required property var modelData
                screen: modelData
                anchors { top: true; bottom: true; left: true; right: true }
                exclusionMode: ExclusionMode.Ignore
                color: "transparent"
                WlrLayershell.layer: WlrLayer.Top
                WlrLayershell.namespace: "coil-pet"
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                mask: Region { item: body }

                readonly property bool here: pet.x + pet.w / 2 >= modelData.x && pet.x + pet.w / 2 < modelData.x + modelData.width

                Item {
                    id: body
                    visible: layer.here
                    x: pet.x - layer.modelData.x
                    y: pet.y - layer.modelData.y - pet.h
                    width: pet.w
                    height: pet.h

                    Canvas {
                        id: art
                        anchors.fill: parent
                        transform: [
                            Scale {   // squash & stretch; dancing bounces with the bass
                                origin.x: pet.w / 2; origin.y: pet.h
                                xScale: (pet.mood === "dance" ? 1 + Fx.kick * 0.12 : 1) * (2 - pet.squash) * (pet.dir < 0 ? -1 : 1)
                                yScale: (pet.mood === "dance" ? 1 - Fx.kick * 0.15 : pet.mood === "sleep" ? 0.9 + 0.03 * Math.sin(pet.frame / 12) : 1) * pet.squash
                            }
                        ]
                        // a soft version of the accent, so it reads on dark and light windows
                        readonly property color bodyCol: Theme.colorful ? Qt.hsla(Theme.hue, 0.55, 0.68, 1) : "#d9d9d9"
                        readonly property color lineCol: Theme.colorful ? Qt.hsla(Theme.hue, 0.5, 0.18, 1) : "#2a2a2a"
                        readonly property color shineCol: Qt.lighter(bodyCol, 1.25)
                        readonly property int tick: pet.frame
                        onTickChanged: requestPaint()
                        onBodyColChanged: requestPaint()

                        // 16×13; o outline, b body, l shine, c cheek, f feet
                        readonly property var sprite: [
                            "......oooo......",
                            "....oobbbboo....",
                            "...obbbbbbbbo...",
                            "..obllbbbbbbbo..",
                            "..oblbbbbbbbbo..",
                            ".obbbbbbbbbbbbo.",
                            ".obbbbbbbbbbbbo.",
                            ".obbbbbbbbbbbbo.",
                            ".obcbbbbbbbbcbo.",
                            ".obbbbbbbbbbbbo.",
                            "..obbbbbbbbbbo..",
                            "...oooooooooo...",
                            "....ff....ff...."
                        ]
                        onPaint: {
                            const ctx = getContext("2d"), p = pet.px;
                            ctx.reset();
                            const walkFeet = pet.mood === "walk" && Math.floor(pet.frame / 5) % 2;
                            const col = { o: lineCol, b: bodyCol, l: shineCol, c: "#ff8fa8", f: lineCol };
                            for (let r = 0; r < sprite.length; r++) {
                                let row = sprite[r];
                                if (r === 12 && walkFeet) row = "...ff......ff...";
                                if (r === 12 && pet.airborne) row = ".....ff..ff.....";
                                for (let c = 0; c < 16; c++) {
                                    const k = row[c];
                                    if (k === ".") continue;
                                    ctx.fillStyle = col[k];
                                    ctx.fillRect(c * p, r * p, p, p);
                                }
                            }
                            // eyes: look toward the mouse, blink, close when asleep, ^^ when happy
                            const dx = Math.max(-1, Math.min(1, Math.round((Cursor.x - pet.x - pet.w / 2) / 120))) * pet.dir;
                            const blink = pet.frame % 110 < 4;
                            ctx.fillStyle = "#101010";
                            for (const ex of [5, 10]) {
                                const x = (ex + dx) * p;
                                if (pet.mood === "sleep" || blink) ctx.fillRect(x - p * 0.5, 7 * p, p * 2, p * 0.7);
                                else if (pet.mood === "happy") { ctx.fillRect(x - p * 0.5, 6.4 * p, p, p * 0.7); ctx.fillRect(x + p * 0.5, 6.4 * p, p, p * 0.7); ctx.fillRect(x, 5.8 * p, p, p * 0.7); }
                                else { ctx.fillRect(x, 5.5 * p, p, p * 2); ctx.fillStyle = "#ffffff"; ctx.fillRect(x, 5.5 * p, p * 0.5, p * 0.5); ctx.fillStyle = "#101010"; }
                            }
                            // mouth
                            if (pet.mood === "dance" || pet.mood === "happy") { ctx.fillRect(7 * p, 9 * p, p * 2, p); ctx.fillRect(7.5 * p, 10 * p, p, p * 0.6); }
                            else if (pet.mood !== "sleep") ctx.fillRect(7.5 * p, 9 * p, p, p * 0.6);
                        }
                    }

                    // z z z
                    Repeater {
                        model: pet.mood === "sleep" ? 3 : 0
                        Text {
                            textFormat: Text.PlainText
                            required property int index
                            readonly property real t: ((pet.frame / 45 + index / 3) % 1)
                            text: "z"
                            font.family: Theme.font
                            font.bold: true
                            font.pixelSize: 10 + index * 3
                            color: Theme.accent
                            x: pet.w * 0.7 + t * 18 + index * 4
                            y: -t * 34 - index * 4
                            opacity: 1 - t
                        }
                    }

                    // hearts when clicked
                    Item {
                        id: hearts
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: -10
                        readonly property real t: pet.heartT
                        Repeater {
                            model: 4
                            Text {
                                textFormat: Text.PlainText
                                required property int index
                                visible: hearts.t < 1
                                text: "♥"
                                font.pixelSize: 12 + (index % 2) * 5
                                color: index % 2 ? Theme.accent : "#ff7aa2"
                                x: (index - 1.5) * 14 * (0.5 + hearts.t)
                                y: -hearts.t * (34 + index * 7)
                                opacity: 1 - hearts.t
                            }
                        }
                    }

                    TapHandler { onTapped: pet.poke() }
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                }
            }
        }
    }

    Component.onCompleted: { x = surfL + 40; y = surfY; targetX = x; }

    IpcHandler {
        target: "pet"
        function where(): string { return JSON.stringify({ x: pet.x, y: pet.y, mood: pet.mood, surfL: pet.surfL, surfR: pet.surfR, surfY: pet.surfY, air: pet.airborne, at: pet.win ? pet.win.at : null, cls: pet.win ? pet.win.class : "" }); }
        function poke(): void { pet.poke(); }
    }
}
