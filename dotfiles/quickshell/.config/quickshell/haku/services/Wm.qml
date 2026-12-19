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

    // real workspace id; monitor.activeWorkspace is matched by name
    function activeWorkspaceId(monitor) {
        return monitor?.lastIpcObject?.activeWorkspace?.id ?? monitor?.activeWorkspace?.id ?? -1
    }

    // client and monitor lists only refresh on request
    Component.onCompleted: {
        Hyprland.refreshToplevels()
        Hyprland.refreshMonitors()
    }
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (["fullscreen", "workspacev2", "openwindow", "closewindow", "movewindowv2", "changefloatingmode"].includes(event.name))
                Hyprland.refreshToplevels()
            if (["workspacev2", "focusedmonv2", "moveworkspacev2", "monitoraddedv2", "monitorremovedv2"].includes(event.name))
                Hyprland.refreshMonitors()
        }
    }

    function quit() {
        Hyprland.dispatch("hl.dsp.exit()")
    }
}
