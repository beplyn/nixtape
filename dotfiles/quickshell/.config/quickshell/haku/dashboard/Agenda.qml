import QtQuick
import QtQuick.Layouts
import qs.services
import qs.widgets

// the picked day's events: click edits, + adds
ColumnLayout {
    id: root

    required property date day
    // back to the list whenever this goes false (dashboard closing)
    property bool active: true

    // undefined: list; null: new event; a row: editing it
    property var editing: undefined
    readonly property bool isEditing: editing !== undefined
    readonly property var events: Events.on(day)

    function close() {
        editing = undefined
    }

    onDayChanged: close()
    onActiveChanged: if (!active) close()

    spacing: Theme.gapSm

    RowLayout {
        Layout.fillWidth: true
        spacing: Theme.padXs

        Text {
            Layout.fillWidth: true
            text: Events.key(root.day) === Events.key(Events.today) ? "Today" : Qt.formatDate(root.day, "dddd d MMMM")
            color: Theme.foreground
            font.family: Theme.font
            font.pointSize: Theme.popupFontSize + 1
            font.bold: true
            elide: Text.ElideRight
        }
        IconButton {
            size: 28
            icon: Icons.plus
            tint: Theme.green
            filled: root.editing === null
            onClicked: root.editing = root.editing === null ? undefined : null
        }
    }

    Text {
        Layout.fillWidth: true
        visible: Events.error !== "" && !root.isEditing
        text: Events.error
        color: Theme.red
        wrapMode: Text.Wrap
        font.family: Theme.font
        font.pointSize: Theme.popupFontSize - 1
    }

    EventEditor {
        Layout.fillWidth: true
        visible: root.isEditing
        day: root.day
        event: root.editing ?? null
        open: root.isEditing
        onClosed: root.close()
    }

    Text {
        visible: !root.isEditing && root.events.length === 0
        text: Events.loaded ? "Nothing planned" : "Loading…"
        color: Theme.muted
        font.family: Theme.font
        font.pointSize: Theme.popupFontSize
    }

    ListView {
        id: list
        Layout.fillWidth: true
        visible: !root.isEditing && root.events.length > 0
        implicitHeight: Math.min(contentHeight, 220)
        clip: true
        spacing: Theme.gapXs
        boundsBehavior: Flickable.StopAtBounds
        model: root.events

        delegate: Rectangle {
            id: row
            required property var modelData
            readonly property var e: modelData
            readonly property bool past: Events.state(e) === "past" || Events.state(e) === "cancelled"

            width: list.width
            implicitHeight: line.implicitHeight + 10
            radius: Theme.innerRadius
            color: hover.hovered ? Theme.alpha(Theme.foreground, 0.08) : "transparent"

            Behavior on color {
                ColorAnimation { duration: Theme.fast }
            }

            RowLayout {
                id: line
                anchors.fill: parent
                anchors.leftMargin: Theme.padXs
                anchors.rightMargin: Theme.padXs
                spacing: Theme.gapSm

                Rectangle {
                    Layout.preferredWidth: 3
                    Layout.fillHeight: true
                    Layout.topMargin: Theme.gapXs
                    Layout.bottomMargin: Theme.gapXs
                    radius: Theme.radiusSm
                    color: Events.color(row.e)
                }
                Text {
                    Layout.preferredWidth: 54
                    text: row.e.all_day ? "all day" : Qt.formatTime(new Date(row.e.start_ts * 1000), "HH:mm")
                    color: Theme.subtext
                    font.family: Theme.font
                    font.features: Theme.numeric
                    font.pointSize: Theme.popupFontSize - 1
                }
                Text {
                    Layout.fillWidth: true
                    text: row.e.title
                    color: row.past ? Theme.muted : Theme.foreground
                    font.family: Theme.font
                    font.pointSize: Theme.popupFontSize
                    font.strikeout: row.e.status === "cancelled"
                    elide: Text.ElideRight
                }
                Text {
                    visible: row.e.recurring
                    text: Icons.repeat
                    horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        Layout.preferredWidth: Theme.iconBox
                    color: Theme.blue
                    font.family: Theme.font
                    font.pointSize: Theme.iconSm
                }
                Text {
                    visible: (row.e.category ?? "") !== ""
                    text: row.e.category ?? ""
                    color: Theme.blue
                    font.family: Theme.font
                    font.pointSize: Theme.popupFontSize - 2
                }
            }

            HoverHandler {
                id: hover
                cursorShape: Qt.PointingHandCursor
            }
            TapHandler {
                onTapped: root.editing = row.e
            }
        }
    }

    readonly property var upcoming: {
        Events.events
        const out = []
        for (let i = 1; i <= 21; i++) {
            const d = Events.addDays(root.day, i)
            for (const e of Events.on(d)) {
                if (e.status === "cancelled") continue
                out.push({ e: e, day: i === 1 ? "Tomorrow" : Qt.formatDate(d, "dddd d MMMM") })
            }
        }
        return out
    }

    Text {
        visible: !root.isEditing
        Layout.topMargin: Theme.gapMd
        text: "Coming up"
        color: Theme.foreground
        font.family: Theme.font
        font.pointSize: Theme.popupFontSize + 1
        font.bold: true
    }
    Text {
        visible: !root.isEditing && root.upcoming.length === 0
        text: "Nothing in the next three weeks"
        color: Theme.muted
        font.family: Theme.font
        font.pointSize: Theme.popupFontSize
    }
    ListView {
        Layout.fillWidth: true
        Layout.fillHeight: true
        visible: !root.isEditing && root.upcoming.length > 0
        clip: true
        spacing: 2
        boundsBehavior: Flickable.StopAtBounds
        model: root.upcoming
        section.property: "day"
        section.delegate: Text {
            required property string section
            topPadding: Theme.gapSm
            bottomPadding: 2
            text: section
            color: Theme.subtext
            font.family: Theme.font
            font.pointSize: Theme.popupFontSize - 2
            font.bold: true
        }
        delegate: Rectangle {
            id: up
            required property var modelData
            width: ListView.view.width
            implicitHeight: upLine.implicitHeight + 8
            radius: Theme.innerRadius
            color: upHover.hovered ? Theme.alpha(Theme.foreground, 0.08) : "transparent"
            RowLayout {
                id: upLine
                anchors.fill: parent
                anchors.leftMargin: Theme.padXs
                anchors.rightMargin: Theme.padXs
                spacing: Theme.gapSm
                Rectangle {
                    Layout.preferredWidth: 3
                    Layout.fillHeight: true
                    Layout.topMargin: Theme.gapXs
                    Layout.bottomMargin: Theme.gapXs
                    radius: Theme.radiusSm
                    color: Events.color(up.modelData.e)
                }
                Text {
                    Layout.preferredWidth: 54
                    text: up.modelData.e.all_day ? "all day" : Qt.formatTime(new Date(up.modelData.e.start_ts * 1000), "HH:mm")
                    color: Theme.subtext
                    font.family: Theme.font
                    font.features: Theme.numeric
                    font.pointSize: Theme.popupFontSize - 1
                }
                Text {
                    Layout.fillWidth: true
                    text: up.modelData.e.title
                    color: Theme.foreground
                    font.family: Theme.font
                    font.pointSize: Theme.popupFontSize
                    elide: Text.ElideRight
                }
            }
            HoverHandler {
                id: upHover
                cursorShape: Qt.PointingHandCursor
            }
            // click opens it on its day
            TapHandler {
                onTapped: root.jumpTo(new Date(up.modelData.e.start_ts * 1000))
            }
        }
    }
    // nothing coming: the rest stays at the top
    Item {
        visible: root.upcoming.length === 0 || root.isEditing
        Layout.fillHeight: true
    }
    // the day is picked in the calendar beside
    signal jumpTo(date day)
}
