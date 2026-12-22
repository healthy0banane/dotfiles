import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.services
import qs.components

// Results of bin/coil-screen: translate (SUPER+SHIFT+T), grab text (SUPER+SHIFT+O),
// explain (SUPER+SHIFT+E), colour picker (SUPER+SHIFT+P).
Overlay {
    id: root
    panel: "screentool"
    cardAnchor: "top-right"
    dim: 0.15
    cardWidth: 600
    cardHeight: Math.min((screen ? screen.height : 1000) - 80, Math.max(220, body.implicitHeight + 40))

    property var r: ({})
    readonly property string kind: r.kind || ""
    readonly property bool working: r.state === "working"
    readonly property string tool: Quickshell.shellDir + "/../bin/coil-screen"
    readonly property var titles: ({ translate: "Translate", grab: "Text copied", explain: "Explain this", color: "Colour" })

    function copy(t) { Quickshell.execDetached(["wl-copy", t]); copied = t; copiedTimer.restart(); }
    property string copied: ""
    Timer { id: copiedTimer; interval: 1500; onTriggered: root.copied = "" }

    FileView {
        id: file
        path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/coil/screen-result.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { try { root.r = JSON.parse(text()); } catch (e) {} }
    }
    IpcHandler {
        target: "screentool"
        function open(): void { file.reload(); Panels.show("screentool"); }   // not "show": that clashes with the qs CLI
        function translate(): void { Quickshell.execDetached([root.tool, "translate"]); }
        function grab(): void { Quickshell.execDetached([root.tool, "grab"]); }
        function explain(): void { Quickshell.execDetached([root.tool, "explain"]); }
        function color(): void { Quickshell.execDetached([root.tool, "color"]); }
    }

    component Btn: Rectangle {
        id: b
        property string text: ""
        signal clicked()
        implicitWidth: bt.implicitWidth + 22
        implicitHeight: 28
        radius: 14
        color: bma.containsMouse ? Theme.overlay : Theme.surface
        border.color: Theme.border
        Txt { id: bt; anchors.centerIn: parent; text: b.text; font.pixelSize: 12 }
        MouseArea { id: bma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: b.clicked() }
    }
    // selectable text block
    component Block: TextEdit {
        width: parent ? parent.width : 100
        readOnly: true
        selectByMouse: true
        wrapMode: TextEdit.Wrap
        color: Theme.text
        selectionColor: Theme.accent
        font.family: Theme.font
        font.pixelSize: 14
        textFormat: TextEdit.PlainText
    }

    Flickable {
        anchors.fill: parent
        anchors.margins: 20
        contentHeight: body.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Column {
            id: body
            width: parent.width
            spacing: 12

            RowLayout {
                width: parent.width
                Txt { text: root.titles[root.kind] || ""; font.pixelSize: 18; font.bold: true; Layout.fillWidth: true }
                Txt {
                    text: root.working ? (root.kind === "explain" ? "Claude is looking…" : "reading…")
                        : root.copied ? "✓ copied" : root.r.lang ? root.r.lang + (root.r.translation ? " → " + root.r.to : "") : ""
                    color: root.copied ? Theme.ok : Theme.muted; font.pixelSize: 12
                }
            }

            // the selection
            Image {
                visible: root.kind !== "color" && !!root.r.image && (root.working || root.kind === "explain")
                width: Math.min(parent.width, implicitWidth); height: visible ? Math.min(220, width * implicitHeight / Math.max(1, implicitWidth)) : 0
                fillMode: Image.PreserveAspectFit
                horizontalAlignment: Image.AlignLeft
                source: root.r.image ? "file://" + root.r.image + "?" + root.r.time : ""
                cache: false
            }
            Txt { visible: root.r.state === "error"; text: "⚠ " + (root.r.error || ""); color: Theme.danger; wrapMode: Text.WordWrap; width: parent.width }

            // translate
            Column {
                visible: root.kind === "translate" && root.r.state === "done"
                width: parent.width
                spacing: 8
                Block { text: root.r.translation || root.r.text || ""; font.pixelSize: 16 }
                Rectangle { width: parent.width; height: 1; color: Theme.border; visible: !!root.r.translation }
                Block { visible: !!root.r.translation; text: root.r.text || ""; color: Theme.subtext; font.pixelSize: 12 }
                Row {
                    spacing: 8
                    Btn { text: "copy translation"; visible: !!root.r.translation; onClicked: root.copy(root.r.translation) }
                    Btn { text: "copy original"; onClicked: root.copy(root.r.text) }
                }
            }
            // grab
            Column {
                visible: root.kind === "grab" && root.r.state === "done"
                width: parent.width
                spacing: 8
                Rectangle {
                    width: parent.width; height: gt.implicitHeight + 20; radius: 8
                    color: Theme.mantle; border.color: Theme.border
                    Block { id: gt; x: 10; y: 10; width: parent.width - 20; text: root.r.text || ""; font.pixelSize: 13 }
                }
                Txt { text: "in your clipboard" + (root.r.via === "tesseract" ? " · read offline (Tesseract)" : ""); color: Theme.muted; font.pixelSize: 11 }
            }
            // explain
            Column {
                visible: root.kind === "explain" && root.r.state === "done"
                width: parent.width
                spacing: 8
                Txt {
                    width: parent.width
                    wrapMode: Text.WordWrap
                    textFormat: Text.MarkdownText
                    text: Safe.markdown(root.r.text)
                    font.pixelSize: 14
                    lineHeight: 1.2
                }
                Row {
                    spacing: 8
                    Btn { text: "copy"; onClicked: root.copy(root.r.text) }
                    Btn { text: "explain something else"; onClicked: { Panels.close(); Quickshell.execDetached([root.tool, "explain"]); } }
                }
            }
            // colour
            Column {
                visible: root.kind === "color" && !!root.r.hex
                width: parent.width
                spacing: 12
                Row {
                    spacing: 14
                    Rectangle { width: 72; height: 72; radius: 12; color: root.r.hex || "transparent"; border.color: Theme.border }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 4
                        Txt { text: root.r.hex || ""; font.pixelSize: 22; font.bold: true }
                        Txt { text: root.r.rgb ? "rgb(" + root.r.rgb.join(", ") + ")   hsl(" + root.r.hsl[0] + ", " + root.r.hsl[1] + "%, " + root.r.hsl[2] + "%)" : ""; color: Theme.subtext; font.pixelSize: 12 }
                        Txt { text: "hex copied · click any colour to copy it"; color: Theme.muted; font.pixelSize: 11 }
                    }
                }
                Repeater {
                    model: root.r.palette ? [["shades", root.r.palette.shades], ["goes with it", root.r.palette.matching.concat(root.r.palette.contrast)], ["triad", root.r.palette.triad]].filter(x => x[1].length) : []
                    Column {
                        required property var modelData
                        spacing: 4
                        Txt { text: modelData[0]; color: Theme.muted; font.pixelSize: 11 }
                        Row {
                            spacing: 6
                            Repeater {
                                model: modelData[1]
                                Rectangle {
                                    required property string modelData
                                    width: 96; height: 44; radius: 8
                                    color: modelData
                                    border.color: Theme.border
                                    Rectangle {
                                        anchors.bottom: parent.bottom; anchors.horizontalCenter: parent.horizontalCenter; anchors.bottomMargin: 4
                                        width: hx.implicitWidth + 8; height: 16; radius: 4; color: Qt.rgba(0, 0, 0, 0.45)
                                        Txt { id: hx; anchors.centerIn: parent; text: parent.parent.modelData; font.pixelSize: 10; color: "white" }
                                    }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.copy(parent.modelData) }
                                }
                            }
                        }
                    }
                }
                Btn { text: "pick another"; onClicked: { Panels.close(); Quickshell.execDetached([root.tool, "color"]); } }
            }
        }
    }
}
