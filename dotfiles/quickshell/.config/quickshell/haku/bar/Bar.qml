pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Services.SystemTray
import Quickshell.Wayland
import Quickshell.Widgets
import qs.services
import qs.widgets

// The bar, one per screen: a strip on the top edge flowing into the sides through
// concave corners. Modules open drawers under themselves (Panels.toggleAt).
Variants {
    model: Quickshell.screens

    PanelWindow {
        id: bar

        required property ShellScreen modelData
        screen: modelData

        // this screen's active workspace and focus
        readonly property var monitor: Hyprland.monitorFor(modelData)
        readonly property bool focused: Hyprland.focusedMonitor === monitor

        // hide for real fullscreen (bit 2), not maximize; match by workspace id, not name
        readonly property int activeWorkspaceId: Wm.activeWorkspaceId(monitor)
        readonly property var fullscreenWindow: Hyprland.toplevels.values.find(t => {
            const ipc = t.lastIpcObject
            return ipc?.workspace?.id === bar.activeWorkspaceId
                && ipc?.monitor === bar.monitor?.id
                && ((ipc?.fullscreen ?? 0) & 2) !== 0
        }) ?? null
        readonly property bool fullscreen: fullscreenWindow !== null
        readonly property bool shown: !fullscreen
        onFullscreenChanged: if (fullscreen && Panels.screen === screen) Panels.close()

        anchors {
            top: true
            left: true
            right: true
        }
        // room for the flares and the island's tongue; only the strip reserves space
        implicitHeight: Theme.barHeight + 280
        exclusiveZone: Theme.barHeight
        color: "transparent"

        WlrLayershell.namespace: "haku-bar"
        // under fullscreen, island popups included (they wait in the centre)
        WlrLayershell.layer: WlrLayer.Top
        // keys while hints are up (Super + Alt + F)
        readonly property bool hinting: Panels.hintScreen === screen
        WlrLayershell.keyboardFocus: hinting ? WlrKeyboardFocus.Exclusive
            : island.wantsKeys ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
        onHintingChanged: {
            if (!hinting) {
                hints.stop()
                return
            }
            hints.start()
            if (!hints.active) Panels.hintScreen = null
            else hintKeys.forceActiveFocus()
        }
        // hint typed or none left: give the keys back
        Connections {
            target: hints
            function onActiveChanged() { if (!hints.active && bar.hinting) Panels.hintScreen = null }
        }

        // only the strip and the tongue take clicks; the strip none under fullscreen
        mask: Region {
            item: bar.shown ? strip : null
            Region {
                item: island.tongue
            }
        }
        BackgroundEffect.blurRegion: Region {
            item: bar.shown ? strip : null
            Region {
                item: island.tongue
            }
        }

        // a module's centre in screen x, for its drawer
        function centreOf(item) {
            return item.mapToItem(null, item.width / 2, 0).x
        }

        function toggle(name, item) {
            Panels.toggleAt(name, bar.screen, bar.centreOf(item))
        }

        // --- the surface --------------------------------------------------
        Rectangle {
            id: strip
            width: parent.width
            height: Theme.barHeight
            color: Theme.barColor
            y: bar.shown ? 0 : -(Theme.barHeight + Theme.radius)
            Behavior on y {
                NumberAnimation { duration: Theme.slow; easing.type: Easing.OutCubic }
            }
            // pull down for the dashboard
            MouseArea {
                anchors.fill: parent
                property real pressY: 0
                property bool pulled: false
                onPressed: m => { pressY = m.y; pulled = false }
                onPositionChanged: m => {
                    if (pressed && !pulled && m.y - pressY > 24) {
                        pulled = true
                        Panels.openAt("dashboard", bar.screen, bar.width / 2)
                    }
                }
            }
        }
        Flare {
            anchors.top: strip.bottom
            anchors.left: parent.left
            size: Theme.radius
            color: Theme.barColor
            mirror: true
        }
        Flare {
            anchors.top: strip.bottom
            anchors.right: parent.right
            size: Theme.radius
            color: Theme.barColor
        }

        // --- a clickable spot ---------------------------------------------
        component Pill: Item {
            id: pill

            default property alias content: row.data
            property alias spacing: row.spacing
            readonly property alias hovered: hover.containsMouse
            signal clicked(int button)

            implicitWidth: row.implicitWidth + Theme.padSm * 2
            implicitHeight: Theme.barHeight - 8

            Rectangle {
                anchors.fill: parent
                radius: Theme.innerRadius
                color: hover.containsMouse ? Theme.hover : "transparent"
                Behavior on color {
                    ColorAnimation { duration: Theme.quick }
                }
            }
            RowLayout {
                id: row
                anchors.centerIn: parent
                spacing: Theme.gapXs + 2
            }
            MouseArea {
                id: hover
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                cursorShape: Qt.PointingHandCursor
                onClicked: event => pill.clicked(event.button)
            }
        }

        component Glyph: Text {
            color: Theme.accent
            font.family: Theme.font
            font.pointSize: Theme.iconSm
            Layout.alignment: Qt.AlignVCenter
        }

        component Label: Text {
            color: Theme.foreground
            font.family: Theme.font
            font.pointSize: Theme.popupFontSize
            font.features: Theme.numeric
            Layout.alignment: Qt.AlignVCenter
        }

        // --- left: launcher, workspaces, window ---------------------------
        RowLayout {
            anchors.left: parent.left
            anchors.leftMargin: Theme.gapSm
            anchors.verticalCenter: strip.verticalCenter
            spacing: Theme.gapXs

            Pill {
                id: launcherPill
                onClicked: bar.toggle("launcher", launcherPill)
                Glyph {
                    text: Icons.logo
                    color: Theme.blue
                    font.pointSize: Theme.iconMd
                }
            }

            // hovered workspace's windows, live
            WorkspacePeek {
                id: peek
            }

            // this monitor's workspaces (hyprsplit: 1-9 each)
            Row {
                id: workspaces
                Layout.alignment: Qt.AlignVCenter
                spacing: Theme.gapXs

                readonly property var list: Wm.workspacesOn(bar.monitor)

                Repeater {
                    model: workspaces.list

                    Rectangle {
                        id: ws
                        required property var modelData
                        readonly property bool active: modelData.id === bar.activeWorkspaceId
                        // its apps, once each, at most three
                        readonly property var apps: {
                            const seen = []
                            for (const t of Wm.windowsOn(modelData)) {
                                // live Wayland app id; Hyprland's class lags
                                const id = t.wayland?.appId || t.lastIpcObject?.class || ""
                                if (id && !seen.includes(id)) seen.push(id)
                            }
                            return seen.slice(0, 3)
                        }

                        width: wsRow.implicitWidth + 12
                        height: 22
                        radius: height / 2
                        color: active ? Theme.activeTint : (wsHover.containsMouse ? Theme.hover : "transparent")
                        border.width: active ? Theme.borderWidth : 0
                        border.color: Theme.activeColor
                        Behavior on width {
                            NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic }
                        }

                        Row {
                            id: wsRow
                            anchors.centerIn: parent
                            spacing: 4

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: ws.modelData.name
                                color: ws.active ? Theme.activeColor : Theme.subtext
                                font.family: Theme.font
                                font.pointSize: Theme.popupFontSize - 1
                                font.bold: ws.active
                            }
                            Repeater {
                                model: ws.apps
                                IconImage {
                                    required property string modelData
                                    anchors.verticalCenter: parent?.verticalCenter
                                    implicitSize: 14
                                    source: Quickshell.iconPath(DesktopEntries.heuristicLookup(modelData)?.icon ?? modelData, "application-x-executable")
                                    opacity: ws.active ? 1 : 0.7
                                }
                            }
                        }
                        MouseArea {
                            id: wsHover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                peek.leave()
                                Hyprland.dispatch(`hl.dsp.focus({ workspace = ${ws.modelData.id} })`)
                            }
                            onContainsMouseChanged: containsMouse ? peek.show(ws, ws.modelData) : peek.leave()
                        }
                    }
                }
            }

            // focused window on this monitor
            Label {
                readonly property var win: Hyprland.activeToplevel
                Layout.leftMargin: Theme.gapSm
                Layout.maximumWidth: Math.max(0, bar.width / 2 - island.pill.width / 2 - 360)
                text: win && bar.focused ? win.title : ""
                color: Theme.subtext
                elide: Text.ElideRight
            }
        }

        // --- centre: the island ------------------------------------------
        Island {
            id: island
            bar: bar
            stripY: strip.y
        }

        // --- hints over all of it (Super + Alt + F) ------------------------
        Item {
            id: hintKeys
            focus: bar.hinting
            Keys.onPressed: event => hints.key(event)
        }
        Hints {
            id: hints
            anchors.fill: parent
            scope: bar.contentItem
            z: 10
        }

        // --- right: sharing, battery, tray, health, bell -----------------------
        RowLayout {
            anchors.right: parent.right
            anchors.rightMargin: Theme.gapSm
            anchors.verticalCenter: strip.verticalCenter
            spacing: Theme.gapXs

            // privacy: mic, camera or screen in use (hover for who); a muted mic still
            // listened to shows struck through in yellow
            Pill {
                id: privacyPill
                visible: Privacy.active
                spacing: Theme.gapXs
                Glyph {
                    visible: Privacy.mic.length > 0
                    text: Audio.micMuted ? Icons.micOff : Icons.mic
                    color: Audio.micMuted ? Theme.yellow : Theme.red
                }
                Glyph {
                    visible: Privacy.camera.length > 0
                    text: Icons.camera
                    color: Theme.red
                }
                Glyph {
                    visible: Privacy.screen.length > 0
                    text: Icons.screenShare
                    color: Theme.red
                }

                // who, under the pill on hover (paint only: the mask keeps clicks to the strip)
                Rectangle {
                    parent: bar.contentItem
                    visible: privacyPill.hovered
                    readonly property point at: privacyPill.mapToItem(bar.contentItem, privacyPill.width / 2, privacyPill.height)
                    x: Math.min(bar.width - width - Theme.gapSm, at.x - width / 2)
                    y: at.y + Theme.gapSm
                    width: whoCol.implicitWidth + Theme.padMd * 2
                    height: whoCol.implicitHeight + Theme.padSm * 2
                    radius: Theme.innerRadius
                    color: Theme.cardColor
                    border.width: Theme.borderWidth
                    border.color: Theme.cardBorder
                    Column {
                        id: whoCol
                        anchors.centerIn: parent
                        spacing: 2
                        Repeater {
                            model: [
                                { what: Audio.micMuted ? "Listening (muted)" : "Microphone", glyph: Icons.mic, apps: Privacy.mic },
                                { what: "Camera", glyph: Icons.camera, apps: Privacy.camera },
                                { what: "Screen", glyph: Icons.screenShare, apps: Privacy.screen }
                            ].filter(r => r.apps.length > 0)
                            Text {
                                required property var modelData
                                text: modelData.glyph + "  " + modelData.what + ": " + modelData.apps.map(a => a.name).join(", ")
                                color: Theme.foreground
                                font.family: Theme.font
                                font.pointSize: Theme.popupFontSize - 1
                            }
                        }
                    }
                }
            }

            // laptop battery: click for its page
            Pill {
                id: batteryPill
                visible: Battery.present
                onClicked: Panels.toggleDetail("battery")
                Glyph {
                    text: Battery.charging ? Icons.batteryCharging : Icons.batteryHealth
                    color: Battery.percent <= 15 && !Battery.charging ? Theme.red : Theme.green
                }
                Label {
                    text: Math.round(Battery.percent) + "%"
                }
            }

            // phone and gadgets with a charge, while connected; click for their drawer
            Pill {
                id: devicesPill
                visible: Battery.gadgets.length > 0
                onClicked: bar.toggle("devices", devicesPill)
                // unread phone texts
                Label {
                    visible: Phone.unread > 0
                    text: Icons.message + " " + Phone.unread
                    color: Theme.accent
                }
                Repeater {
                    model: Battery.gadgets.slice(0, 3)
                    Row {
                        id: gadgetChip
                        required property var modelData
                        spacing: 3
                        Glyph {
                            anchors.verticalCenter: parent.verticalCenter
                            text: gadgetChip.modelData.icon
                            color: gadgetChip.modelData.charge <= 15 && !gadgetChip.modelData.charging ? Theme.red
                                : gadgetChip.modelData.charging ? Theme.cyan : Theme.accent
                        }
                        Label {
                            anchors.verticalCenter: parent.verticalCenter
                            text: gadgetChip.modelData.charge + "%"
                        }
                    }
                }
            }

            // tray folded into one pill
            Pill {
                id: trayPill
                visible: SystemTray.items.values.length > 0
                onClicked: bar.toggle("tray", trayPill)
                Glyph {
                    text: Panels.current === "tray" ? Icons.chevronUp : Icons.chevronDown
                    color: Theme.subtext
                }
                Label {
                    text: SystemTray.items.values.length
                    color: Theme.subtext
                }
            }

            // health: failed unit (red), flake.lock newer than the build (yellow), nixpkgs
            // two weeks old (blue); nothing when fine
            Pill {
                id: healthPill
                readonly property bool failed: Health.failed.length > 0
                readonly property bool stale: Health.lockedAt > 0 && Health.builtAt > 0 && Health.lockedAt > Health.builtAt
                visible: failed || stale || Health.outdated
                onClicked: {
                    if (Panels.current !== "dashboard") Panels.dashboardMode = 3
                    bar.toggle("dashboard", healthPill)
                }
                Rectangle {
                    implicitWidth: 8
                    implicitHeight: 8
                    radius: 4
                    color: healthPill.failed ? Theme.red : healthPill.stale ? Theme.yellow : Theme.blue
                }
                Label {
                    visible: healthPill.failed || !healthPill.stale
                    text: healthPill.failed ? Health.failed.length : Health.nixpkgsDays + "d"
                    color: healthPill.failed ? Theme.red : Theme.subtext
                }
            }

            Pill {
                id: bellPill
                onClicked: button => {
                    if (button === Qt.RightButton) Notifs.dnd = !Notifs.dnd
                    else bar.toggle("notifications", bellPill)
                }
                Glyph {
                    text: Notifs.dnd ? Icons.bellOff : Icons.bell
                    color: Notifs.count > 0 && !Notifs.dnd ? Theme.yellow : Theme.subtext
                }
                Label {
                    visible: Notifs.count > 0
                    text: Notifs.count
                    color: Theme.subtext
                }
            }
        }
    }
}
