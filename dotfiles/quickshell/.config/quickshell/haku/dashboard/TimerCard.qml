pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import qs.services
import qs.widgets

// Countdown (timer or pomodoro) as a ring with presets, and the stopwatch with laps.
ColumnLayout {
    id: root

    spacing: Theme.gapMd

    readonly property color tint: Timers.phase === "break" || Timers.phase === "long" ? Theme.green
        : Timers.phase === "focus" ? Theme.red : Theme.accent

    component Btn: Rectangle {
        id: btn
        property string text
        property bool accent: false
        signal clicked
        implicitWidth: label.implicitWidth + Theme.padMd * 2
        implicitHeight: 32
        radius: Theme.innerRadius
        color: area.containsMouse ? Theme.hover : accent ? Theme.alpha(Theme.accent, 0.18) : Theme.track
        border.width: accent ? Theme.borderWidth : 0
        border.color: Theme.accent
        Text {
            id: label
            anchors.centerIn: parent
            text: btn.text
            color: Theme.foreground
            font.family: Theme.font
            font.pointSize: Theme.popupFontSize
        }
        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: btn.clicked()
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Theme.gapMd

        Item {
            implicitWidth: 132
            implicitHeight: 132

            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: Theme.track
                    strokeWidth: 8
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    PathAngleArc { centerX: 66; centerY: 66; radiusX: 58; radiusY: 58; startAngle: -90; sweepAngle: 360 }
                }
                ShapePath {
                    strokeColor: root.tint
                    strokeWidth: 8
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    PathAngleArc {
                        centerX: 66; centerY: 66; radiusX: 58; radiusY: 58; startAngle: -90
                        sweepAngle: Timers.active ? 360 * (1 - Timers.progress) : 0
                    }
                }
            }
            Column {
                anchors.centerIn: parent
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Timers.active ? Timers.clock(Timers.remaining) : "--:--"
                    color: Timers.paused ? Theme.subtext : Theme.foreground
                    font.family: Theme.font
                    font.features: Theme.numeric
                    font.pointSize: Theme.popupFontSize + 8
                    font.bold: true
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: !Timers.active ? "No timer" : Timers.phaseName(Timers.phase) + (Timers.paused ? " · paused" : "")
                    color: root.tint
                    font.family: Theme.font
                    font.pointSize: Theme.popupFontSize - 1
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Theme.gapSm

            Text {
                text: Timers.pomodoro ? "Pomodoro · round " + (Timers.round + 1) : "Countdown"
                color: Theme.subtext
                font.family: Theme.font
                font.pointSize: Theme.popupFontSize - 1
            }
            // presets while idle, controls while running
            Flow {
                Layout.fillWidth: true
                spacing: Theme.gapXs
                visible: !Timers.active
                Repeater {
                    model: [1, 5, 10, 15, 30, 60]
                    Btn {
                        required property int modelData
                        text: modelData + "m"
                        onClicked: Timers.start(modelData)
                    }
                }
                Btn {
                    text: Icons.pomodoro + "  Pomodoro"
                    accent: true
                    onClicked: Timers.startPomodoro()
                }
            }
            Flow {
                Layout.fillWidth: true
                spacing: Theme.gapXs
                visible: Timers.active
                Btn {
                    text: Timers.paused ? Icons.play + "  Resume" : Icons.pause + "  Pause"
                    accent: true
                    onClicked: Timers.togglePause()
                }
                Btn {
                    text: "+1m"
                    onClicked: Timers.addMinutes(1)
                }
                Btn {
                    text: "+5m"
                    onClicked: Timers.addMinutes(5)
                }
                Btn {
                    visible: Timers.pomodoro
                    text: Icons.next + "  Skip"
                    onClicked: Timers.skip()
                }
                Btn {
                    text: Icons.stop + "  Stop"
                    onClicked: Timers.cancel()
                }
            }
        }
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 1
        color: Theme.track
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Theme.gapMd

        Text {
            text: Icons.stopwatch
            color: Timers.swRunning ? Theme.accent : Theme.subtext
            font.family: Theme.font
            font.pointSize: Theme.iconMd
        }
        Text {
            Layout.fillWidth: true
            text: {
                const ms = Timers.swElapsed
                return Timers.clock(ms) + "." + Math.floor(ms % 1000 / 100)
            }
            color: Timers.swActive ? Theme.foreground : Theme.subtext
            font.family: Theme.font
            font.features: Theme.numeric
            font.pointSize: Theme.popupFontSize + 4
            font.bold: true
        }
        Btn {
            text: Timers.swRunning ? Icons.pause : Icons.play
            accent: true
            onClicked: Timers.swToggle()
        }
        Btn {
            text: "Lap"
            visible: Timers.swRunning
            onClicked: Timers.swLap()
        }
        Btn {
            text: "Reset"
            visible: Timers.swActive && !Timers.swRunning
            onClicked: Timers.swReset()
        }
    }

    Flow {
        Layout.fillWidth: true
        spacing: Theme.gapSm
        visible: Timers.laps.length > 0
        Repeater {
            model: Timers.laps.slice(0, 8)
            Text {
                required property real modelData
                required property int index
                text: "#" + (Timers.laps.length - index) + "  " + Timers.clock(modelData)
                color: Theme.subtext
                font.family: Theme.font
                font.features: Theme.numeric
                font.pointSize: Theme.popupFontSize - 1
            }
        }
    }
}
