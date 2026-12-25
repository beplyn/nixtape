import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.widgets

// Time, date and progress through the day.
Pane {
    id: root

    SystemClock {
        id: clock
        precision: SystemClock.Seconds
    }

    readonly property date now: clock.date
    readonly property real dayFraction: (now.getHours() * 3600 + now.getMinutes() * 60 + now.getSeconds()) / 86400

    function greeting(h) {
        return h < 5 ? "Good night" : h < 12 ? "Good morning" : h < 18 ? "Good afternoon" : "Good evening"
    }

    Text {
        text: root.greeting(root.now.getHours()) + ", " + (Quickshell.env("USER") ?? "")
        color: Theme.accent
        font.family: Theme.font
        font.pointSize: Theme.popupFontSize
    }
    RowLayout {
        spacing: Theme.gapXs
        Text {
            text: Qt.formatDateTime(root.now, "HH:mm")
            color: Theme.foreground
            font.family: Theme.font
            font.features: Theme.numeric
            font.pointSize: Theme.popupFontSize + 26
            font.bold: true
        }
        Text {
            Layout.alignment: Qt.AlignBottom
            Layout.bottomMargin: 10
            text: Qt.formatDateTime(root.now, "ss")
            color: Theme.subtext
            font.family: Theme.font
            font.features: Theme.numeric
            font.pointSize: Theme.popupFontSize + 4
        }
    }
    Text {
        text: Qt.formatDateTime(root.now, "dddd, d MMMM yyyy")
        color: Theme.subtext
        font.family: Theme.font
        font.pointSize: Theme.popupFontSize
    }

    component Progress: ColumnLayout {
        property string label
        property real fraction: 0
        property color fill: Theme.accent
        Layout.fillWidth: true
        Layout.topMargin: Theme.gapXs
        spacing: 4
        RowLayout {
            Layout.fillWidth: true
            Text {
                Layout.fillWidth: true
                text: label
                color: Theme.subtext
                font.family: Theme.font
                font.pointSize: Theme.popupFontSize - 1
            }
            Text {
                text: (fraction * 100).toFixed(1) + "%"
                color: fill
                font.family: Theme.font
                font.features: Theme.numeric
                font.pointSize: Theme.popupFontSize - 1
            }
        }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 5
            radius: 3
            color: Theme.alpha(Theme.surface, 0.9)
            Rectangle {
                width: parent.width * Math.min(1, Math.max(0, fraction))
                height: parent.height
                radius: 3
                color: fill
            }
        }
    }

    Progress {
        label: "Day"
        fraction: root.dayFraction
        fill: Theme.yellow
    }
}
