pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.services

// Todos: type and Enter adds, click the box to tick, the bin on hover removes.
ColumnLayout {
    id: root

    spacing: Theme.gapSm

    RowLayout {
        Layout.fillWidth: true
        Text {
            Layout.fillWidth: true
            text: Icons.check + "  TODO" + (Todos.open.length > 0 ? " · " + Todos.open.length : "")
            color: Theme.muted
            font.family: Theme.font
            font.pointSize: Theme.popupFontSize - 2
            font.letterSpacing: 2
            font.bold: true
        }
        Text {
            visible: Todos.done.length > 0
            text: "Clear done"
            color: clearArea.containsMouse ? Theme.accent : Theme.subtext
            font.family: Theme.font
            font.pointSize: Theme.popupFontSize - 2
            MouseArea {
                id: clearArea
                anchors.fill: parent
                anchors.margins: -4
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Todos.clearDone()
            }
        }
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 34
        radius: Theme.innerRadius
        color: Theme.track
        TextField {
            id: input
            anchors.fill: parent
            anchors.leftMargin: Theme.padSm
            anchors.rightMargin: Theme.padSm
            placeholderText: "Add a todo, Enter"
            placeholderTextColor: Theme.muted
            color: Theme.foreground
            font.family: Theme.font
            font.pointSize: Theme.popupFontSize
            background: null
            verticalAlignment: TextInput.AlignVCenter
            onAccepted: {
                Todos.add(text)
                text = ""
            }
        }
    }

    ListView {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: 120
        clip: true
        spacing: 2
        model: Todos.open.concat(Todos.done)
        boundsBehavior: Flickable.StopAtBounds

        delegate: Rectangle {
            id: item
            required property var modelData
            width: ListView.view.width
            height: 32
            radius: Theme.innerRadius
            color: rowArea.containsMouse ? Theme.hover : "transparent"

            MouseArea {
                id: rowArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Todos.toggle(item.modelData.id)
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Theme.gapXs
                anchors.rightMargin: Theme.gapXs
                spacing: Theme.gapSm

                Rectangle {
                    implicitWidth: 16
                    implicitHeight: 16
                    radius: 4
                    color: item.modelData.done ? Theme.accent : "transparent"
                    border.width: 2
                    border.color: item.modelData.done ? Theme.accent : Theme.subtext
                    Text {
                        anchors.centerIn: parent
                        visible: item.modelData.done
                        text: Icons.check
                        color: Theme.background
                        font.family: Theme.font
                        font.pointSize: Theme.popupFontSize - 3
                    }
                }
                Text {
                    Layout.fillWidth: true
                    text: item.modelData.text
                    elide: Text.ElideRight
                    color: item.modelData.done ? Theme.muted : Theme.foreground
                    font.family: Theme.font
                    font.pointSize: Theme.popupFontSize
                    font.strikeout: item.modelData.done
                }
                Text {
                    visible: rowArea.containsMouse
                    text: Icons.trash
                    color: binArea.containsMouse ? Theme.red : Theme.subtext
                    font.family: Theme.font
                    font.pointSize: Theme.popupFontSize
                    MouseArea {
                        id: binArea
                        anchors.fill: parent
                        anchors.margins: -4
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Todos.remove(item.modelData.id)
                    }
                }
            }
        }
    }

    Text {
        visible: Todos.items.length === 0
        text: "Nothing to do"
        color: Theme.muted
        font.family: Theme.font
        font.pointSize: Theme.popupFontSize
    }
}
