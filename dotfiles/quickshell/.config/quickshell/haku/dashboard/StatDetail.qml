import QtQuick
import QtQuick.Layouts
import qs.services
import qs.widgets

// A stat page (from its ring): the value, recent graph, details.
ColumnLayout {
    id: root

    spacing: Theme.gapMd

    // cpu, memory, gpu or temperature
    property string kind: "cpu"

    readonly property var spec: ({
        cpu: {
            icon: Icons.cpu, title: "Processor", reading: Stats.cpu + "%", color: Theme.red,
            values: Stats.cpuHistory, min: 0, max: 100, unit: "%",
            details: [
                { label: "Load (1, 5, 15 min)", value: Stats.load },
                { label: "Threads", value: String(Stats.cores) }
            ]
        },
        memory: {
            icon: Icons.memory, title: "Memory", reading: Stats.memory + "%", color: Theme.cyan,
            values: Stats.memHistory, min: 0, max: 100, unit: "%",
            details: [
                { label: "Used", value: Stats.memUsedGiB.toFixed(1) + " / " + Stats.memTotalGiB.toFixed(1) + " GiB" },
                { label: "Swap", value: Stats.swapTotalGiB > 0 ? Stats.swapUsedGiB.toFixed(1) + " / " + Stats.swapTotalGiB.toFixed(1) + " GiB" : "None" }
            ]
        },
        gpu: {
            icon: Icons.gpu, title: "Graphics", reading: Stats.gpu + "%", color: Theme.green,
            values: Stats.gpuHistory, min: 0, max: 100, unit: "%",
            details: [
                { label: "VRAM", value: Stats.vramUsedGiB.toFixed(1) + " / " + Stats.vramTotalGiB.toFixed(1) + " GiB" },
                { label: "VRAM used", value: Stats.vramTotalGiB > 0 ? Math.round(100 * Stats.vramUsedGiB / Stats.vramTotalGiB) + "%" : "0%" }
            ]
        },
        temperature: {
            icon: Icons.temperature, title: "Temperature", reading: Stats.temperature + "°", color: Theme.orange,
            values: Stats.tempHistory, min: 30, max: 100, unit: "°", details: []
        }
    })[kind] ?? {}

    readonly property string icon: spec.icon ?? ""
    readonly property string title: spec.title ?? ""
    readonly property string reading: spec.reading ?? ""
    readonly property color color: spec.color ?? Theme.accent
    readonly property var values: spec.values ?? []
    readonly property real min: spec.min ?? 0
    readonly property real max: spec.max ?? 100
    readonly property string unit: spec.unit ?? "%"
    readonly property var details: spec.details ?? []

    readonly property real average: values.length ? values.reduce((a, b) => a + b, 0) / values.length : 0
    readonly property real peak: values.length ? Math.max(...values) : 0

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
            color: Theme.alpha(root.color, 0.18)

            Text {
                anchors.centerIn: parent
                text: root.icon
                horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    Layout.preferredWidth: Theme.iconBox
                color: root.color
                font.family: Theme.font
                font.pointSize: Theme.iconMd
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            Text {
                text: root.title
                color: Theme.foreground
                font.family: Theme.font
                font.pointSize: Theme.popupFontSize + 2
                font.bold: true
            }
            Label {
                text: "Last " + Math.round(Stats.historyLength * Stats.interval / 60000) + " minutes"
            }
        }

        Text {
            text: root.reading
            color: root.color
            font.family: Theme.font
            font.pointSize: Theme.popupFontSize + 10
            font.bold: true
        }
    }

    Surface {
        Layout.fillWidth: true
        Layout.fillHeight: true
        padding: Theme.gapMd

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: Theme.gapSm

            ColumnLayout {
                Layout.fillHeight: true
                spacing: 0

                Label { text: root.max + root.unit }
                Item { Layout.fillHeight: true }
                Label { text: root.min + root.unit }
            }

            Graph {
                Layout.fillWidth: true
                Layout.fillHeight: true
                values: root.values
                min: root.min
                max: root.max
                length: Stats.historyLength
                color: root.color
            }
        }
    }

    GridLayout {
        Layout.fillWidth: true
        columns: 4
        rowSpacing: Theme.gapSm
        columnSpacing: Theme.gapSm

        Repeater {
            model: [
                { label: "Average", value: Math.round(root.average) + root.unit },
                { label: "Peak", value: Math.round(root.peak) + root.unit }
            ].concat(root.details)

            Surface {
                required property var modelData
                Layout.fillWidth: true
                spacing: Theme.gapXs

                Label { text: modelData.label }
                Text {
                    text: modelData.value
                    color: Theme.foreground
                    font.family: Theme.font
                    font.pointSize: Theme.popupFontSize + 1
                    font.bold: true
                }
            }
        }
    }
}
