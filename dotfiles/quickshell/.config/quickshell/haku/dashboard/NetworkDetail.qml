pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import qs.services
import qs.widgets

// Network page (from the network card): speed graphs both ways, and the link:
// addresses, gateway, DNS, traffic since boot. Nothing leaves the machine.
ColumnLayout {
    id: root

    spacing: Theme.gapMd

    // from `ip route get`: the route out, its interface and our address
    property var route: ({})
    property int linkSpeed: 0
    property string dns: ""
    property int signal: -1
    readonly property string dev: route.dev ?? ""
    readonly property bool wireless: dev.startsWith("wl")

    function speed(kb) {
        return kb >= 1024 ? (kb / 1024).toFixed(1) + " MB/s" : Math.round(kb) + " KB/s"
    }
    function bytes(b) {
        const g = b / 1073741824
        return g >= 1 ? g.toFixed(2) + " GB" : (b / 1048576).toFixed(0) + " MB"
    }
    function avg(list) {
        return list.length ? list.reduce((a, b) => a + b, 0) / list.length : 0
    }

    Process {
        id: routeProc
        // routing table lookup; 1.1.1.1 is only the question, nothing is sent
        command: ["ip", "-j", "route", "get", "1.1.1.1"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.route = JSON.parse(text)[0] ?? {} } catch (e) { root.route = {} }
                if (root.dev !== "") speedFile.path = "/sys/class/net/" + root.dev + "/speed"
            }
        }
    }
    FileView {
        id: speedFile
        printErrors: false
        onLoaded: root.linkSpeed = Number(text().trim()) || 0
    }
    FileView {
        id: resolv
        path: "/etc/resolv.conf"
        printErrors: false
        onLoaded: root.dns = text().split("\n").filter(l => l.startsWith("nameserver")).map(l => l.split(/\s+/)[1]).join(", ")
    }
    FileView {
        id: wireless
        path: "/proc/net/wireless"
        printErrors: false
        onLoaded: {
            const line = text().split("\n").find(l => l.trim().startsWith(root.dev + ":"))
            root.signal = line ? Math.round(Number(line.trim().split(/\s+/)[2])) : -1
        }
    }
    Timer {
        interval: 5000
        running: root.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!routeProc.running) routeProc.running = true
            resolv.reload()
            if (root.wireless) wireless.reload()
        }
    }

    component Label: Text {
        color: Theme.subtext
        font.family: Theme.font
        font.pointSize: Theme.popupFontSize - 1
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Theme.gapMd
        Rectangle {
            implicitWidth: 42
            implicitHeight: 42
            radius: Theme.innerRadius
            color: Theme.alpha(Theme.blue, 0.18)
            Text {
                anchors.centerIn: parent
                text: root.wireless ? Icons.wifi : Icons.ethernet
                color: Theme.blue
                font.family: Theme.font
                font.pointSize: Theme.iconMd
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            Text {
                text: root.dev === "" ? "Offline" : root.wireless ? "Wi-Fi" : "Ethernet"
                color: Theme.foreground
                font.family: Theme.font
                font.pointSize: Theme.popupFontSize + 2
                font.bold: true
            }
            Label {
                text: [root.dev, root.linkSpeed > 0 ? root.linkSpeed + " Mb/s" : "",
                    root.signal >= 0 ? "signal " + root.signal + "/70" : ""].filter(s => s).join(" · ")
            }
        }
        Text {
            text: "↓ " + root.speed(Stats.netDown)
            color: Theme.blue
            font.family: Theme.font
            font.features: Theme.numeric
            font.pointSize: Theme.popupFontSize + 6
            font.bold: true
        }
        Text {
            Layout.leftMargin: Theme.gapMd
            text: "↑ " + root.speed(Stats.netUp)
            color: Theme.orange
            font.family: Theme.font
            font.features: Theme.numeric
            font.pointSize: Theme.popupFontSize + 6
            font.bold: true
        }
    }

    Repeater {
        model: [
            { name: "Download", values: Stats.downHistory, color: Theme.blue },
            { name: "Upload", values: Stats.upHistory, color: Theme.orange }
        ]
        Surface {
            id: g
            required property var modelData
            readonly property real scaleMax: Math.max(16, ...modelData.values)
            Layout.fillWidth: true
            Layout.fillHeight: true
            padding: Theme.gapMd
            RowLayout {
                Layout.fillWidth: true
                Label {
                    Layout.fillWidth: true
                    text: g.modelData.name
                    color: Theme.foreground
                }
                Label { text: "average " + root.speed(root.avg(g.modelData.values)) + "   peak " + root.speed(Math.max(0, ...g.modelData.values)) }
            }
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: Theme.gapSm
                ColumnLayout {
                    Layout.fillHeight: true
                    spacing: 0
                    Label { text: root.speed(g.scaleMax) }
                    Item { Layout.fillHeight: true }
                    Label { text: "0" }
                }
                Graph {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    values: g.modelData.values
                    max: g.scaleMax
                    length: Stats.historyLength
                    color: g.modelData.color
                }
            }
        }
    }

    GridLayout {
        Layout.fillWidth: true
        columns: 6
        rowSpacing: Theme.gapSm
        columnSpacing: Theme.gapSm
        Repeater {
            model: [
                { label: "Address", value: root.route.prefsrc ?? "–" },
                { label: "Gateway", value: root.route.gateway ?? "–" },
                { label: "DNS", value: root.dns || "–" },
                { label: VPN.active ? "Public IP (VPN)" : "VPN", value: VPN.active ? (VPN.exit?.ip ?? "…") : "Off" },
                { label: "Received since boot", value: root.bytes(Stats.lastNet?.rx ?? 0) },
                { label: "Sent since boot", value: root.bytes(Stats.lastNet?.tx ?? 0) }
            ]
            Surface {
                required property var modelData
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                spacing: Theme.gapXs
                Label { text: modelData.label }
                Text {
                    Layout.fillWidth: true
                    text: modelData.value
                    elide: Text.ElideRight
                    color: Theme.foreground
                    font.family: Theme.font
                    font.features: Theme.numeric
                    font.pointSize: Theme.popupFontSize
                    font.bold: true
                }
            }
        }
    }
}
