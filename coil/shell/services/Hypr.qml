pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland

// Hyprland helpers. Hyprland >= 0.55 with a Lua config takes Lua dispatcher
// expressions (same as `hyprctl dispatch 'hl.dsp.exit()'` in your config).
Singleton {
    id: root

    readonly property var focusedMonitor: Hyprland.focusedMonitor
    readonly property int activeWs: focusedMonitor && focusedMonitor.activeWorkspace ? focusedMonitor.activeWorkspace.id : 1

    function dispatch(lua) { Hyprland.dispatch(lua); }
    function gotoWs(id)    { dispatch("hl.dsp.focus({ workspace = " + id + " })"); }
    function relWs(d)      { dispatch("hl.dsp.focus({ workspace = \"e" + (d > 0 ? "+" : "-") + Math.abs(d) + "\" })"); }
    function exit()        { dispatch("hl.dsp.exit()"); }

    function screenFor(monitor) {
        if (!monitor) return Quickshell.screens[0];
        for (const s of Quickshell.screens) if (s.name === monitor.name) return s;
        return Quickshell.screens[0];
    }
    readonly property var focusedScreen: screenFor(focusedMonitor)
}
