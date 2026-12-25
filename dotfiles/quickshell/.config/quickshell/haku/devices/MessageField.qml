import QtQuick
import QtQuick.Controls
import qs.services

// One-line field for phone messages; Enter is accepted().
Rectangle {
    property alias text: input.text
    property alias placeholder: input.placeholderText
    property alias input: input
    signal accepted
    implicitHeight: 32
    radius: height / 2
    color: Theme.track
    border.width: input.activeFocus ? Theme.borderWidth : 0
    border.color: Theme.accent
    TextField {
        id: input
        anchors.fill: parent
        anchors.leftMargin: Theme.padMd
        anchors.rightMargin: Theme.padMd
        background: null
        color: Theme.foreground
        placeholderTextColor: Theme.muted
        font.family: Theme.font
        font.pointSize: Theme.popupFontSize - 1
        verticalAlignment: TextInput.AlignVCenter
        onAccepted: parent.accepted()
    }
}
