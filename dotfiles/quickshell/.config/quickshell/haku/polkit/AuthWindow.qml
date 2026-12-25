pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.services

// Password card on a dimmed screen, for polkit and sudo's askpass: title, requester,
// field, note (red on error), Cancel / Authenticate. Escape cancels; wrong passwords shake.
PanelWindow {
    id: win
    // filled in by the caller
    property string title: "Authentication required"
    property string detail: ""
    property string message: ""
    property string prompt: "Password"
    property string note: ""
    property bool noteIsError: false
    property bool showInput: false
    signal submitted(string text)
    signal cancelled()
    function shake() { shakeAnim.restart() }

    screen: Panels.focusedScreen
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "haku-polkit"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    property real shown: 0
    Component.onCompleted: shown = 1
    Behavior on shown {
        NumberAnimation { duration: Theme.slow; easing.type: Easing.OutCubic }
    }

    function submit() {
        win.submitted(field.text)
        field.text = ""
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.alpha(Theme.background, 0.55 * win.shown)
    }

    Rectangle {
        id: card
        anchors.centerIn: parent
        anchors.verticalCenterOffset: 16 * (1 - win.shown)
        opacity: win.shown
        width: 440
        height: body.implicitHeight + Theme.padLg * 2
        radius: Theme.radius
        color: Theme.barColor
        border.width: Theme.borderWidth
        border.color: Theme.alpha(Theme.accent, 0.4)

        property real shake: 0
        transform: Translate { x: card.shake }
        SequentialAnimation {
            id: shakeAnim
            NumberAnimation { target: card; property: "shake"; to: -12; duration: 50 }
            NumberAnimation { target: card; property: "shake"; to: 10; duration: 70 }
            NumberAnimation { target: card; property: "shake"; to: -5; duration: 60 }
            NumberAnimation { target: card; property: "shake"; to: 0; duration: 50 }
        }

        ColumnLayout {
            id: body
            anchors.fill: parent
            anchors.margins: Theme.padLg
            spacing: Theme.gapMd

            RowLayout {
                spacing: Theme.gapMd
                Text {
                    text: Icons.lock
                    color: Theme.accent
                    font.family: Theme.font
                    font.pointSize: Theme.iconLg
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    Text {
                        text: win.title
                        color: Theme.foreground
                        font.family: Theme.font
                        font.pointSize: Theme.popupFontSize + 2
                        font.bold: true
                    }
                    Text {
                        text: win.detail
                        visible: text !== ""
                        maximumLineCount: 1
                        color: Theme.muted
                        elide: Text.ElideMiddle
                        Layout.fillWidth: true
                        font.family: Theme.font
                        font.pointSize: Theme.popupFontSize - 2
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                text: win.message
                visible: text !== ""
                wrapMode: Text.WordWrap
                color: Theme.subtext
                font.family: Theme.font
                font.pointSize: Theme.popupFontSize
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 42
                radius: height / 2
                color: Theme.track
                border.width: Theme.borderWidth
                border.color: win.noteIsError ? Theme.red : Theme.alpha(Theme.accent, 0.6)
                TextField {
                    id: field
                    anchors.fill: parent
                    anchors.leftMargin: Theme.padMd
                    anchors.rightMargin: Theme.padMd
                    focus: true
                    echoMode: win.showInput ? TextInput.Normal : TextInput.Password
                    placeholderText: win.prompt.replace(/:\s*$/, "").trim() || "Password"
                    placeholderTextColor: Theme.muted
                    color: Theme.foreground
                    font.family: Theme.font
                    font.pointSize: Theme.popupFontSize
                    background: null
                    verticalAlignment: TextInput.AlignVCenter
                    onAccepted: win.submit()
                    Keys.onEscapePressed: win.cancelled()
                }
            }

            Text {
                Layout.fillWidth: true
                visible: text !== ""
                text: win.note
                wrapMode: Text.WordWrap
                color: win.noteIsError ? Theme.red : Theme.subtext
                font.family: Theme.font
                font.pointSize: Theme.popupFontSize - 1
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.gapSm
                Item { Layout.fillWidth: true }
                Repeater {
                    model: [
                        { label: "Cancel", accent: false, act: () => win.cancelled() },
                        { label: "Authenticate", accent: true, act: () => win.submit() }
                    ]
                    Rectangle {
                        id: btn
                        required property var modelData
                        implicitWidth: btnText.implicitWidth + Theme.padLg * 2
                        implicitHeight: 36
                        radius: height / 2
                        color: btnArea.containsMouse ? Theme.hover : btn.modelData.accent ? Theme.alpha(Theme.accent, 0.22) : Theme.track
                        border.width: btn.modelData.accent ? Theme.borderWidth : 0
                        border.color: Theme.accent
                        Text {
                            id: btnText
                            anchors.centerIn: parent
                            text: btn.modelData.label
                            color: Theme.foreground
                            font.family: Theme.font
                            font.pointSize: Theme.popupFontSize
                        }
                        MouseArea {
                            id: btnArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: btn.modelData.act()
                        }
                    }
                }
            }
        }
    }
}
