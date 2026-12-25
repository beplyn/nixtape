pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.services
import qs.widgets

// Quick notes: a chip per note, the chosen one in an editor; autosaves.
ColumnLayout {
    id: root

    spacing: Theme.gapSm
    property string current: Notes.notes[0]?.id ?? ""
    readonly property var note: Notes.notes.find(n => n.id === current) ?? null

    RowLayout {
        Layout.fillWidth: true
        spacing: Theme.gapXs

        Text {
            text: Icons.note + "  Notes"
            color: Theme.subtext
            font.family: Theme.font
            font.pointSize: Theme.popupFontSize - 1
        }
        Item { Layout.fillWidth: true }
        Text {
            text: Icons.plus
            color: addArea.containsMouse ? Theme.accent : Theme.subtext
            font.family: Theme.font
            font.pointSize: Theme.iconSm
            MouseArea {
                id: addArea
                anchors.fill: parent
                anchors.margins: -6
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    root.current = Notes.add("")
                    editor.forceActiveFocus()
                }
            }
        }
        Text {
            visible: root.note !== null
            text: Icons.trash
            color: delArea.containsMouse ? Theme.red : Theme.subtext
            font.family: Theme.font
            font.pointSize: Theme.iconSm
            MouseArea {
                id: delArea
                anchors.fill: parent
                anchors.margins: -6
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    Notes.remove(root.current)
                    root.current = Notes.notes[0]?.id ?? ""
                }
            }
        }
    }

    Flow {
        Layout.fillWidth: true
        spacing: Theme.gapXs
        visible: Notes.notes.length > 1
        Repeater {
            model: Notes.notes.slice(0, 10)
            Rectangle {
                id: chip
                required property var modelData
                readonly property bool on: modelData.id === root.current
                implicitWidth: Math.min(150, chipText.implicitWidth + Theme.padSm * 2)
                implicitHeight: 24
                radius: height / 2
                color: on ? Theme.alpha(Theme.accent, 0.2) : chipArea.containsMouse ? Theme.hover : Theme.track
                Text {
                    id: chipText
                    anchors.centerIn: parent
                    width: Math.min(implicitWidth, 150 - Theme.padSm * 2)
                    text: Notes.title(chip.modelData)
                    color: chip.on ? Theme.foreground : Theme.subtext
                    font.family: Theme.font
                    font.pointSize: Theme.popupFontSize - 1
                    elide: Text.ElideRight
                }
                MouseArea {
                    id: chipArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.current = chip.modelData.id
                }
            }
        }
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: 190
        radius: Theme.innerRadius
        color: Theme.track

        Text {
            anchors.centerIn: parent
            visible: root.note === null
            text: "No notes yet: + starts one"
            color: Theme.muted
            font.family: Theme.font
            font.pointSize: Theme.popupFontSize
        }

        ScrollView {
            anchors.fill: parent
            anchors.margins: Theme.padSm
            visible: root.note !== null

            TextArea {
                id: editor
                text: root.note?.text ?? ""
                placeholderText: "Write something…"
                placeholderTextColor: Theme.muted
                color: Theme.foreground
                selectionColor: Theme.alpha(Theme.accent, 0.4)
                font.family: Theme.font
                font.pointSize: Theme.popupFontSize
                wrapMode: TextEdit.Wrap
                background: null
                onTextChanged: if (activeFocus && root.note) Notes.set(root.current, text)
            }
        }
    }
}
