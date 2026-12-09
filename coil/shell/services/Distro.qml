pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Which Linux this is (/etc/os-release), so coil can use the right package
// manager (Portage on Gentoo, pacman on Arch / CachyOS / EndeavourOS / Manjaro)
// and wording. Services go through bin/coil-svc (OpenRC or systemd).
Singleton {
    id: root

    property var os: ({})
    readonly property string id: os.ID || ""
    readonly property string name: os.NAME || os.PRETTY_NAME || "Linux"
    readonly property bool gentoo: id === "gentoo" || /\bgentoo\b/.test(os.ID_LIKE || "")
    readonly property bool arch: id === "arch" || /\barch\b/.test(os.ID_LIKE || "")
    readonly property string pkgTool: Quickshell.shellDir + "/../bin/" + (arch ? "coil-pacman" : "coil-portage")
    readonly property string svcTool: Quickshell.shellDir + "/../bin/coil-svc"

    FileView {
        path: "/etc/os-release"
        blockLoading: true
        onLoaded: {
            const o = {};
            for (const line of text().split("\n")) {
                const m = line.match(/^([A-Z_]+)=(.*)$/);
                if (m) o[m[1]] = m[2].replace(/^["']|["']$/g, "");
            }
            root.os = o;
        }
    }
}
