pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// Game mode: animations, blur and shadows off, do not disturb on. The previous state is
// saved to disk, so turning it off restores exactly that. Survives shell restarts and
// config reloads (rebuilds do one) by reapplying.
Singleton {
    id: root

    property bool active: false
    // { animations, blur, shadow, dnd } from before
    property var saved: null

    readonly property var options: ({
        animations: "animations:enabled",
        blur: "decoration:blur:enabled",
        shadow: "decoration:shadow:enabled"
    })

    function apply(on) {
        Quickshell.execDetached([Theme.bin.hyprctl, "eval",
            "hl.config({ animations = { enabled = " + on.animations + " }, "
            + "decoration = { blur = { enabled = " + on.blur + " }, shadow = { enabled = " + on.shadow + " } } })"])
    }

    function toggle() {
        if (active) {
            const s = saved ?? { animations: true, blur: true, shadow: true, dnd: false }
            apply(s)
            Notifs.dnd = s.dnd
            active = false
            saved = null
            save()
        } else if (!read.running) {
            read.running = true
        }
    }

    // save the current look, then turn it off
    Process {
        id: read
        command: ["sh", "-c", Object.values(root.options).map(o => Theme.bin.hyprctl + " getoption " + o + " -j").join("; ")]
        stdout: StdioCollector {
            onStreamFinished: {
                const vals = {}
                for (const line of text.split("\n").filter(l => l.trim() !== "")) {
                    try {
                        const o = JSON.parse(line)
                        for (const k in root.options) if (root.options[k] === o.option) vals[k] = o.bool ?? true
                    } catch (e) {}
                }
                root.saved = { animations: vals.animations ?? true, blur: vals.blur ?? true,
                               shadow: vals.shadow ?? true, dnd: Notifs.dnd }
                root.apply({ animations: false, blur: false, shadow: false })
                Notifs.dnd = true
                root.active = true
                root.save()
            }
        }
    }

    // on after a restart or reload: reapply
    function reassert() {
        if (!active) return
        apply({ animations: false, blur: false, shadow: false })
        Notifs.dnd = true
    }
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "configreloaded") root.reassert()
        }
    }

    function save() {
        store.setText(JSON.stringify({ active, saved }))
    }

    FileView {
        id: store
        path: Quickshell.statePath("gamemode.json")
        atomicWrites: true
        printErrors: false
        onLoaded: {
            try {
                const d = JSON.parse(text())
                root.active = d.active ?? false
                root.saved = d.saved ?? null
            } catch (e) {}
            root.reassert()
        }
    }

    IpcHandler {
        target: "gamemode"
        function toggle(): void { root.toggle() }
        function isActive(): bool { return root.active }
    }
}
