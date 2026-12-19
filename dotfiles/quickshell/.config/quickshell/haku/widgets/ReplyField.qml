import QtQuick
import qs.services

// A notification's inline reply (a chat app's "Reply"): type, Enter sends it through
// the notification, Esc lets go. Shown only when the sender asked for one.
Rectangle {
    id: root

    required property var notif
    readonly property alias typing: input.activeFocus
    readonly property bool hasText: input.text !== ""
    signal sent()

    visible: notif?.hasInlineReply ?? false
    implicitHeight: 28
    radius: Theme.innerRadius
    color: Theme.track
    border.width: input.activeFocus ? Theme.borderWidth : 0
    border.color: Theme.accent

    function focusInput() { input.forceActiveFocus() }

    TextInput {
        id: input
        anchors.fill: parent
        anchors.leftMargin: Theme.padSm
        anchors.rightMargin: Theme.padSm + sendGlyph.width
        verticalAlignment: TextInput.AlignVCenter
        color: Theme.foreground
        selectionColor: Theme.alpha(Theme.accent, 0.4)
        font.family: Theme.font
        font.pointSize: Theme.popupFontSize - 1
        clip: true
        onAccepted: {
            if (text.trim() === "" || !root.notif) return
            root.notif.sendInlineReply(text)
            text = ""
            root.sent()
        }
        Keys.onEscapePressed: event => {
            text = ""
            focus = false
            event.accepted = true
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: input.text === "" && !input.activeFocus
            text: root.notif?.inlineReplyPlaceholder || "Reply"
            color: Theme.muted
            font: input.font
        }
    }
    Text {
        id: sendGlyph
        anchors.right: parent.right
        anchors.rightMargin: Theme.padSm
        anchors.verticalCenter: parent.verticalCenter
        text: "↵"
        color: root.hasText ? Theme.accent : Theme.muted
        font.family: Theme.font
        font.pointSize: Theme.popupFontSize
    }
}
