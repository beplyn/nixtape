pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// stay awake: a logind idle inhibitor, so hypridle never locks or blanks
Singleton {
    id: root

    property bool active: false

    function toggle() {
        active = !active
    }

    Process {
        running: root.active
        command: [Theme.bin.systemdInhibit, "--what=idle", "--who=Quickshell", "--why=Stay awake", "--mode=block", Theme.bin.sleep, "infinity"]
        // the lock vanished on its own (killed): show it
        onExited: root.active = false
    }

    IpcHandler {
        target: "awake"
        function toggle(): void { root.toggle() }
        function status(): string { return root.active ? "on" : "off" }
    }
}
