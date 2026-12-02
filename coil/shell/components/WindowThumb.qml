import QtQuick
import Quickshell.Wayland

// Live picture of one window (a HyprlandToplevel), letterboxed to fit.
// Works for windows on hidden workspaces too.
Item {
    id: root
    property var toplevel
    property bool live: true
    readonly property bool ready: view.hasContent

    ScreencopyView {
        id: view
        captureSource: root.toplevel && root.toplevel.wayland ? root.toplevel.wayland : null
        live: root.live
        readonly property real ar: sourceSize.width > 0 ? sourceSize.width / sourceSize.height : 16 / 9
        width: Math.min(root.width, root.height * ar)
        height: width / ar
        anchors.centerIn: parent
    }
}
