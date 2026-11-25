pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Which overlay is open. Only one at a time; opening one closes the rest.
Singleton {
    id: root
    property string open: ""   // "", "launcher", "hub", "services", "power", "walls"

    function toggle(name) { open = (open === name) ? "" : name; }
    function show(name)   { open = name; }
    function close()      { open = ""; }

    // `qs -c coil ipc call panel toggle launcher`
    IpcHandler {
        target: "panel"
        function toggle(name: string): void { root.toggle(name); }
        function open(name: string): void   { root.show(name); }  // "show" clashes with the qs CLI
        function close(): void              { root.close(); }
    }
}
