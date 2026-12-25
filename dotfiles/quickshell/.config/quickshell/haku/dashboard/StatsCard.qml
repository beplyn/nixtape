import QtQuick
import QtQuick.Layouts
import qs.services
import qs.widgets

// CPU, memory, GPU and temperature rings with small graphs; each opens its page.
Pane {
    id: root

    title: "System"
    titleIcon: Icons.performance

    component Ring: Item {
        id: ring
        property string panel
        property alias icon: gauge.icon
        property alias label: gauge.label
        property alias value: gauge.value
        property alias text: gauge.text
        property alias color: gauge.color
        Layout.fillWidth: true
        implicitWidth: gauge.implicitWidth
        implicitHeight: gauge.implicitHeight
        StatRing {
            id: gauge
            anchors.horizontalCenter: parent.horizontalCenter
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: Panels.openDetail(ring.panel)
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Theme.gapSm
        Ring {
            panel: "cpu"
            icon: Icons.cpu
            label: "CPU"
            value: Stats.cpu / 100
            text: Stats.cpu + "%"
            color: Theme.red
        }
        Ring {
            panel: "memory"
            icon: Icons.memory
            label: Stats.memUsedGiB.toFixed(1) + " GiB"
            value: Stats.memory / 100
            text: Stats.memory + "%"
            color: Theme.orange
        }
        Ring {
            panel: "gpu"
            icon: Icons.gpu
            label: "GPU"
            value: Stats.gpu / 100
            text: Stats.gpu + "%"
            color: Theme.yellow
        }
        Ring {
            panel: "temperature"
            icon: Icons.temperature
            label: "Temp"
            value: Stats.temperature / 100
            text: Stats.temperature + "°"
            color: Stats.temperature >= 85 ? Theme.red : Theme.green
        }
    }

    Repeater {
        model: [
            { kind: "cpu", name: "CPU", values: Stats.cpuHistory, color: Theme.red, min: 0, max: 100, now: Stats.cpu + "%" },
            { kind: "memory", name: "Memory", values: Stats.memHistory, color: Theme.orange, min: 0, max: 100,
              now: Stats.memUsedGiB.toFixed(1) + " / " + Stats.memTotalGiB.toFixed(0) + " GiB" },
            { kind: "gpu", name: "GPU", values: Stats.gpuHistory, color: Theme.yellow, min: 0, max: 100,
              now: "VRAM " + Stats.vramUsedGiB.toFixed(1) + " / " + Stats.vramTotalGiB.toFixed(0) + " GiB" },
            { kind: "temperature", name: "Temperature", values: Stats.tempHistory, color: Theme.green, min: 30, max: 100, now: Stats.temperature + "°" }
        ]
        Item {
            id: spark
            required property var modelData
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 44
            ColumnLayout {
                anchors.fill: parent
                spacing: 2
                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        Layout.fillWidth: true
                        text: spark.modelData.name
                        color: Theme.subtext
                        font.family: Theme.font
                        font.pointSize: Theme.popupFontSize - 2
                    }
                    Text {
                        text: spark.modelData.now
                        color: Theme.foreground
                        font.family: Theme.font
                        font.features: Theme.numeric
                        font.pointSize: Theme.popupFontSize - 2
                    }
                }
                Graph {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    implicitHeight: 30
                    values: spark.modelData.values
                    min: spark.modelData.min
                    max: spark.modelData.max
                    length: Stats.historyLength
                    color: spark.modelData.color
                }
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: Panels.openDetail(spark.modelData.kind)
            }
        }
    }
}
