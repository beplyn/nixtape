pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The wg0 NetworkManager profile (services/wireguard.nix), toggled from the control
// centre; hidden without the profile.
Singleton {
    id: root

    readonly property string profile: "wg0"
    property bool available: false
    property bool active: false
    // wg0's address, and the public IP and location through the tunnel
    property string address: ""
    property var exit: null

    Component.onCompleted: query.running = true

    onActiveChanged: {
        if (active) infoSoon.restart()
        else {
            address = ""
            exit = null
        }
    }

    function toggle() {
        if (!available) return
        Quickshell.execDetached([Theme.bin.nmcli, "connection", active ? "down" : "up", profile])
        active = !active
        recheck.restart()
    }

    // lines like `wg0:wireguard:activated`
    Process {
        id: query
        command: [Theme.bin.nmcli, "-t", "-f", "NAME,TYPE,STATE", "connection", "show"]
        stdout: StdioCollector {
            onStreamFinished: {
                const row = text.split("\n")
                    .map(l => l.split(":"))
                    .find(f => f[0] === root.profile && f[1] === "wireguard")
                root.available = row !== undefined
                root.active = row !== undefined && row[2] === "activated"
            }
        }
    }

    // NetworkManager settles a moment after up/down
    Timer {
        id: recheck
        interval: 2000
        onTriggered: query.running = true
    }

    Process {
        id: local
        command: [Theme.bin.nmcli, "-g", "IP4.ADDRESS", "connection", "show", root.profile]
        stdout: StdioCollector {
            onStreamFinished: root.address = text.trim()
        }
    }

    // ipinfo.io sees the tunnel's exit address
    Process {
        id: geo
        command: [Theme.bin.curl, "-fsS", "--max-time", "8", "https://ipinfo.io/json"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.exit = JSON.parse(text)
                } catch (e) {
                    root.exit = null
                }
            }
        }
    }

    // the exit address takes a moment to become the VPN's
    Timer {
        id: infoSoon
        interval: 3000
        onTriggered: {
            local.running = true
            geo.running = true
        }
    }

    Timer {
        interval: 120000
        repeat: true
        running: root.active
        onTriggered: geo.running = true
    }

    Timer {
        interval: 10000
        repeat: true
        running: true
        onTriggered: query.running = true
    }

    IpcHandler {
        target: "vpn"
        function toggle(): void { root.toggle() }
        function status(): string { return root.active ? "on" : "off" }
    }
}
