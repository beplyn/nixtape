pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.services

// Super+T: the layouts side by side, previewed with this workspace's windows; picks one
// for the focused workspace only (a workspace rule, reset by reload). Its settings sit
// below. Fades out unless hovered.
Scope {
    id: root

    readonly property var layouts: [
        { name: "scrolling", title: "Scrolling", hint: "columns in a row" },
        { name: "dwindle", title: "Dwindle", hint: "each window splits the last" },
        { name: "master", title: "Master", hint: "one big, the rest stacked" }
    ]
    property string current: ""
    property int workspace: -1
    // master:orientation and scrolling:column_width on the focused workspace
    property string orientation: "left"
    property real columnWidth: 0.5
    // picks per workspace id; others use the global values
    property var orientations: ({})
    property var columnWidths: ({})
    property bool open: false

    // focused workspace's windows for the previews (1 to 4)
    readonly property int windows: Math.max(1, Math.min(4,
        Wm.windowsOn(Hyprland.focusedWorkspace).filter(t => !(t.lastIpcObject?.floating ?? false)).length))

    function hypr(lua) {
        if (root.workspace >= 0) Quickshell.execDetached([Theme.bin.hyprctl, "eval", lua])
    }
    function apply(name) {
        root.current = name
        root.hypr("hl.workspace_rule({ workspace = \"" + root.workspace + "\", layout = \"" + name + "\" })")
        hide.restart()
    }
    // resent layout, so the workspace is laid out again
    function setOrientation(o) {
        root.orientation = o
        root.orientations[root.workspace] = o
        root.hypr("hl.workspace_rule({ workspace = \"" + root.workspace + "\", layout = \"" + root.current
            + "\", layout_opts = { orientation = \"" + o + "\" } })")
        hide.restart()
    }
    // new columns only, like the global option (haku/binds.lua)
    function setColumnWidth(w) {
        root.columnWidth = w
        root.columnWidths[root.workspace] = w
        root.hypr("haku_column_width(" + root.workspace + ", " + w + ")")
        hide.restart()
    }

    // shown: next layout; showing: the one after
    function next() {
        if (!root.open) {
            read.next = true
            if (!read.running) read.running = true
            return
        }
        const i = root.layouts.findIndex(l => l.name === root.current)
        root.apply(root.layouts[(i + 1) % root.layouts.length].name)
    }

    Process {
        id: read
        property bool next: false
        // JSON per line: focused workspace, then options
        command: ["sh", "-c", [Theme.bin.hyprctl + " activeworkspace -j | tr -d '\\n'; echo"]
            .concat(["master:orientation", "scrolling:column_width"]
                .map(o => Theme.bin.hyprctl + " getoption " + o + " -j")).join("; ")]
        stdout: StdioCollector {
            onStreamFinished: {
                for (const line of text.split("\n")) {
                    try {
                        const o = JSON.parse(line)
                        if (o.tiledLayout !== undefined) {
                            root.current = o.tiledLayout
                            root.workspace = o.id
                        }
                        else if (o.option === "master:orientation") root.orientation = o.str
                        else if (o.option === "scrolling:column_width") root.columnWidth = o.float
                    } catch (e) {}
                }
                root.orientation = root.orientations[root.workspace] ?? root.orientation
                root.columnWidth = root.columnWidths[root.workspace] ?? root.columnWidth
                root.open = true
                if (read.next) {
                    read.next = false
                    const i = root.layouts.findIndex(l => l.name === root.current)
                    root.apply(root.layouts[(i + 1) % root.layouts.length].name)
                }
                hide.restart()
            }
        }
    }

    Timer {
        id: hide
        interval: 1800
        onTriggered: {
            if (hover.hovered) restart()
            else root.open = false
        }
    }

    // focus moved while showing: show its layout
    Connections {
        target: Hyprland
        function onFocusedWorkspaceChanged() {
            if (root.open && !read.running) read.running = true
        }
        // a reload drops the rules and haku_column_width's table
        function onRawEvent(event) {
            if (event.name === "configreloaded") {
                root.orientations = {}
                root.columnWidths = {}
            }
        }
    }

    IpcHandler {
        target: "layouts"
        function next(): void { root.next() }
        function open(): void {
            if (!read.running) read.running = true
        }
    }

    // a layout's tiles in a w×h box, for n windows
    function tiles(kind, n, w, h) {
        const g = 4
        const out = []
        if (kind === "dwindle") {
            let r = { x: 0, y: 0, w, h }
            for (let i = 0; i < n; i++) {
                if (i === n - 1) { out.push(r); break }
                if (r.w >= r.h) {
                    out.push({ x: r.x, y: r.y, w: r.w / 2 - g / 2, h: r.h })
                    r = { x: r.x + r.w / 2 + g / 2, y: r.y, w: r.w / 2 - g / 2, h: r.h }
                } else {
                    out.push({ x: r.x, y: r.y, w: r.w, h: r.h / 2 - g / 2 })
                    r = { x: r.x, y: r.y + r.h / 2 + g / 2, w: r.w, h: r.h / 2 - g / 2 }
                }
            }
        } else if (kind === "master") {
            if (n === 1) return [{ x: 0, y: 0, w, h }]
            const o = root.orientation
            const f = 0.55
            const stack = n - 1
            if (o === "top" || o === "bottom") {
                const mh = h * f - g / 2
                const my = o === "top" ? 0 : h - mh
                out.push({ x: 0, y: my, w, h: mh })
                const sy = o === "top" ? mh + g : 0
                const sw = (w - g * (stack - 1)) / stack
                for (let i = 0; i < stack; i++) out.push({ x: i * (sw + g), y: sy, w: sw, h: h - mh - g })
            } else if (o === "center" && stack >= 2) {
                const mw = w * 0.5
                out.push({ x: (w - mw) / 2, y: 0, w: mw, h })
                const side = (w - mw) / 2 - g
                const left = Math.floor(stack / 2), right = stack - left
                for (let i = 0; i < right; i++) {
                    const sh = (h - g * (right - 1)) / right
                    out.push({ x: (w + mw) / 2 + g, y: i * (sh + g), w: side, h: sh })
                }
                for (let i = 0; i < left; i++) {
                    const sh = (h - g * (left - 1)) / left
                    out.push({ x: 0, y: i * (sh + g), w: side, h: sh })
                }
            } else {
                const mw = w * f - g / 2
                const mx = o === "right" ? w - mw : 0
                out.push({ x: mx, y: 0, w: mw, h })
                const sx = o === "right" ? 0 : mw + g
                const sh = (h - g * (stack - 1)) / stack
                for (let i = 0; i < stack; i++) out.push({ x: sx, y: i * (sh + g), w: w - mw - g, h: sh })
            }
        } else {
            // column_width columns, the focused (last) in view, the rest off the left
            const cw = Math.max(w * root.columnWidth - g, 12)
            for (let i = 0; i < n; i++) {
                const x = w - (n - i) * (cw + g) + g
                out.push({ x, y: 0, w: cw, h })
            }
        }
        return out
    }

    PanelWindow {
        id: win

        visible: root.open || fade.running
        screen: Panels.focusedScreen
        anchors.top: true
        margins.top: Math.round(screen ? screen.height * 0.28 : 300)
        implicitWidth: card.width + 40
        implicitHeight: card.height + 40
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.namespace: "haku-layouts"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        HoverHandler {
            id: hover
        }

        Rectangle {
            id: card
            anchors.centerIn: parent
            width: body.implicitWidth + Theme.padLg * 2
            height: body.implicitHeight + Theme.padLg * 2
            radius: Theme.radius
            color: Theme.barColor
            border.width: Theme.borderWidth
            border.color: Theme.alpha(Theme.accent, 0.35)

            opacity: root.open ? 1 : 0
            scale: root.open ? 1 : 0.96
            Behavior on opacity {
                NumberAnimation { id: fade; duration: Theme.slow; easing.type: Easing.OutCubic }
            }
            Behavior on scale {
                NumberAnimation { duration: Theme.slow; easing.type: Easing.OutCubic }
            }

            ColumnLayout {
                id: body
                anchors.centerIn: parent
                spacing: Theme.gapMd

                RowLayout {
                    spacing: Theme.gapMd

                    Repeater {
                        model: root.layouts

                        Rectangle {
                            id: opt
                            required property var modelData
                            readonly property bool active: root.current === modelData.name
                            implicitWidth: 196
                            implicitHeight: col.implicitHeight + Theme.padMd * 2
                            radius: Theme.radius - 4
                            color: optArea.containsMouse ? Theme.hover : opt.active ? Theme.alpha(Theme.accent, 0.14) : Theme.track
                            border.width: opt.active ? Theme.borderWidth : 0
                            border.color: Theme.accent
                            Behavior on color {
                                ColorAnimation { duration: Theme.fast }
                            }

                            ColumnLayout {
                                id: col
                                anchors.fill: parent
                                anchors.margins: Theme.padMd
                                spacing: Theme.gapSm

                                Rectangle {
                                    id: screenBox
                                    Layout.fillWidth: true
                                    implicitHeight: width * 9 / 16
                                    radius: 6
                                    color: Theme.alpha(Theme.background, 0.6)
                                    clip: true

                                    Item {
                                        id: area
                                        anchors.fill: parent
                                        anchors.margins: 6

                                        Repeater {
                                            model: root.tiles(opt.modelData.name, root.windows, area.width, area.height)
                                            Rectangle {
                                                required property var modelData
                                                required property int index
                                                x: modelData.x
                                                y: modelData.y
                                                width: modelData.w
                                                height: modelData.h
                                                radius: 4
                                                color: Theme.alpha(opt.active ? Theme.accent : Theme.subtext,
                                                    opt.modelData.name === "scrolling" && index < root.windows - 1 ? 0.18 : 0.3)
                                                border.width: 1
                                                border.color: Theme.alpha(opt.active ? Theme.accent : Theme.subtext, 0.6)
                                                Behavior on x { NumberAnimation { duration: Theme.slow; easing.type: Easing.OutCubic } }
                                                Behavior on width { NumberAnimation { duration: Theme.slow; easing.type: Easing.OutCubic } }
                                            }
                                        }
                                    }
                                }

                                Text {
                                    text: opt.modelData.title
                                    color: opt.active ? Theme.foreground : Theme.subtext
                                    font.family: Theme.font
                                    font.pointSize: Theme.popupFontSize
                                    font.bold: opt.active
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: opt.modelData.hint
                                    elide: Text.ElideRight
                                    color: Theme.muted
                                    font.family: Theme.font
                                    font.pointSize: Theme.micro
                                }
                            }

                            MouseArea {
                                id: optArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.apply(opt.modelData.name)
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    visible: root.current === "master" || root.current === "scrolling"
                    spacing: Theme.gapSm

                    Text {
                        text: root.current === "master" ? "Master on the" : "New columns"
                        color: Theme.muted
                        font.family: Theme.font
                        font.pointSize: Theme.popupFontSize - 1
                        Layout.rightMargin: Theme.gapSm
                    }
                    Repeater {
                        model: root.current === "master"
                            ? [{ label: "left", value: "left" }, { label: "top", value: "top" },
                               { label: "right", value: "right" }, { label: "center", value: "center" }]
                            : [{ label: "⅓", value: 1 / 3 }, { label: "½", value: 0.5 },
                               { label: "⅔", value: 2 / 3 }, { label: "full", value: 1 }]

                        Rectangle {
                            id: chip
                            required property var modelData
                            readonly property bool on: root.current === "master"
                                ? root.orientation === modelData.value
                                : Math.abs(root.columnWidth - modelData.value) < 0.01
                            implicitWidth: Math.max(48, chipText.implicitWidth + Theme.padMd * 2)
                            implicitHeight: 30
                            radius: height / 2
                            color: chipArea.containsMouse ? Theme.hover : chip.on ? Theme.alpha(Theme.accent, 0.22) : Theme.track
                            border.width: chip.on ? Theme.borderWidth : 0
                            border.color: Theme.accent
                            Text {
                                id: chipText
                                anchors.centerIn: parent
                                text: chip.modelData.label
                                color: chip.on ? Theme.foreground : Theme.subtext
                                font.family: Theme.font
                                font.pointSize: Theme.popupFontSize - 1
                            }
                            MouseArea {
                                id: chipArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.current === "master" ? root.setOrientation(chip.modelData.value)
                                                                     : root.setColumnWidth(chip.modelData.value)
                            }
                        }
                    }
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: "Super+T for the next · click to pick"
                    color: Theme.muted
                    font.family: Theme.font
                    font.pointSize: Theme.micro
                }
            }
        }
    }
}
