pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland

// What the shell asks of Hyprland outside the overview, which talks to
// Quickshell.Hyprland itself (overview/Overview.qml).
Singleton {
    id: root

    // for surfaces that follow focus (Panels.focusedScreen)
    readonly property string focusedOutput: Hyprland.focusedMonitor?.name ?? ""

    // A workspace's windows. Not workspace.toplevels: Quickshell files windows by
    // workspace name, and hyprsplit names each monitor's 1-9 alike, so DP-2's
    // "1" (id 10) would get none and a phantom id 1 all of them. The ids in
    // Hyprland's client list are right (refreshed by the bar on window events).
    function windowsOn(ws) {
        if (!ws) return []
        return Hyprland.toplevels.values.filter(t => t.lastIpcObject?.workspace?.id === ws.id)
    }

    // A monitor's workspaces, by id: the ones with windows, and the shown one.
    // Not Hyprland.workspaces, for the same reason as windowsOn: those objects are
    // keyed by name, so DP-2's "3" and HDMI's "3" share one, with one's id and the
    // other's monitor. Each is { id, name, monitor }, the monitor for WorkspacePeek.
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

    // real workspace id; monitor.activeWorkspace is matched by name
    function activeWorkspaceId(monitor) {
        return monitor?.lastIpcObject?.activeWorkspace?.id ?? monitor?.activeWorkspace?.id ?? -1
    }

    // the active workspace's number on its monitor (hyprsplit's 1-9), 1 when unknown
    function activeWorkspaceNumber(monitor) {
        return parseInt(monitor?.lastIpcObject?.activeWorkspace?.name ?? monitor?.activeWorkspace?.name ?? "1") || 1
    }

    // client and monitor lists only refresh on request
    Component.onCompleted: {
        Hyprland.refreshToplevels()
        Hyprland.refreshMonitors()
    }
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            // activewindowv2: an app that sets its class after mapping is caught by
            // the next focus change; moveworkspacev2: its windows changed monitor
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
