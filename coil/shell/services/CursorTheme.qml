pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The mouse pointer is the Gentoo logo (bin/coil-cursor), painted in the theme
// colour: it follows the song while music plays and the wallpaper otherwise.
// Black-and-white themes get Gentoo's own lavender.
Singleton {
    id: root
    readonly property color colour: {
        if (!Theme.colorful) return "#b4a7f5";
        const c = Theme.accentTarget;      // bright and saturated enough to spot anywhere
        return Qt.hsla(Math.max(0, c.hslHue), Math.max(0.55, c.hslSaturation), Math.min(0.78, Math.max(0.62, c.hslLightness)), 1);
    }
    readonly property string hex: Theme.hex(colour)
    property string applied: ""

    onHexChanged: later.restart()
    Timer {
        id: later
        interval: 400                       // the theme settles over a few frames on a song change
        onTriggered: if (root.hex !== root.applied) {
            root.applied = root.hex;
            Quickshell.execDetached([Quickshell.shellDir + "/../bin/coil-cursor", root.hex]);
        }
    }
    Component.onCompleted: later.start()

    IpcHandler {
        target: "cursortheme"
        function info(): string { return JSON.stringify({ colorful: Theme.colorful, fromSong: Theme.fromSong, accent: Theme.hex(Theme.accentTarget), hex: root.hex, applied: root.applied }); }
        function apply(): void { root.applied = ""; later.restart(); }
    }
}
