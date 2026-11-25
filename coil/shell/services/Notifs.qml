pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

// Notification daemon (replaces mako while Coil runs).
Singleton {
    id: root

    property bool dnd: false
    readonly property var list: server.trackedNotifications.values
    readonly property int count: list.length

    // notifications currently shown as popups
    property var popups: []

    signal posted(var n)

    function dismissAll() {
        for (const n of list.slice()) n.dismiss();
        popups = [];
    }
    function hidePopup(n) { popups = popups.filter(p => p !== n); }

    NotificationServer {
        id: server
        keepOnReload: true
        bodySupported: true
        bodyMarkupSupported: true
        actionsSupported: true
        imageSupported: true
        persistenceSupported: true

        onNotification: (n) => {
            n.tracked = true;
            if (!root.dnd || n.urgency === NotificationUrgency.Critical)
                root.popups = [n, ...root.popups].slice(0, 5);
            root.posted(n);
        }
    }

    IpcHandler {
        target: "notifs"
        function clear(): void { root.dismissAll(); }
        function dnd(): void { root.dnd = !root.dnd; }
    }
}
