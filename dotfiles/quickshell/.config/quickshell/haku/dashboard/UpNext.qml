pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.widgets

// Today's remaining events and the next few, with time until each (click for the
// Calendar tab); then open todos, ticked with a click.
Pane {
    id: root

    title: "Up next"
    titleIcon: Icons.today

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    readonly property var upcoming: {
        clock.date
        const t = Date.now()
        return Events.events
            .filter(e => e.status !== "cancelled" && (e.all_day ? e.end_ts * 1000 > t : e.end_ts * 1000 > t))
            .sort((a, b) => a.start_ts - b.start_ts)
            .slice(0, Todos.open.length > 0 ? 4 : 7)
    }

    function until(e) {
        const ms = e.start_ts * 1000 - Date.now()
        if (ms <= 0) return e.all_day ? "today" : "now"
        const m = Math.round(ms / 60000)
        if (m < 60) return "in " + m + "m"
        const h = Math.round(m / 60)
        if (h < 24) return "in " + h + "h"
        return Qt.formatDate(new Date(e.start_ts * 1000), "ddd d")
    }

    Repeater {
        model: root.upcoming
        Item {
            id: ev
            required property var modelData
            Layout.fillWidth: true
            implicitHeight: evRow.implicitHeight
        RowLayout {
            id: evRow
            anchors.left: parent.left
            anchors.right: parent.right
            spacing: Theme.gapSm
            Rectangle {
                implicitWidth: 3
                implicitHeight: 28
                radius: 2
                color: Theme.accent
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                Text {
                    Layout.fillWidth: true
                    text: ev.modelData.title
                    elide: Text.ElideRight
                    color: Theme.foreground
                    font.family: Theme.font
                    font.pointSize: Theme.popupFontSize
                }
                Text {
                    text: ev.modelData.all_day ? "all day" : Qt.formatTime(new Date(ev.modelData.start_ts * 1000), "HH:mm")
                        + " – " + Qt.formatTime(new Date(ev.modelData.end_ts * 1000), "HH:mm")
                    color: Theme.subtext
                    font.family: Theme.font
                    font.features: Theme.numeric
                    font.pointSize: Theme.popupFontSize - 2
                }
            }
            Text {
                text: root.until(ev.modelData)
                color: Theme.accent
                font.family: Theme.font
                font.pointSize: Theme.popupFontSize - 1
            }
        }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: Panels.dashboardMode = 1
            }
        }
    }
    Text {
        visible: root.upcoming.length === 0
        text: "Nothing coming up"
        color: Theme.muted
        font.family: Theme.font
        font.pointSize: Theme.popupFontSize
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: Theme.gapSm
        Text {
            Layout.fillWidth: true
            text: Icons.check + "  TO DO" + (Todos.open.length > 0 ? " · " + Todos.open.length : "")
            color: Theme.muted
            font.family: Theme.font
            font.pointSize: Theme.popupFontSize - 2
            font.letterSpacing: 2
            font.bold: true
        }
        Text {
            text: "All"
            color: allArea.containsMouse ? Theme.accent : Theme.subtext
            font.family: Theme.font
            font.pointSize: Theme.popupFontSize - 2
            MouseArea {
                id: allArea
                anchors.fill: parent
                anchors.margins: -4
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Panels.dashboardMode = 2
            }
        }
    }
    Repeater {
        model: Todos.open.slice(0, 6)
        Item {
            id: todo
            required property var modelData
            Layout.fillWidth: true
            implicitHeight: 26
            RowLayout {
                anchors.fill: parent
                spacing: Theme.gapSm
                Rectangle {
                    implicitWidth: 14
                    implicitHeight: 14
                    radius: 4
                    color: todoArea.containsMouse ? Theme.alpha(Theme.accent, 0.3) : "transparent"
                    border.width: 2
                    border.color: todoArea.containsMouse ? Theme.accent : Theme.subtext
                }
                Text {
                    Layout.fillWidth: true
                    text: todo.modelData.text
                    elide: Text.ElideRight
                    color: Theme.foreground
                    font.family: Theme.font
                    font.pointSize: Theme.popupFontSize - 1
                }
            }
            MouseArea {
                id: todoArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Todos.toggle(todo.modelData.id)
            }
        }
    }
    // add one right here
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 30
        radius: Theme.innerRadius
        color: Theme.track
        TextInput {
            id: quickTodo
            anchors.fill: parent
            anchors.leftMargin: Theme.padSm
            anchors.rightMargin: Theme.padSm
            verticalAlignment: TextInput.AlignVCenter
            color: Theme.foreground
            font.family: Theme.font
            font.pointSize: Theme.popupFontSize - 1
            clip: true
            onAccepted: {
                Todos.add(text)
                text = ""
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: quickTodo.text === "" && !quickTodo.activeFocus
                text: "Add a todo"
                color: Theme.muted
                font: quickTodo.font
            }
        }
    }

    // rows stay at the top of a taller card
    Item {
        Layout.fillHeight: true
    }
}
