import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.widgets

// Full-screen session menu with exclusive keyboard focus. Arrows or Tab move, Enter or
// a letter picks, Escape or an outside click cancels. Log out, reboot and shut down
// ask twice.
PanelWindow {
    id: root

    readonly property bool open: Panels.current === "power"

    property int current: 0
    // row awaiting its second press, or -1
    property int armed: -1

    readonly property var actions: [
        { key: "L", icon: Icons.lock, label: "Lock", verb: "lock", tint: Theme.accent, confirm: false, act: () => Session.lock() },
        { key: "S", icon: Icons.sleep, label: "Sleep", verb: "sleep", tint: Theme.blue, confirm: false, act: () => Session.suspend() },
        { key: "E", icon: Icons.exit, label: "Log out", verb: "log out", tint: Theme.yellow, confirm: true, act: () => Session.logout() },
        { key: "R", icon: Icons.reboot, label: "Reboot", verb: "reboot", tint: Theme.orange, confirm: true, act: () => Session.reboot() },
        { key: "P", icon: Icons.power, label: "Shut down", verb: "shut down", tint: Theme.red, confirm: true, act: () => Session.poweroff() }
    ]

    function select(i) {
        current = (i + actions.length) % actions.length
        if (armed !== current) armed = -1
    }

    function choose(i) {
        select(i)
        const a = actions[i]
        if (a.confirm && armed !== i) {
            armed = i
            return
        }
        Panels.close()
        a.act()
    }

    onOpenChanged: {
        current = 0
        armed = -1
    }

    screen: Panels.screen
    // stays up while the backdrop fades
    visible: open || backdrop.opacity > 0
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    exclusiveZone: 0
    color: "transparent"

    WlrLayershell.namespace: "haku-power"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    BackgroundEffect.blurRegion: Region {
        item: root.open ? backdrop : null
    }

    // the key scope covers the screen with declared focus, so keys land here at once
    FocusScope {
        id: keys
        anchors.fill: parent
        focus: root.open

        Keys.onEscapePressed: Panels.close()
        Keys.onUpPressed: root.select(root.current - 1)
        Keys.onDownPressed: root.select(root.current + 1)
        Keys.onLeftPressed: root.select(root.current - 1)
        Keys.onRightPressed: root.select(root.current + 1)
        Keys.onTabPressed: root.select(root.current + 1)
        Keys.onBacktabPressed: root.select(root.current - 1)
        Keys.onReturnPressed: root.choose(root.current)
        Keys.onEnterPressed: root.choose(root.current)
        Keys.onSpacePressed: root.choose(root.current)
        Keys.onPressed: e => {
            const i = root.actions.findIndex(a => a.key === e.text.toUpperCase())
            if (i < 0) return
            root.choose(i)
            e.accepted = true
        }

        Rectangle {
            id: backdrop
            anchors.fill: parent
            color: Theme.alpha(Theme.background, 0.55)
            opacity: root.open ? 1 : 0

            Behavior on opacity {
                NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic }
            }

            // backdrop click cancels
            MouseArea {
                anchors.fill: parent
                onClicked: Panels.close()
            }

            ColumnLayout {
                id: content
                anchors.centerIn: parent
                width: 320
                spacing: Theme.gapMd

                opacity: root.open ? 1 : 0
                scale: root.open ? 1 : 0.96
                Behavior on opacity {
                    NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic }
                }
                Behavior on scale {
                    NumberAnimation { duration: Theme.slow; easing.type: Easing.OutBack; easing.overshoot: 0.6 }
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: "Goodbye, " + (Quickshell.env("USER") ?? "")
                    color: Theme.foreground
                    font.family: Theme.font
                    font.pointSize: Theme.popupFontSize + 10
                    font.bold: true
                }
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.bottomMargin: Theme.gapMd
                    text: Icons.uptime + "  up " + Stats.uptime
                    color: Theme.subtext
                    font.family: Theme.font
                    font.pointSize: Theme.popupFontSize
                }

                Repeater {
                    model: root.actions

                    Rectangle {
                        id: row
                        required property var modelData
                        required property int index
                        readonly property bool selected: root.current === index
                        readonly property bool isArmed: root.armed === index

                        Layout.fillWidth: true
                        implicitHeight: 56
                        radius: Theme.radius
                        color: isArmed ? modelData.tint
                            : selected ? Theme.alpha(modelData.tint, 0.16)
                            : Theme.cardColor
                        border.width: selected ? Theme.borderWidthStrong : Theme.borderWidth
                        border.color: selected ? modelData.tint : Theme.cardBorder
                        scale: mouse.pressed ? 0.98 : 1

                        Behavior on color {
                            ColorAnimation { duration: Theme.fast }
                        }
                        Behavior on border.color {
                            ColorAnimation { duration: Theme.fast }
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Theme.padMd
                            anchors.rightMargin: Theme.padMd
                            spacing: Theme.gapMd

                            // glyph in a soft disc
                            Rectangle {
                                implicitWidth: 36
                                implicitHeight: 36
                                radius: height / 2
                                color: row.isArmed ? Theme.alpha(Theme.background, 0.2)
                                    : Theme.alpha(row.modelData.tint, 0.16)

                                Text {
                                    anchors.centerIn: parent
                                    text: row.modelData.icon
                                    color: row.isArmed ? Theme.background : row.modelData.tint
                                    font.family: Theme.font
                                    font.pointSize: Theme.iconMd
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: row.isArmed ? "Press again to " + row.modelData.verb : row.modelData.label
                                elide: Text.ElideRight
                                color: row.isArmed ? Theme.background : Theme.foreground
                                font.family: Theme.font
                                font.pointSize: Theme.popupFontSize + 1
                                font.bold: true
                            }

                            // its key
                            Text {
                                text: row.modelData.key
                                color: row.isArmed ? Theme.background : Theme.muted
                                font.family: Theme.font
                                font.pointSize: Theme.popupFontSize - 1
                                font.bold: true
                            }
                        }

                        MouseArea {
                            id: mouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: root.select(row.index)
                            onClicked: root.choose(row.index)
                        }
                    }
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.topMargin: Theme.gapSm
                    text: root.armed >= 0
                        ? "Press again to confirm  ·  Esc to cancel"
                        : "↑ ↓ select  ·  Enter or a letter  ·  Esc"
                    color: root.armed >= 0 ? root.actions[root.armed].tint : Theme.subtext
                    font.family: Theme.font
                    font.pointSize: Theme.popupFontSize - 1
                }
            }
        }
    }
}
