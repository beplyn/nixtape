pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.services
import qs.widgets

// Super+a (or "?" in the launcher): chat with local Ollama. Enter sends, Shift+Enter
// newline; click the model name to switch.
Panel {
    id: root

    name: "ai"
    align: Qt.AlignRight
    exclusiveKeys: true
    cardWidth: 560
    fixedHeight: 700
    spacing: Theme.gapSm

    onOpenChanged: {
        if (open) {
            Ai.refresh()
            Qt.callLater(() => input.forceActiveFocus())
        } else if (Ai.messages.length > 0) {
            // free the GPU for the desktop
            Ai.unload()
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Theme.gapSm

        Text {
            text: "󰚩"
            color: Theme.accent
            font.family: Theme.font
            font.pointSize: Theme.iconMd
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            Text {
                text: "Ask"
                color: Theme.foreground
                font.family: Theme.font
                font.pointSize: Theme.popupFontSize + 2
                font.bold: true
            }
            Text {
                text: !Ai.reachable ? "Ollama isn't answering on :11434" : "local · " + (Ai.model || "no model")
                    + (Ai.models.length > 1 ? "  ·  click to switch" : "")
                color: Ai.reachable ? Theme.subtext : Theme.red
                font.family: Theme.font
                font.pointSize: Theme.popupFontSize - 2
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Ai.models.length > 1 ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: Ai.cycleModel()
                }
            }
        }
        IconButton {
            visible: Ai.busy
            icon: Icons.stop
            tint: Theme.red
            onClicked: Ai.stop()
        }
        IconButton {
            visible: Ai.messages.length > 0
            icon: Icons.clearAll
            onClicked: Ai.clear()
        }
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: true
        radius: Theme.innerRadius + 4
        color: Theme.alpha(Theme.surface, 0.3)

        Text {
            anchors.centerIn: parent
            visible: Ai.messages.length === 0
            width: parent.width - 60
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: "Ask anything. It runs on this machine, nothing is sent anywhere."
            color: Theme.muted
            font.family: Theme.font
            font.pointSize: Theme.popupFontSize
        }

        ListView {
            id: list
            anchors.fill: parent
            anchors.margins: Theme.padSm
            clip: true
            spacing: Theme.gapSm
            model: Ai.messages
            boundsBehavior: Flickable.StopAtBounds
            onCountChanged: Qt.callLater(() => list.positionViewAtEnd())
            onContentHeightChanged: if (atYEnd || Ai.busy) Qt.callLater(() => list.positionViewAtEnd())

            delegate: Item {
                id: msg
                required property var modelData
                required property int index
                readonly property bool mine: modelData.role === "user"
                width: ListView.view.width
                height: bubble.height

                Rectangle {
                    id: bubble
                    anchors.right: msg.mine ? parent.right : undefined
                    anchors.left: msg.mine ? undefined : parent.left
                    width: Math.min(parent.width * (msg.mine ? 0.8 : 1), body.implicitWidth + Theme.padMd * 2)
                    height: body.implicitHeight + Theme.padSm * 2
                    radius: Theme.innerRadius + 2
                    color: msg.mine ? Theme.alpha(Theme.accent, 0.2) : "transparent"

                    TextEdit {
                        id: body
                        x: Theme.padMd
                        y: Theme.padSm
                        width: Math.min(implicitWidth, msg.width * (msg.mine ? 0.8 : 1) - Theme.padMd * 2)
                        readOnly: true
                        selectByMouse: true
                        wrapMode: TextEdit.Wrap
                        textFormat: msg.mine ? TextEdit.PlainText : TextEdit.MarkdownText
                        text: msg.modelData.content || (Ai.busy && msg.index === Ai.messages.length - 1 ? "…" : "")
                        color: Theme.foreground
                        selectionColor: Theme.alpha(Theme.accent, 0.4)
                        font.family: Theme.font
                        font.pointSize: Theme.popupFontSize
                    }
                }
            }
        }
    }

    Text {
        visible: Ai.error !== ""
        Layout.fillWidth: true
        text: Ai.error
        color: Theme.red
        wrapMode: Text.WordWrap
        font.family: Theme.font
        font.pointSize: Theme.popupFontSize - 1
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: Math.min(140, input.implicitHeight + Theme.padSm * 2)
        radius: Theme.innerRadius + 2
        color: Theme.track
        border.width: input.activeFocus ? Theme.borderWidth : 0
        border.color: Theme.accent

        ScrollView {
            anchors.fill: parent
            anchors.margins: Theme.padSm
            TextArea {
                id: input
                placeholderText: Ai.busy ? "Answering…" : "Ask, Enter to send, Shift+Enter for a new line"
                placeholderTextColor: Theme.muted
                color: Theme.foreground
                selectionColor: Theme.alpha(Theme.accent, 0.4)
                font.family: Theme.font
                font.pointSize: Theme.popupFontSize
                wrapMode: TextEdit.Wrap
                background: null
                Keys.onPressed: event => {
                    if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && !(event.modifiers & Qt.ShiftModifier)) {
                        Ai.send(text)
                        if (!Ai.busy || Ai.messages.length > 0) text = ""
                        event.accepted = true
                    } else if (event.key === Qt.Key_Escape) {
                        Panels.close()
                        event.accepted = true
                    }
                }
            }
        }
    }
}
