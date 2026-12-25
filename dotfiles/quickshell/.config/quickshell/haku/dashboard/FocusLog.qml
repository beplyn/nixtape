pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services

// Today's finished pomodoros and timed minutes, and the last seven days as bars.
ColumnLayout {
    id: root

    spacing: Theme.gapSm

    SystemClock {
        id: clock
        precision: SystemClock.Hours
    }
    readonly property var week: {
        Timers.log
        const out = []
        for (let i = 6; i >= 0; i--) {
            const d = new Date(clock.date.getFullYear(), clock.date.getMonth(), clock.date.getDate() - i)
            out.push({ date: d, l: Timers.logged(d) })
        }
        return out
    }
    readonly property var today: week[6].l
    readonly property int most: Math.max(25, ...week.map(d => d.l.minutes))

    function span(m) {
        return m < 60 ? m + "m" : Math.floor(m / 60) + "h " + (m % 60) + "m"
    }

    RowLayout {
        Layout.fillWidth: true
        Text {
            Layout.fillWidth: true
            text: Icons.chart + "  THIS WEEK"
            color: Theme.muted
            font.family: Theme.font
            font.pointSize: Theme.popupFontSize - 2
            font.letterSpacing: 2
            font.bold: true
        }
        Text {
            text: root.span(root.today.minutes) + " today · " + root.today.pomodoros + " " + Icons.pomodoro + " · "
                + root.span(root.week.reduce((a, d) => a + d.l.minutes, 0)) + " week"
            color: Theme.subtext
            font.family: Theme.font
            font.features: Theme.numeric
            font.pointSize: Theme.popupFontSize - 2
        }
    }
    // a bar per day, today in the accent
    RowLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: 28
        spacing: Theme.gapSm
        Repeater {
            model: root.week
            ColumnLayout {
                id: day
                required property var modelData
                required property int index
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 3
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Rectangle {
                        anchors.bottom: parent.bottom
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Math.min(parent.width, 26)
                        height: Math.max(3, parent.height * day.modelData.l.minutes / root.most)
                        radius: 4
                        color: day.index === 6 ? Theme.accent : Theme.alpha(Theme.accent, day.modelData.l.minutes > 0 ? 0.45 : 0.15)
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
