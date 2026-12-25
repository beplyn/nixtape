pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland

// Hyprland queries outside the overview (which uses Quickshell.Hyprland itself).
Singleton {
    id: root

    // for focus-following surfaces (Panels.focusedScreen)
    readonly property string focusedOutput: Hyprland.focusedMonitor?.name ?? ""

    // Not workspace.toplevels: Quickshell files windows by workspace name and hyprsplit
    // repeats 1-9 per monitor, so DP-2's "1" (id 10) gets none. The client list's ids
    // are right (refreshed by the bar on window events).
    function windowsOn(ws) {
        if (!ws) return []
        return Hyprland.toplevels.values.filter(t => t.lastIpcObject?.workspace?.id === ws.id)
    }

    // a monitor's workspaces by id (with windows, plus the shown one). Not
    // Hyprland.workspaces: keyed by name, shared across monitors. { id, name, monitor }
    function workspacesOn(monitor) {
        if (!monitor) return []
        const byId = new Map()
        for (const t of Hyprland.toplevels.values) {
            const ipc = t.lastIpcObject
            const ws = ipc?.workspace
            if (ws?.id > 0 && ipc.monitor === monitor.id && !byId.has(ws.id))
                byId.set(ws.id, { id: ws.id, name: ws.name ?? String(ws.id), monitor: monitor })
        }
        const active = monitor.lastIpcObject?.activeWorkspace
        if (active?.id > 0 && !byId.has(active.id))
            byId.set(active.id, { id: active.id, name: active.name ?? String(active.id), monitor: monitor })
        return [...byId.values()].sort((a, b) => a.id - b.id)
    }

    // real id; monitor.activeWorkspace matches by name
    function activeWorkspaceId(monitor) {
        return monitor?.lastIpcObject?.activeWorkspace?.id ?? monitor?.activeWorkspace?.id ?? -1
    }

    // active workspace's number on its monitor (1-9), 1 when unknown
    function activeWorkspaceNumber(monitor) {
        return parseInt(monitor?.lastIpcObject?.activeWorkspace?.name ?? monitor?.activeWorkspace?.name ?? "1") || 1
    }

    // client and monitor lists refresh only on request
    Component.onCompleted: {
        Hyprland.refreshToplevels()
        Hyprland.refreshMonitors()
    }
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            // activewindowv2: catches apps that set their class after mapping; moveworkspacev2:
            // windows changed monitor
            if (["fullscreen", "workspacev2", "openwindow", "closewindow", "movewindowv2", "changefloatingmode", "activewindowv2", "moveworkspacev2"].includes(event.name))
                Hyprland.refreshToplevels()
            if (["workspacev2", "focusedmonv2", "moveworkspacev2", "monitoraddedv2", "monitorremovedv2"].includes(event.name))
                Hyprland.refreshMonitors()
        }
    }

    function quit() {
        Hyprland.dispatch("hl.dsp.exit()")
    }
}
