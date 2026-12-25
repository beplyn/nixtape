pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth

// Bluetooth on or off as last left, saved in bluetooth.json. NixOS powers the adapter on
// whenever bluetoothd (re)starts (rebuilds do), so for a few seconds after it appears it's
// reset to the saved state; any other change (tile, blueman, bluetoothctl) gets saved.
Singleton {
    id: root

    property bool wanted: true
    property bool loaded: false
    readonly property var adapter: Bluetooth.defaultAdapter

    function set(on) {
        wanted = on
        if (adapter) adapter.enabled = on
        save()
    }
    function toggle() { set(!(adapter?.enabled ?? wanted)) }

    // fresh adapter: hold it to the saved state briefly
    onAdapterChanged: if (adapter) { grace.restart(); enforce() }
    function enforce() {
        if (loaded && adapter && adapter.enabled !== wanted) adapter.enabled = wanted
    }
    Timer { id: grace; interval: 6000 }
    Connections {
        target: root.adapter
        function onEnabledChanged() {
            if (!root.loaded) return
            if (grace.running) root.enforce()
            else if (root.adapter.enabled !== root.wanted) { root.wanted = root.adapter.enabled; root.save() }
        }
    }

    function save() {
        if (loaded) store.setText(JSON.stringify({ enabled: wanted }))
    }
    FileView {
        id: store
        path: Quickshell.statePath("bluetooth.json")
        atomicWrites: true
        printErrors: false
        onLoaded: {
            try {
                const d = JSON.parse(text())
                if (typeof d.enabled === "boolean") root.wanted = d.enabled
            } catch (e) {}
            root.loaded = true
            grace.restart()
            root.enforce()
        }
        // first run: keep the current state
        onLoadFailed: {
            root.wanted = root.adapter?.enabled ?? true
            root.loaded = true
            root.save()
        }
    }

    IpcHandler {
        target: "bluetooth"
        function toggle(): void { root.toggle() }
        function isOn(): bool { return root.adapter?.enabled ?? false }
    }
}
