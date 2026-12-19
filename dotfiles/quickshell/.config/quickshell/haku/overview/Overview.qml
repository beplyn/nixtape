import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.services

// Mod+Tab: this monitor's nine workspaces with live windows to scale, each tile
// over the wallpaper with its apps' icons in a pill, each window badged with its
// app. Click to go, drag a window to move it; hjkl/arrows/wheel pick, 1-9 jump,
// Enter goes, Esc or Mod+Tab closes
PanelWindow {
    id: root

    readonly property bool open: Panels.current === "overview"
    readonly property int columns: 3
    readonly property int count: 9

    // this screen's Hyprland monitor; hyprsplit gives monitor i the ids
    // (i-1)*9+1 .. i*9
    readonly property var monitor: screen ? Hyprland.monitorFor(screen) : null
    // by id, not monitor.activeWorkspace: Quickshell keys workspaces by name, and
    // hyprsplit names every monitor's 1-9 alike (Wm.workspacesOn)
    readonly property int active: Math.max(1, Wm.activeWorkspaceId(monitor))
    readonly property int base: Math.floor((active - 1) / count) * count

    // the tile the keys move; starts on the active workspace
    property int selected: 0

    // windows from `j/clients` in logical pixels, refreshed on every window event
    readonly property var windows: Hyprland.toplevels.values
        // special workspaces (the scratchpad) have negative ids. The id from the
        // client list, not t.workspace: Quickshell files windows by workspace name,
        // which hyprsplit repeats on every monitor (Wm.windowsOn)
        .filter(t => (t.lastIpcObject?.workspace?.id ?? 0) > 0 && t.lastIpcObject?.at !== undefined)
        .map(t => {
            const ipc = t.lastIpcObject
            return {
                address: address(t.address),
                title: t.title,
                appId: ipc.class ?? "",
                app: DesktopEntries.heuristicLookup(ipc.class ?? "")?.name ?? (ipc.class ?? ""),
                workspace: ipc.workspace.id,
                x: ipc.at[0],
                y: ipc.at[1],
                width: ipc.size?.[0] ?? 0,
                height: ipc.size?.[1] ?? 0,
                floating: ipc.floating ?? false,
                focused: t.activated,
                toplevel: t.wayland
            }
        })

    Connections {
        target: Hyprland
        enabled: root.open
        function onRawEvent(event) {
            if (["openwindow", "closewindow", "movewindow", "movewindowv2", "changefloatingmode", "fullscreen"].includes(event.name))
                Hyprland.refreshToplevels()
        }
    }

    // the wallpaper behind every tile, read again on each open
    property int wallStamp: 0
    readonly property string wallpaper: "file://" + Theme.wallpapers + "/current.jpg?" + wallStamp

    onOpenChanged: {
        if (!open) return
        Hyprland.refreshToplevels()
        selected = active - base - 1
        wallStamp++
    }

    // Hyprland's address: selector wants the 0x Quickshell drops
    function address(a) {
        return a.startsWith("0x") ? a : "0x" + a
    }

    // always by id: Hyprland.workspaces' objects are keyed by name, so the one
    // with this id may be another monitor's workspace of the same name
    function go(index) {
        const id = base + index + 1
        Hyprland.dispatch(`hl.dsp.focus({ workspace = "${id}", on_current_monitor = true })`)
        Panels.close()
    }

    function focusWindow(addr) {
        Hyprland.dispatch(`hl.dsp.focus({ window = "address:${addr}" })`)
        Panels.close()
    }

    // the window alone; focus stays where it is
    function moveWindow(addr, id) {
        Hyprland.dispatch(`hl.dsp.window.move({ workspace = ${id}, follow = false, window = "address:${addr}" })`)
    }

    function pick(index) {
        selected = Math.max(0, Math.min(count - 1, index))
    }

    function appIcon(appId) {
        const icon = DesktopEntries.heuristicLookup(appId)?.icon ?? ""
        if (icon === "") return ""
        if (icon.startsWith("/")) return "file://" + icon
        return Quickshell.iconPath(icon, true)
    }

    screen: Panels.screen
    visible: open || backdrop.opacity > 0
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusiveZone: -1
    color: "transparent"

    WlrLayershell.namespace: "haku-overview"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    mask: Region {
        item: root.open ? backdrop : null
    }
    BackgroundEffect.blurRegion: Region {
        item: root.open ? backdrop : null
    }

    Rectangle {
        id: backdrop
        anchors.fill: parent
        color: Theme.alpha(Theme.background, 0.55)
        opacity: root.open ? 1 : 0

        Behavior on opacity {
            NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic }
        }

        focus: root.open
        Keys.onPressed: e => {
            const k = e.key
            if (k === Qt.Key_Escape) Panels.close()
            else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) root.go(root.selected)
            else if (k === Qt.Key_H || k === Qt.Key_Left) root.pick(root.selected - 1)
            else if (k === Qt.Key_L || k === Qt.Key_Right) root.pick(root.selected + 1)
            else if (k === Qt.Key_K || k === Qt.Key_Up) root.pick(root.selected - root.columns)
            else if (k === Qt.Key_J || k === Qt.Key_Down) root.pick(root.selected + root.columns)
            else if (k === Qt.Key_Tab) root.pick((root.selected + 1) % root.count)
            else if (k === Qt.Key_Backtab) root.pick((root.selected + root.count - 1) % root.count)
            else if (k >= Qt.Key_1 && k <= Qt.Key_9) root.go(k - Qt.Key_1)
            else return
            e.accepted = true
        }

        MouseArea {
            anchors.fill: parent
            onClicked: Panels.close()
        }

        // the wheel walks the tiles like Tab, over them too
        WheelHandler {
            target: null
            onWheel: e => root.pick((root.selected + (e.angleDelta.y < 0 ? 1 : root.count - 1)) % root.count)
        }

        GridLayout {
            id: grid

            // the largest tiles, at the monitor's aspect, that fit 85% of it
            readonly property real aspect: root.width / Math.max(1, root.height)
            readonly property int rows: Math.ceil(root.count / root.columns)
            readonly property int spacing: Theme.gap * 3
            readonly property real tileWidth: Math.min(
                (root.width * 0.85 - spacing * (root.columns - 1)) / root.columns,
                (root.height * 0.85 - spacing * (rows - 1)) / rows * aspect)
            readonly property real tileHeight: tileWidth / aspect
            readonly property real ratio: tileWidth / Math.max(1, root.width)

            anchors.centerIn: parent
            columns: root.columns
            columnSpacing: spacing
            rowSpacing: spacing

            Repeater {
                id: tiles
                model: root.count

                Rectangle {
                    id: tile

                    required property int index
                    readonly property int workspace: root.base + index + 1
                    readonly property bool current: workspace === root.active
                    readonly property bool dropTarget: drag.containsDrag && drag.drag.source?.workspace !== workspace
                    readonly property var windows: root.windows
                        .filter(w => w.workspace === workspace)
                        // tiled first, floating on top; the focused one last
                        .sort((a, b) => (a.floating - b.floating) || (a.focused - b.focused))
                    readonly property bool picked: index === root.selected
                    // the window under the pointer, named at the bottom
                    property var hovered: null
                    // its apps, once each, for the header pill
                    readonly property var apps: windows.map(w => w.appId).filter((a, i, all) => a !== "" && all.indexOf(a) === i)

                    // tiles ripple in from the active workspace
                    property bool shown: false
                    Timer {
                        id: stagger
                        interval: {
                            const from = root.active - root.base - 1
                            const steps = Math.abs(Math.floor(tile.index / root.columns) - Math.floor(from / root.columns))
                                + Math.abs(tile.index % root.columns - from % root.columns)
                            return 1 + steps * 35
                        }
                        onTriggered: tile.shown = true
                    }
                    Connections {
                        target: root
                        function onOpenChanged() {
                            if (root.open) stagger.restart()
                            else {
                                stagger.stop()
                                tile.shown = false
                                tile.hovered = null
                            }
                        }
                    }

                    Layout.preferredWidth: grid.tileWidth
                    Layout.preferredHeight: grid.tileHeight
                    radius: Theme.radius
                    color: picked ? Theme.alpha(Theme.surface, Math.min(1, Theme.glass + 0.15)) : Theme.cardColor
                    border.width: current || picked || dropTarget ? Theme.borderWidthStrong : Theme.borderWidth
                    border.color: dropTarget ? Theme.green
                        : picked ? Theme.accent
                        : current ? Theme.subtext
                        : Theme.cardBorder
                    clip: true

                    // the picked one lifts above its neighbours
                    z: picked ? 1 : 0
                    opacity: shown ? 1 : 0
                    scale: !shown ? 0.88 : picked ? 1.035 : 1
                    transform: Translate {
                        y: tile.shown ? 0 : 28
                        Behavior on y {
                            NumberAnimation { duration: Theme.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easing }
                        }
                    }
                    Behavior on opacity {
                        NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic }
                    }
                    Behavior on scale {
                        NumberAnimation { duration: Theme.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easing }
                    }
                    Behavior on color {
                        ColorAnimation { duration: Theme.fast }
                    }
                    Behavior on border.color {
                        ColorAnimation { duration: Theme.fast }
                    }

                    // the screen it stands for: the wallpaper, dimmed
                    Image {
                        anchors.fill: parent
                        source: root.open ? root.wallpaper : ""
                        sourceSize.width: grid.tileWidth
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: false
                        opacity: tile.picked || tile.current ? 0.55 : 0.3
                        Behavior on opacity {
                            NumberAnimation { duration: Theme.fast }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        onEntered: root.selected = tile.index
                        onClicked: root.go(tile.index)
                    }

                    DropArea {
                        id: drag
                        anchors.fill: parent
                        keys: ["haku-window"]
                        onDropped: e => {
                            const w = e.source.window
                            if (w && w.workspace !== tile.workspace) root.moveWindow(w.address, tile.workspace)
                        }
                    }

                    Repeater {
                        model: tile.windows

                        Item {
                            id: win

                            required property var modelData
                            readonly property var window: modelData
                            readonly property int workspace: modelData.workspace
                            readonly property real homeX: (modelData.x - (root.screen?.x ?? 0)) * grid.ratio
                            readonly property real homeY: (modelData.y - (root.screen?.y ?? 0)) * grid.ratio

                            x: homeX
                            y: homeY
                            width: Math.max(8, modelData.width * grid.ratio)
                            height: Math.max(8, modelData.height * grid.ratio)
                            z: grab.drag.active ? 10 : 0
                            // picked up, it lifts off the tile
                            scale: grab.drag.active ? 1.08 : 1
                            opacity: grab.drag.active ? 0.9 : 1
                            Behavior on scale {
                                NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic }
                            }

                            Drag.active: grab.drag.active
                            Drag.keys: ["haku-window"]
                            Drag.hotSpot.x: width / 2
                            Drag.hotSpot.y: height / 2

                            // out of the tile's clip while it travels
                            states: State {
                                when: grab.drag.active
                                ParentChange {
                                    target: win
                                    parent: backdrop
                                }
                            }

                            Rectangle {
                                id: frame
                                anchors.fill: parent
                                radius: Theme.innerRadius
                                color: Theme.well
                                border.width: grab.containsMouse ? Theme.borderWidthStrong : Theme.borderWidth
                                border.color: grab.containsMouse || win.modelData.focused ? Theme.accent : Theme.cardBorder
                                clip: true

                                Behavior on border.color {
                                    ColorAnimation { duration: Theme.fast }
                                }

                                ScreencopyView {
                                    id: shot
                                    anchors.fill: parent
                                    anchors.margins: Theme.borderWidth
                                    captureSource: root.open ? win.modelData.toplevel : null
                                    live: root.open
                                    constraintSize: Qt.size(width, height)
                                }

                                // its app, badged in the corner
                                Rectangle {
                                    visible: shot.hasContent && parent.width > 60 && parent.height > 40
                                    anchors.left: parent.left
                                    anchors.bottom: parent.bottom
                                    anchors.margins: 5
                                    width: badge.width + 8
                                    height: width
                                    radius: Theme.innerRadius
                                    color: Theme.alpha(Theme.background, 0.78)
                                    border.width: Theme.borderWidth
                                    border.color: Theme.alpha(Theme.foreground, 0.12)
                                    Image {
                                        id: badge
                                        anchors.centerIn: parent
                                        width: Math.round(Math.min(22, Math.max(14, frame.height * 0.16)))
                                        height: width
                                        sourceSize: Qt.size(width * 2, height * 2)
                                        source: root.appIcon(win.modelData.appId)
                                        asynchronous: true
                                    }
                                }

                                // until (or unless) the capture has a frame
                                Image {
                                    anchors.centerIn: parent
                                    visible: !shot.hasContent
                                    width: Math.min(parent.width, parent.height) * 0.45
                                    height: width
                                    sourceSize: Qt.size(width, height)
                                    source: root.appIcon(win.modelData.appId)
                                    asynchronous: true
                                }
                            }

                            MouseArea {
                                id: grab
                                anchors.fill: parent
                                drag.target: win
                                drag.threshold: 6
                                cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                                onEntered: {
                                    root.selected = tile.index
                                    tile.hovered = win.modelData
                                }
                                onExited: if (tile.hovered?.address === win.modelData.address) tile.hovered = null
                                hoverEnabled: true
                                onClicked: root.focusWindow(win.modelData.address)
                                onReleased: {
                                    if (!drag.active) return
                                    win.Drag.drop()
                                    win.x = Qt.binding(() => win.homeX)
                                    win.y = Qt.binding(() => win.homeY)
                                }
                            }
                        }
                    }

                    // the number and the apps on it
                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.margins: Theme.gapSm
                        z: 4
                        width: head.implicitWidth + 16
                        height: 26
                        radius: height / 2
                        color: Theme.alpha(Theme.background, tile.current ? 0.85 : 0.7)
                        border.width: Theme.borderWidth
                        border.color: tile.current ? Theme.alpha(Theme.accent, 0.6) : Theme.alpha(Theme.foreground, 0.1)
                        Row {
                            id: head
                            anchors.centerIn: parent
                            spacing: 6
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: String(tile.index + 1)
                                color: tile.current ? Theme.accent : Theme.subtext
                                font.family: Theme.font
                                font.pointSize: Theme.popupFontSize - 1
                                font.bold: true
                            }
                            Repeater {
                                model: tile.apps.slice(0, 5)
                                Image {
                                    required property string modelData
                                    anchors.verticalCenter: parent?.verticalCenter
                                    width: 16
                                    height: 16
                                    sourceSize: Qt.size(32, 32)
                                    source: root.appIcon(modelData)
                                    asynchronous: true
                                }
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: tile.apps.length > 5
                                text: "+" + (tile.apps.length - 5)
                                color: Theme.subtext
                                font.family: Theme.font
                                font.pointSize: Theme.popupFontSize - 2
                            }
                        }
                    }

                    // nothing here: the number, faint, in the middle
                    Text {
                        anchors.centerIn: parent
                        visible: tile.windows.length === 0
                        text: String(tile.index + 1)
                        color: Theme.alpha(tile.picked ? Theme.accent : Theme.subtext, 0.35)
                        font.family: Theme.font
                        font.pixelSize: tile.height * 0.32
                        font.bold: true
                    }

                    // the hovered window's title
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: Theme.gapSm
                        width: Math.min(parent.width - 16, titleRow.implicitWidth + 20)
                        height: titleRow.implicitHeight + 8
                        radius: height / 2
                        color: Theme.alpha(Theme.background, 0.85)
                        opacity: tile.hovered ? 1 : 0
                        visible: opacity > 0
                        z: 5

                        Behavior on opacity {
                            NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic }
                        }

                        Row {
                            id: titleRow
                            anchors.centerIn: parent
                            spacing: 6
                            Image {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 16
                                height: 16
                                sourceSize: Qt.size(32, 32)
                                source: tile.hovered ? root.appIcon(tile.hovered.appId) : ""
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: tile.hovered?.app ?? ""
                                color: Theme.accent
                                font.family: Theme.font
                                font.pointSize: Theme.fontSize
                                font.bold: true
                            }
                            Text {
                                id: title
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.min(implicitWidth, tile.width - 80 - titleRow.children[1].implicitWidth)
                                text: tile.hovered?.title ?? ""
                                elide: Text.ElideRight
                                color: Theme.foreground
                                font.family: Theme.font
                                font.pointSize: Theme.fontSize
                            }
                        }
                    }
                }
            }
        }

        // the keys, under the grid
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: grid.bottom
            anchors.topMargin: Theme.gap * 2
            spacing: Theme.gapLg
            opacity: root.open ? 0.85 : 0
            Behavior on opacity {
                NumberAnimation { duration: Theme.slow }
            }
            Repeater {
                model: [
                    { keys: "h j k l", label: "pick" },
                    { keys: "1-9", label: "jump" },
                    { keys: "Enter", label: "go" },
                    { keys: "drag", label: "move a window" },
                    { keys: "Esc", label: "close" }
                ]
                Row {
                    required property var modelData
                    spacing: 6
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: cap.implicitWidth + 12
                        height: cap.implicitHeight + 6
                        radius: Theme.innerRadius
                        color: Theme.alpha(Theme.surface, 0.9)
                        border.width: Theme.borderWidth
                        border.color: Theme.cardBorder
                        Text {
                            id: cap
                            anchors.centerIn: parent
                            text: modelData.keys
                            color: Theme.foreground
                            font.family: Theme.font
                            font.pointSize: Theme.popupFontSize - 2
                            font.bold: true
                        }
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: modelData.label
                        color: Theme.subtext
                        font.family: Theme.font
                        font.pointSize: Theme.popupFontSize - 2
                    }
                }
            }
        }
    }
}
