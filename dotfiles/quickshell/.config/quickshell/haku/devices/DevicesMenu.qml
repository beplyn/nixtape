pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.services
import qs.widgets

// Gadgets with batteries, from their bar pill (only while connected): Bluetooth ones
// that report charge, and KDE Connect phones with their actions and texts (latest per
// conversation, click to answer, or a new one to a number).
Panel {
    id: root

    name: "devices"
    align: Qt.AlignRight
    cardWidth: 420
    // message fields need the keyboard
    exclusiveKeys: true
    spacing: Theme.gapSm

    onOpenChanged: {
        if (open) {
            Phone.refresh()
            Phone.refreshMessages()
        } else {
            replyThread = -1
        }
    }

    // conversation being answered
    property real replyThread: -1

    function ago(ms) {
        const m = Math.round((Date.now() - ms) / 60000)
        if (m < 1) return "now"
        if (m < 60) return m + "m"
        if (m < 1440) return Math.round(m / 60) + "h"
        return Qt.formatDate(new Date(ms), "MMM d")
    }


    component Label: Text {
        color: Theme.subtext
        font.family: Theme.font
        font.pointSize: Theme.popupFontSize - 1
    }

    Heading {
        text: "Devices"
    }

    Repeater {
        model: Battery.gadgets

        Rectangle {
            id: gadget
            required property var modelData
            readonly property color tint: modelData.charging ? Theme.cyan
                : modelData.charge <= 15 ? Theme.red
                : modelData.charge <= 30 ? Theme.yellow
                : Theme.green
            Layout.fillWidth: true
                        implicitHeight: col.implicitHeight + Theme.padMd * 2
            radius: Theme.innerRadius + 2
            color: Theme.alpha(Theme.surface, 0.35)

            ColumnLayout {
                id: col
                anchors.fill: parent
                anchors.margins: Theme.padMd
                spacing: Theme.gapSm

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Theme.gapSm
                    Rectangle {
                        implicitWidth: 36
                        implicitHeight: 36
                        radius: Theme.innerRadius
                        color: Theme.alpha(gadget.tint, 0.18)
                        Text {
                            anchors.centerIn: parent
                            text: gadget.modelData.icon
                            color: gadget.tint
                            font.family: Theme.font
                            font.pointSize: Theme.iconSm
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        Text {
                            Layout.fillWidth: true
                            text: gadget.modelData.name
                            elide: Text.ElideRight
                            color: Theme.foreground
                            font.family: Theme.font
                            font.pointSize: Theme.popupFontSize
                        }
                        Label {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: (gadget.modelData.charging ? "Charging · " : "") + gadget.modelData.detail
                        }
                    }
                    Text {
                        text: gadget.modelData.charge + "%"
                        color: gadget.tint
                        font.family: Theme.font
                        font.features: Theme.numeric
                        font.pointSize: Theme.popupFontSize + 4
                        font.bold: true
                    }
                }
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 6
                    radius: 3
                    color: Theme.track
                    Rectangle {
                        width: parent.width * gadget.modelData.charge / 100
                        height: parent.height
                        radius: 3
                        color: gadget.tint
                    }
                }
                // what a phone can be sent or asked to do
                Flow {
                    Layout.fillWidth: true
                    visible: gadget.modelData.kind === "phone"
                    spacing: Theme.gapXs
                    Repeater {
                        model: [
                            { label: "Ring", act: () => Phone.ring(gadget.modelData.id) },
                            { label: "Ping", act: () => Phone.ping(gadget.modelData.id) },
                            { label: "Send clipboard", act: () => Phone.sendClipboard(gadget.modelData.id) },
                            { label: "Send last screenshot", act: () => Phone.shareScreenshot(gadget.modelData.id) },
                            { label: "Browse files", act: () => Phone.browse(gadget.modelData.id) }
                        ]
                        Rectangle {
                            id: act
                            required property var modelData
                            width: actText.implicitWidth + Theme.padMd * 2
                            height: 28
                            radius: height / 2
                            color: actArea.containsMouse ? Theme.hover : Theme.track
                            Text {
                                id: actText
                                anchors.centerIn: parent
                                text: act.modelData.label
                                color: Theme.foreground
                                font.family: Theme.font
                                font.pointSize: Theme.popupFontSize - 2
                            }
                            MouseArea {
                                id: actArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: act.modelData.act()
                            }
                        }
                    }
                }
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: Theme.gapSm
        visible: Phone.phone !== null
        Heading {
            Layout.fillWidth: true
            text: "Messages" + (Phone.unread > 0 ? " · " + Phone.unread + " unread" : "")
        }
    }
    Label {
        visible: Phone.phone !== null && Phone.conversations.length === 0
        text: "No messages yet (needs the SMS permission on the phone)"
    }
    Repeater {
        model: Phone.phone ? Phone.conversations.slice(0, 6) : []
        ColumnLayout {
            id: convo
            required property var modelData
            readonly property bool open: root.replyThread === modelData.thread
            Layout.fillWidth: true
            spacing: Theme.gapXs

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: msgCol.implicitHeight + Theme.padSm * 2
                radius: Theme.innerRadius
                color: convo.open ? Theme.alpha(Theme.accent, 0.12) : msgArea.containsMouse ? Theme.hover : "transparent"
                ColumnLayout {
                    id: msgCol
                    anchors.fill: parent
                    anchors.margins: Theme.padSm
                    spacing: 1
                    RowLayout {
                        Layout.fillWidth: true
                        Rectangle {
                            visible: !convo.modelData.sent && !convo.modelData.read
                            implicitWidth: 7
                            implicitHeight: 7
                            radius: 4
                            color: Theme.accent
                        }
                        Text {
                            Layout.fillWidth: true
                            text: convo.modelData.name
                            elide: Text.ElideRight
                            color: Theme.foreground
                            font.family: Theme.font
                            font.pointSize: Theme.popupFontSize - 1
                            font.bold: !convo.modelData.sent && !convo.modelData.read
                        }
                        Label {
                            text: root.ago(convo.modelData.date)
                        }
                    }
                    Text {
                        Layout.fillWidth: true
                        text: (convo.modelData.sent ? "You: " : "") + convo.modelData.body
                        wrapMode: Text.Wrap
                        maximumLineCount: convo.open ? 8 : 2
                        elide: Text.ElideRight
                        color: Theme.subtext
                        font.family: Theme.font
                        font.pointSize: Theme.popupFontSize - 2
                    }
                }
                MouseArea {
                    id: msgArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.replyThread = convo.open ? -1 : convo.modelData.thread
                        if (root.replyThread >= 0) Qt.callLater(() => replyField.input.forceActiveFocus())
                    }
                }
            }
            // the answer; Enter sends
            MessageField {
                id: replyField
                Layout.fillWidth: true
                visible: convo.open
                placeholder: "Reply to " + convo.modelData.name + ", Enter sends"
                onAccepted: {
                    Phone.reply(convo.modelData.thread, text)
                    text = ""
                    root.replyThread = -1
                }
            }
        }
    }
    // new conversation
    RowLayout {
        Layout.fillWidth: true
        visible: Phone.phone !== null
        spacing: Theme.gapXs
        MessageField {
            id: newNumber
            Layout.preferredWidth: 130
            placeholder: "Number"
        }
        MessageField {
            id: newText
            Layout.fillWidth: true
            placeholder: "New message, Enter sends"
            onAccepted: {
                Phone.send(newNumber.text, text)
                text = ""
                newNumber.text = ""
            }
        }
    }

    Label {
        visible: Battery.gadgets.length === 0
        text: "Nothing connected"
    }
}
