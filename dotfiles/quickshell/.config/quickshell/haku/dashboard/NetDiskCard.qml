pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import qs.services
import qs.widgets

// Network speed with history, and disk usage.
Pane {
    id: root

    title: "Network and disks"
    titleIcon: Icons.ethernet

    property var disks: []

    Process {
        id: df
        command: ["sh", "-c", "df -P / /home 2>/dev/null | tail -n +2 | sort -u -k6,6"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.disks = text.trim().split("\n").filter(l => l !== "").map(l => {
                    const f = l.trim().split(/\s+/)
                    return { mount: f[5], used: Number(f[4].replace("%", "")), total: Number(f[1]) / 1048576 }
                })
            }
        }
    }
    Timer {
        interval: 60000
        running: root.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: df.running = true
    }

    function speed(kb) {
        return kb >= 1024 ? (kb / 1024).toFixed(1) + " MB/s" : Math.round(kb) + " KB/s"
    }

    RowLayout {
        Layout.fillWidth: true
        Text {
            Layout.fillWidth: true
            text: "↓ " + root.speed(Stats.netDown)
            color: Theme.blue
            font.family: Theme.font
            font.features: Theme.numeric
            font.pointSize: Theme.popupFontSize
        }
        Text {
            text: "↑ " + root.speed(Stats.netUp)
            color: Theme.orange
            font.family: Theme.font
            font.features: Theme.numeric
            font.pointSize: Theme.popupFontSize
        }
    }
    Graph {
        Layout.fillWidth: true
        Layout.preferredHeight: 56
        values: Stats.downHistory
        color: Theme.blue
        max: Math.max(16, Math.max(...Stats.downHistory))
        // network page
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: Panels.openDetail("network")
        }
    }

    Repeater {
        model: root.disks
        ColumnLayout {
            id: disk
            required property var modelData
            Layout.fillWidth: true
            Layout.topMargin: Theme.gapXs
            spacing: 3
            RowLayout {
                Layout.fillWidth: true
                Text {
                    Layout.fillWidth: true
                    text: disk.modelData.mount
                    color: Theme.foreground
                    font.family: Theme.font
                    font.pointSize: Theme.popupFontSize
                }
                Text {
                    text: disk.modelData.used + "% of " + Math.round(disk.modelData.total) + " GiB"
                    color: disk.modelData.used >= 90 ? Theme.red : Theme.subtext
                    font.family: Theme.font
                    font.features: Theme.numeric
                    font.pointSize: Theme.popupFontSize - 1
                }
            }
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 6
                radius: 3
                color: Theme.alpha(Theme.surface, 0.9)
                Rectangle {
                    width: parent.width * disk.modelData.used / 100
                    height: parent.height
                    radius: 3
                    color: disk.modelData.used >= 90 ? Theme.red : Theme.accent
                }
            }
        }
    }
}
