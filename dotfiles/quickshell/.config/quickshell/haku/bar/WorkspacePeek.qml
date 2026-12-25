pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets
import qs.services

// Hovered workspace in miniature: the monitor outline with live windows and the hovered
// title. Click a window to focus it. Appears once the pointer settles (WorkspacePeek.show),
// goes a moment after it leaves pill and popup.
PopupWindow {
    id: root

    // the pill it hangs under, and its workspace
    property Item item: null
    property var workspace: null
    property bool wanted: false

    readonly property var monitor: workspace?.monitor ?? null
    readonly property real mw: monitor ? monitor.width / (monitor.scale || 1) : 1920
    readonly property real mh: monitor ? monitor.height / (monitor.scale || 1) : 1080
    readonly property real boxWidth: 380
    readonly property real k: boxWidth / mw

    readonly property var windows: Wm.windowsOn(workspace)
        .filter(t => t.lastIpcObject?.at !== undefined)
        .map(t => {
            const ipc = t.lastIpcObject
            return {
                address: t.address.startsWith("0x") ? t.address : "0x" + t.address,
                title: t.title,
                appId: ipc.class ?? "",
                x: ipc.at[0] - (monitor?.x ?? 0),
                y: ipc.at[1] - (monitor?.y ?? 0),
                width: ipc.size?.[0] ?? 0,
                height: ipc.size?.[1] ?? 0,
                floating: ipc.floating ?? false,
                toplevel: t.wayland
            }
        })
        // floating over tiled
        .sort((a, b) => a.floating - b.floating)

    property string hoveredTitle: ""

    function show(item, workspace) {
        root.item = item
        root.workspace = workspace
        root.wanted = true
        hideTimer.stop()
        showTimer.restart()
    }
    function leave() {
        root.wanted = false
        showTimer.stop()
        hideTimer.restart()
    }

    Timer {
        id: showTimer
        interval: 350
        onTriggered: {
            Hyprland.refreshToplevels()
            root.visible = true
        }
    }
    Timer {
        id: hideTimer
        interval: 220
        onTriggered: if (!root.wanted && !hover.hovered) root.visible = false
    }

    visible: false
    color: "transparent"
    anchor.item: root.item
    anchor.rect.y: (root.item?.height ?? 0) + 8
    anchor.rect.x: (root.item?.width ?? 0) / 2 - root.implicitWidth / 2
    implicitWidth: card.width
    implicitHeight: card.height

    HoverHandler {
        id: hover
        onHoveredChanged: if (!hovered) root.leave()
    }

    Rectangle {
        id: card
        width: root.boxWidth + Theme.padMd * 2
        height: mon.height + titleText.height + Theme.padMd * 2 + Theme.gapSm
        radius: Theme.radius
        color: Theme.barColor
        border.width: Theme.borderWidth
        border.color: Theme.alpha(Theme.accent, 0.35)

        Rectangle {
            id: mon
            x: Theme.padMd
            y: Theme.padMd
            width: root.boxWidth
            height: root.mh * root.k
            radius: Theme.innerRadius
            color: Theme.alpha(Theme.background, 0.6)
            clip: true

            Text {
                anchors.centerIn: parent
                visible: root.windows.length === 0
                text: "empty"
                color: Theme.muted
                font.family: Theme.font
                font.pointSize: Theme.popupFontSize - 1
            }

            Repeater {
                model: root.windows

                ClippingRectangle {
                    id: win
                    required property var modelData
                    x: modelData.x * root.k
                    y: modelData.y * root.k
                    width: Math.max(8, modelData.width * root.k)
                    height: Math.max(8, modelData.height * root.k)
                    radius: 4
                    color: Theme.well
                    border.width: winArea.containsMouse ? Theme.borderWidthStrong : Theme.borderWidth
                    border.color: winArea.containsMouse ? Theme.accent : Theme.cardBorder

                    ScreencopyView {
                        id: shot
                        anchors.fill: parent
                        anchors.margins: 1
                        captureSource: root.visible ? win.modelData.toplevel : null
                        live: root.visible
                        constraintSize: Qt.size(width, height)
                    }
                    IconImage {
                        anchors.centerIn: parent
                        visible: !shot.hasContent
                        implicitSize: Math.min(parent.width, parent.height) * 0.5
                        source: Quickshell.iconPath(DesktopEntries.heuristicLookup(win.modelData.appId)?.icon ?? win.modelData.appId, "application-x-executable")
                    }

                    MouseArea {
                        id: winArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onContainsMouseChanged: root.hoveredTitle = containsMouse ? win.modelData.title : ""
                        onClicked: {
                            Hyprland.dispatch(`hl.dsp.focus({ window = "address:${win.modelData.address}" })`)
                            root.visible = false
                        }
                    }
                }
            }
        }

        Text {
            id: titleText
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: mon.bottom
            anchors.margins: Theme.padMd
            anchors.topMargin: Theme.gapSm
            text: root.hoveredTitle !== "" ? root.hoveredTitle
                : "Workspace " + (root.workspace?.name ?? "") + " · " + root.windows.length
                  + (root.windows.length === 1 ? " window" : " windows")
            elide: Text.ElideRight
            color: root.hoveredTitle !== "" ? Theme.foreground : Theme.subtext
            font.family: Theme.font
            font.pointSize: Theme.popupFontSize - 1
        }
    }
}
