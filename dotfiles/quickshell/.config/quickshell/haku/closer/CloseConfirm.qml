pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.services

// Super+Q: windows whose title shows unsaved work (* or ● at either end, vim's [+],
// "unsaved", "modified") ask first; others close at once. Enter or Super+Q closes,
// Esc keeps it.
Scope {
    id: root

    // { address, title, app }, or null
    property var pending: null

    readonly property var unsavedPattern: /^\s*[*●•]|[*●•]\s*$|\[\+\]|\bunsaved\b|\bmodified\b|\(\*\)/i

    function closeWindow(address) {
        Quickshell.execDetached([Theme.bin.hyprctl, "eval",
            "hl.dispatch(hl.dsp.window.close({ window = \"address:" + address + "\" }))"])
    }

    function request() {
        if (root.pending) {
            root.confirm()
            return
        }
        const w = Hyprland.activeToplevel
        if (!w) return
        const address = w.address.startsWith("0x") ? w.address : "0x" + w.address
        const title = w.title ?? ""
        if (!root.unsavedPattern.test(title)) {
            root.closeWindow(address)
            return
        }
        const app = w.lastIpcObject?.class ?? ""
        root.pending = { address, title, app: DesktopEntries.heuristicLookup(app)?.name ?? app }
    }

    function confirm() {
        if (root.pending) root.closeWindow(root.pending.address)
        root.pending = null
    }

    IpcHandler {
        target: "window"
        function close(): void { root.request() }
    }

    Loader {
        active: root.pending !== null
        sourceComponent: PanelWindow {
            id: win

            screen: Panels.focusedScreen
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.namespace: "haku-close"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            property real shown: 0
            Component.onCompleted: shown = 1
            Behavior on shown {
                NumberAnimation { duration: Theme.slow; easing.type: Easing.OutCubic }
            }

            Rectangle {
                anchors.fill: parent
                color: Theme.alpha(Theme.background, 0.45 * win.shown)
                MouseArea {
                    anchors.fill: parent
                    onClicked: root.pending = null
                }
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
                border.color: Theme.alpha(Theme.yellow, 0.5)

                focus: true
                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Escape) root.pending = null
                    else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) root.confirm()
                    else return
                    event.accepted = true
                }

                MouseArea {
                    anchors.fill: parent
                }

                ColumnLayout {
                    id: body
                    anchors.fill: parent
                    anchors.margins: Theme.padLg
                    spacing: Theme.gapMd

                    RowLayout {
                        spacing: Theme.gapMd
                        Text {
                            text: Icons.close
                            color: Theme.yellow
                            font.family: Theme.font
                            font.pointSize: Theme.iconLg
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            Text {
                                Layout.fillWidth: true
                                text: "Close " + (root.pending?.app || "this window") + "?"
                                elide: Text.ElideRight
                                color: Theme.foreground
                                font.family: Theme.font
                                font.pointSize: Theme.popupFontSize + 2
                                font.bold: true
                            }
                            Text {
                                Layout.fillWidth: true
                                text: "It looks like it has unsaved changes"
                                color: Theme.subtext
                                font.family: Theme.font
                                font.pointSize: Theme.popupFontSize - 1
                            }
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: root.pending?.title ?? ""
                        elide: Text.ElideMiddle
                        color: Theme.muted
                        font.family: Theme.font
                        font.pointSize: Theme.popupFontSize - 1
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Theme.gapSm
                        Text {
                            Layout.fillWidth: true
                            text: "Enter or Super+Q closes · Esc keeps it"
                            color: Theme.muted
                            font.family: Theme.font
                            font.pointSize: Theme.micro
                        }
                        Repeater {
                            model: [
                                { label: "Keep", accent: false, act: () => root.pending = null },
                                { label: "Close", accent: true, act: () => root.confirm() }
                            ]
                            Rectangle {
                                id: btn
                                required property var modelData
                                implicitWidth: btnText.implicitWidth + Theme.padLg * 2
                                implicitHeight: 36
                                radius: height / 2
                                color: btnArea.containsMouse ? Theme.hover : btn.modelData.accent ? Theme.alpha(Theme.yellow, 0.22) : Theme.track
                                border.width: btn.modelData.accent ? Theme.borderWidth : 0
                                border.color: Theme.yellow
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
    }
}
