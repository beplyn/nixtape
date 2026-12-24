pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

// notification daemon: all stay in the center until dismissed, popups are on screen ones
Singleton {
    id: root

    // kept across reloads (a rebuild re-renders the config), with the notifications themselves
    PersistentProperties {
        id: kept
        reloadableId: "notifs"
        property bool dnd: false
        property var arrived: ({})
    }

    property alias dnd: kept.dnd
    readonly property bool centerOpen: Panels.current === "notifications"
    property var popupIds: []
    property alias arrived: kept.arrived
    property real now: Date.now()

    // Relative timestamp, like swaync's relative-timestamps.
    function age(id) {
        const t = arrived[id]
        if (t === undefined) return ""
        const mins = Math.floor((now - t) / 60000)
        if (mins < 1) return "now"
        if (mins < 60) return mins + "m"
        if (mins < 1440) return Math.floor(mins / 60) + "h"
        return Math.floor(mins / 1440) + "d"
    }

    Timer {
        interval: 30000
        running: root.count > 0
        repeat: true
        onTriggered: root.now = Date.now()
    }

    readonly property var list: server.trackedNotifications.values.slice().reverse()
    readonly property int count: list.length
    readonly property var popups: list.filter(n => popupIds.includes(n.id))

    // hakuspace's swaync timeouts: 4s normal, 2s low, critical stays.
    function timeoutFor(n) {
        if (n.urgency === NotificationUrgency.Critical) return 0
        if (n.expireTimeout > 0) return n.expireTimeout
        return n.urgency === NotificationUrgency.Low ? 2000 : 4000
    }

    function hidePopup(id) {
        popupIds = popupIds.filter(p => p !== id)
    }

    function clearAll() {
        for (const n of list.slice()) n.dismiss()
        popupIds = []
    }

    function toggleCenter() {
        Panels.toggle("notifications")
    }

    onCenterOpenChanged: if (centerOpen) popupIds = []

    // Default action if the sender offered one, else just close it.
    function activate(n) {
        const def = n.actions.find(a => a.identifier === "default")
        if (def) def.invoke()
        else n.dismiss()
    }

    NotificationServer {
        id: server
        keepOnReload: true
        persistenceSupported: true
        bodySupported: true
        bodyMarkupSupported: true
        bodyHyperlinksSupported: true
        bodyImagesSupported: false
        actionsSupported: true
        actionIconsSupported: false
        imageSupported: true
        inlineReplySupported: true

        onNotification: n => {
            const id = n.id
            n.tracked = true
            n.closed.connect(() => root.hidePopup(id))
            // carried over a reload: back in the center as it was, no sound or popup
            if (n.lastGeneration) return
            if (!root.centerOpen) Sounds.notification(n)
            root.now = Date.now()
            root.arrived = Object.assign({}, root.arrived, { [id]: root.now })
            if (!root.dnd && !root.centerOpen && !root.popupIds.includes(id))
                root.popupIds = root.popupIds.concat([id])
        }
    }

    IpcHandler {
        target: "notifications"
        function toggle(): void { root.toggleCenter() }
        function open(): void { Panels.open("notifications") }
        function close(): void { if (root.centerOpen) Panels.close() }
        function toggleDnd(): void { root.dnd = !root.dnd }
        function clear(): void { root.clearAll() }

    }
}
