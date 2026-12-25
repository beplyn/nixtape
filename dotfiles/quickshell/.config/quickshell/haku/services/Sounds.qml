pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Quiet freedesktop sounds for notifications (warning when critical, chime for timers),
// volume steps, screenshots, charger in/out. Silent in DND or game mode; toggle kept on
// disk (qs ipc call sounds toggle, or the control pane chip).
Singleton {
    id: root

    property bool enabled: true
    property bool loaded: false
    // pw-play's volume, under the output's
    property real level: 0.45

    readonly property string dir: "/run/current-system/sw/share/sounds/freedesktop/stereo/"
    readonly property bool quiet: !enabled || Notifs.dnd || GameMode.active

    // startup readings aren't events: a moment's grace
    property bool settled: false
    Timer {
        interval: 3000
        running: true
        onTriggered: root.settled = true
    }

    function play(name) {
        if (root.quiet || !root.settled) return
        Quickshell.execDetached(["pw-play", "--volume", String(root.level), root.dir + name + ".oga"])
    }

    // a notification's sound; none for the shell's screenshot notice (shutter played)
    function notification(n) {
        const app = n.appName ?? ""
        if (app === "Screenshot") return
        if (n.urgency === 2) play("dialog-warning")
        else if (app === "Timer") play("complete")
        else play("message-new-instant")
    }

    function toggle() {
        root.enabled = !root.enabled
        if (root.enabled) play("audio-volume-change")
        save()
    }

    // one tick per step, however fast keys repeat
    Connections {
        target: Audio
        function onPercentChanged() { tick.restart() }
    }
    Timer {
        id: tick
        interval: 60
        onTriggered: root.play("audio-volume-change")
    }

    // charger (laptops); never changes on desktops
    Connections {
        target: Battery
        function onChargingChanged() {
            if (Battery.present) root.play(Battery.charging ? "power-plug" : "power-unplug")
        }
    }

    function save() {
        if (root.loaded) store.setText(JSON.stringify({ enabled: root.enabled }))
    }
    FileView {
        id: store
        path: Quickshell.statePath("sounds.json")
        atomicWrites: true
        printErrors: false
        onLoaded: {
            try {
                const d = JSON.parse(text())
                if (typeof d.enabled === "boolean") root.enabled = d.enabled
            } catch (e) {}
            root.loaded = true
        }
        onLoadFailed: root.loaded = true
    }

    IpcHandler {
        target: "sounds"
        function toggle(): void { root.toggle() }
        function play(name: string): void { root.play(name) }
    }
}
