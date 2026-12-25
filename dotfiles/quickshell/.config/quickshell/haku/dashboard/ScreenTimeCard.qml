pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import qs.services

// Today's screen time by app, and the last seven days.
Pane {
    id: root

    title: "Screen time"
    titleIcon: Icons.monitor

    readonly property int maxDay: Math.max(1, ...ScreenTime.week.map(d => d.total))

    RowLayout {
        Layout.fillWidth: true
        Text {
            text: ScreenTime.span(ScreenTime.todayTotal)
            color: Theme.foreground
            font.family: Theme.font
            font.features: Theme.numeric
            font.pointSize: Theme.popupFontSize + 8
            font.bold: true
        }
        Text {
            Layout.alignment: Qt.AlignBottom
            Layout.bottomMargin: 4
            text: "today"
            color: Theme.subtext
            font.family: Theme.font
            font.pointSize: Theme.popupFontSize - 1
        }
    }

    Repeater {
        model: ScreenTime.todayTop.slice(0, 6)
        RowLayout {
            id: app
            required property var modelData
            Layout.fillWidth: true
            spacing: Theme.gapSm
            IconImage {
                implicitSize: 16
                source: ScreenTime.icon(app.modelData.app)
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        Layout.fillWidth: true
                        text: ScreenTime.name(app.modelData.app)
                        elide: Text.ElideRight
                        color: Theme.foreground
                        font.family: Theme.font
                        font.pointSize: Theme.popupFontSize - 1
                    }
                    Text {
                        text: ScreenTime.span(app.modelData.seconds)
                        color: Theme.subtext
                        font.family: Theme.font
                        font.features: Theme.numeric
                        font.pointSize: Theme.popupFontSize - 1
                    }
                }
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 4
                    radius: 2
                    color: Theme.track
                    Rectangle {
                        width: parent.width * app.modelData.seconds / Math.max(1, ScreenTime.todayTop[0]?.seconds ?? 1)
                        height: parent.height
                        radius: 2
                        color: Theme.accent
                    }
                }
            }
        }
    }

    Text {
        visible: ScreenTime.todayTop.length === 0
        text: "Counting from now on"
        color: Theme.muted
        font.family: Theme.font
        font.pointSize: Theme.popupFontSize
    }
    Text {
        Layout.topMargin: Theme.gapSm
        text: "Last 7 days · " + ScreenTime.span(ScreenTime.week.reduce((a, d) => a + d.total, 0))
        color: Theme.muted
        font.family: Theme.font
        font.pointSize: Theme.popupFontSize - 2
    }
    RowLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: 50
        spacing: Theme.gapSm
        Repeater {
            model: ScreenTime.week
            ColumnLayout {
                id: day
                required property var modelData
                required property int index
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 2
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: day.modelData.total > 0 ? ScreenTime.span(day.modelData.total).replace(/ \d+m$/, "") : ""
                    color: Theme.subtext
                    font.family: Theme.font
                    font.features: Theme.numeric
                    font.pointSize: Theme.popupFontSize - 3
                }
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Rectangle {
                        anchors.bottom: parent.bottom
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Math.min(parent.width, 22)
                        height: Math.max(3, parent.height * day.modelData.total / root.maxDay)
                        radius: 4
                        color: day.index === 6 ? Theme.accent : Theme.alpha(Theme.accent, 0.35)
                    }
                }
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: Qt.formatDate(day.modelData.date, "ddd").slice(0, 2)
                    color: day.index === 6 ? Theme.foreground : Theme.muted
                    font.family: Theme.font
                    font.pointSize: Theme.popupFontSize - 3
                }
            }
        }
    }
}
