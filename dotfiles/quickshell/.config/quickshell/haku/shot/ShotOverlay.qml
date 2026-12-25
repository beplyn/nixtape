pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.services

// Screenshot editor on the frozen focused screen. Drag a region (click a window, or
// Enter for the whole screen), then draw.
//   v select / move   p pen   a arrow   r box   h highlighter   t text   b redact
//   1-6 colour   [ ] thinner, thicker   Ctrl+Z undo
//   Enter, Ctrl+C or Ctrl+S: save to ~/Pictures/Screenshots and copy   Esc: drop it
// Corner and side handles resize the region with any tool.
Scope {
    Loader {
        active: Shot.active
        sourceComponent: PanelWindow {
            id: win

            screen: Quickshell.screens.find(s => s.name === Shot.output) ?? null
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            exclusionMode: ExclusionMode.Ignore
            color: "black"
            WlrLayershell.namespace: "haku-shot"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            readonly property string source: "file://" + Shot.file + "?" + Shot.stamp

            property rect sel: Qt.rect(0, 0, 0, 0)
            readonly property bool hasSel: sel.width >= 4 && sel.height >= 4
            property string tool: "select"
            readonly property var palette: [Theme.red, Theme.yellow, Theme.green, Theme.blue, Theme.accent, "#ffffff"]
            property color colour: palette[0]
            property int thickness: 4
            // strokes: [{ tool, colour, width, pts: [{x, y}], text }], screen pixels
            property var shapes: []
            property var current: null
            // current press: "new" | "move" | "resize" | "draw" | ""
            property string drag: ""
            property point origin
            property rect startSel
            property string edges: ""     // l, r, t, b being resized
            // text being typed (tool t) and its place
            property point textAt
            property bool typing: false

            readonly property var tools: [
                { id: "select", glyph: "󰆾", key: "V", name: "Select" },
                { id: "pen", glyph: "󰏪", key: "P", name: "Pen" },
                { id: "arrow", glyph: "󰁜", key: "A", name: "Arrow" },
                { id: "rect", glyph: "󰝤", key: "R", name: "Box" },
                { id: "marker", glyph: "󰸱", key: "H", name: "Highlighter" },
                { id: "text", glyph: "󰊄", key: "T", name: "Text" },
                { id: "redact", glyph: "󰈉", key: "B", name: "Redact" }
            ]

            function norm(a, b) {
                return Qt.rect(Math.min(a.x, b.x), Math.min(a.y, b.y), Math.abs(a.x - b.x), Math.abs(a.y - b.y))
            }
            function inside(p, r) {
                return p.x >= r.x && p.y >= r.y && p.x <= r.x + r.width && p.y <= r.y + r.height
            }
            // sides of the region within grab reach of a point
            function edgesAt(p) {
                if (!hasSel) return ""
                const g = 10
                const inX = p.x > sel.x - g && p.x < sel.x + sel.width + g
                const inY = p.y > sel.y - g && p.y < sel.y + sel.height + g
                if (!inX || !inY) return ""
                let e = ""
                if (Math.abs(p.x - sel.x) < g) e += "l"
                if (Math.abs(p.x - sel.x - sel.width) < g) e += "r"
                if (Math.abs(p.y - sel.y) < g) e += "t"
                if (Math.abs(p.y - sel.y - sel.height) < g) e += "b"
                return e
            }
            function clampSel(r) {
                const x = Math.max(0, Math.min(r.x, width - r.width))
                const y = Math.max(0, Math.min(r.y, height - r.height))
                return Qt.rect(Math.round(x), Math.round(y), Math.round(Math.min(r.width, width)), Math.round(Math.min(r.height, height)))
            }
            function setTool(t) {
                commitText()
                tool = t
            }
            function commitText() {
                if (!typing) return
                if (textInput.text.trim() !== "")
                    shapes = shapes.concat([{ tool: "text", colour: colour, width: thickness, pts: [textAt], text: textInput.text }])
                textInput.text = ""
                typing = false
                keys.forceActiveFocus()
                ink.requestPaint()
            }
            function undo() {
                if (typing) { textInput.text = ""; typing = false; keys.forceActiveFocus(); return }
                shapes = shapes.slice(0, -1)
                ink.requestPaint()
            }
            function save() {
                commitText()
                if (!hasSel) sel = Qt.rect(0, 0, width, height)
                // one frame for the stage to settle, then out
                Qt.callLater(() => Shot.save(stage))
            }

            // --- the frozen screen, dimmed outside the region --------------------------
            Image {
                anchors.fill: parent
                source: win.source
                cache: false
                smooth: false
            }
            Rectangle {
                anchors.fill: parent
                color: Qt.rgba(0, 0, 0, win.hasSel ? 0.5 : 0.3)
            }

            // the region: undimmed screen plus drawing. This item is what's saved, so
            // handles and toolbar live elsewhere
            Item {
                id: stage
                x: win.sel.x
                y: win.sel.y
                width: Math.max(1, win.sel.width)
                height: Math.max(1, win.sel.height)
                visible: win.hasSel
                clip: true

                Image {
                    x: -stage.x
                    y: -stage.y
                    width: win.width
                    height: win.height
                    source: win.source
                    cache: false
                    smooth: false
                }
                Canvas {
                    id: ink
                    x: -stage.x
                    y: -stage.y
                    width: win.width
                    height: win.height
                    renderStrategy: Canvas.Cooperative

                    function stroke(ctx, s) {
                        const p = s.pts
                        ctx.save()
                        ctx.strokeStyle = s.colour
                        ctx.fillStyle = s.colour
                        ctx.lineWidth = s.width
                        ctx.lineCap = "round"
                        ctx.lineJoin = "round"
                        if (s.tool === "pen" || s.tool === "marker") {
                            if (s.tool === "marker") {
                                ctx.globalAlpha = 0.35
                                ctx.lineWidth = s.width * 5
                                ctx.lineCap = "square"
                            }
                            ctx.beginPath()
                            ctx.moveTo(p[0].x, p[0].y)
                            for (let i = 1; i < p.length; i++) ctx.lineTo(p[i].x, p[i].y)
                            if (p.length === 1) ctx.lineTo(p[0].x + 0.1, p[0].y)
                            ctx.stroke()
                        } else if (s.tool === "arrow" && p.length > 1) {
                            const a = p[0], b = p[p.length - 1]
                            const ang = Math.atan2(b.y - a.y, b.x - a.x)
                            const head = s.width * 3 + 10
                            ctx.beginPath()
                            ctx.moveTo(a.x, a.y)
                            ctx.lineTo(b.x - Math.cos(ang) * head * 0.6, b.y - Math.sin(ang) * head * 0.6)
                            ctx.stroke()
                            ctx.beginPath()
                            ctx.moveTo(b.x, b.y)
                            ctx.lineTo(b.x - head * Math.cos(ang - 0.45), b.y - head * Math.sin(ang - 0.45))
                            ctx.lineTo(b.x - head * Math.cos(ang + 0.45), b.y - head * Math.sin(ang + 0.45))
                            ctx.closePath()
                            ctx.fill()
                        } else if ((s.tool === "rect" || s.tool === "redact") && p.length > 1) {
                            const r = win.norm(p[0], p[p.length - 1])
                            if (s.tool === "redact") {
                                ctx.fillStyle = "#000000"
                                ctx.fillRect(r.x, r.y, r.width, r.height)
                            } else {
                                ctx.strokeRect(r.x, r.y, r.width, r.height)
                            }
                        } else if (s.tool === "text") {
                            const size = s.width * 4 + 12
                            ctx.font = "bold " + size + "px '" + Theme.font + "'"
                            ctx.textBaseline = "top"
                            // dark edge, readable on anything
                            ctx.lineWidth = Math.max(2, size / 8)
                            ctx.strokeStyle = "rgba(0,0,0,0.6)"
                            s.text.split("\n").forEach((line, i) => {
                                ctx.strokeText(line, p[0].x, p[0].y + i * size * 1.2)
                                ctx.fillText(line, p[0].x, p[0].y + i * size * 1.2)
                            })
                        }
                        ctx.restore()
                    }

                    onPaint: {
                        const ctx = getContext("2d")
                        ctx.reset()
                        for (const s of win.shapes) stroke(ctx, s)
                        if (win.current) stroke(ctx, win.current)
                    }
                }
            }

            // --- the region's frame, size and handles -------------------------------------
            Rectangle {
                visible: win.hasSel
                x: win.sel.x - 1
                y: win.sel.y - 1
                width: win.sel.width + 2
                height: win.sel.height + 2
                color: "transparent"
                border.width: 2
                border.color: Theme.accent
            }
            Repeater {
                model: win.hasSel ? [[0, 0], [0.5, 0], [1, 0], [0, 0.5], [1, 0.5], [0, 1], [0.5, 1], [1, 1]] : []
                Rectangle {
                    required property var modelData
                    x: win.sel.x + win.sel.width * modelData[0] - 5
                    y: win.sel.y + win.sel.height * modelData[1] - 5
                    width: 10
                    height: 10
                    radius: 5
                    color: Theme.accent
                    border.width: 2
                    border.color: Theme.background
                }
            }
            Rectangle {
                visible: win.hasSel
                x: win.sel.x
                y: win.sel.y > 30 ? win.sel.y - 28 : win.sel.y + 6
                width: sizeText.implicitWidth + 14
                height: 22
                radius: 6
                color: Theme.alpha(Theme.background, 0.85)
                Text {
                    id: sizeText
                    anchors.centerIn: parent
                    text: Math.round(win.sel.width) + " × " + Math.round(win.sel.height)
                    color: Theme.foreground
                    font.family: Theme.font
                    font.features: Theme.numeric
                    font.pointSize: Theme.popupFontSize - 2
                }
            }

            // --- the pointer ---------------------------------------------------------------
            MouseArea {
                id: mouse
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: {
                    if (win.drag === "move") return Qt.ClosedHandCursor
                    const e = win.drag === "resize" ? win.edges : win.edgesAt(Qt.point(mouseX, mouseY))
                    if (e === "lt" || e === "rb") return Qt.SizeFDiagCursor
                    if (e === "rt" || e === "lb") return Qt.SizeBDiagCursor
                    if (e === "l" || e === "r") return Qt.SizeHorCursor
                    if (e === "t" || e === "b") return Qt.SizeVerCursor
                    if (!win.hasSel) return Qt.CrossCursor
                    if (win.tool === "select") return win.inside(Qt.point(mouseX, mouseY), win.sel) ? Qt.OpenHandCursor : Qt.CrossCursor
                    if (win.tool === "text") return Qt.IBeamCursor
                    return Qt.CrossCursor
                }

                onPressed: m => {
                    // right click: undo, or out when nothing to undo
                    if (m.button === Qt.RightButton) {
                        if (win.typing || win.shapes.length > 0) win.undo()
                        else if (win.hasSel) win.sel = Qt.rect(0, 0, 0, 0)
                        else Shot.cancel()
                        return
                    }
                    win.commitText()
                    const p = Qt.point(m.x, m.y)
                    win.origin = p
                    win.startSel = win.sel
                    const e = win.edgesAt(p)
                    if (e !== "") {
                        win.drag = "resize"
                        win.edges = e
                    } else if (!win.hasSel || (win.tool === "select" && !win.inside(p, win.sel))) {
                        win.drag = "new"
                    } else if (win.tool === "select") {
                        win.drag = "move"
                    } else if (win.tool === "text") {
                        win.textAt = p
                        win.typing = true
                        textInput.forceActiveFocus()
                    } else {
                        win.drag = "draw"
                        win.current = { tool: win.tool, colour: String(win.colour), width: win.thickness, pts: [p] }
                        ink.requestPaint()
                    }
                }
                onPositionChanged: m => {
                    const p = Qt.point(Math.max(0, Math.min(win.width, m.x)), Math.max(0, Math.min(win.height, m.y)))
                    if (win.drag === "new") {
                        win.sel = win.norm(win.origin, p)
                    } else if (win.drag === "move") {
                        win.sel = win.clampSel(Qt.rect(win.startSel.x + p.x - win.origin.x, win.startSel.y + p.y - win.origin.y,
                            win.startSel.width, win.startSel.height))
                    } else if (win.drag === "resize") {
                        let l = win.startSel.x, t = win.startSel.y
                        let r = l + win.startSel.width, b = t + win.startSel.height
                        const dx = p.x - win.origin.x, dy = p.y - win.origin.y
                        if (win.edges.includes("l")) l += dx
                        if (win.edges.includes("r")) r += dx
                        if (win.edges.includes("t")) t += dy
                        if (win.edges.includes("b")) b += dy
                        win.sel = win.norm(Qt.point(l, t), Qt.point(r, b))
                    } else if (win.drag === "draw" && win.current) {
                        const c = win.current
                        if (c.tool === "pen" || c.tool === "marker") c.pts.push(p)
                        else c.pts = [c.pts[0], p]
                        ink.requestPaint()
                    }
                }
                onReleased: m => {
                    if (m.button === Qt.RightButton) return
                    const was = win.drag
                    win.drag = ""
                    if (was === "new") {
                        // click, not drag: the window under it, else nothing
                        if (!win.hasSel) {
                            const w = Shot.windowAt(m.x, m.y)
                            win.sel = w ? win.clampSel(Qt.rect(w.x, w.y, w.width, w.height)) : Qt.rect(0, 0, 0, 0)
                        }
                        // first region: straight to drawing
                        if (win.hasSel && win.tool === "select" && win.shapes.length === 0 && win.startSel.width === 0) win.tool = "pen"
                    } else if (was === "draw" && win.current) {
                        win.shapes = win.shapes.concat([win.current])
                        win.current = null
                        ink.requestPaint()
                    }
                }
                onDoubleClicked: m => {
                    if (m.button === Qt.LeftButton && win.tool === "select" && win.inside(Qt.point(m.x, m.y), win.sel)) win.save()
                }
            }

            // --- text being typed (tool t) ---------------------------------------------------------
            TextEdit {
                id: textInput
                visible: win.typing
                x: win.textAt.x
                y: win.textAt.y
                color: win.colour
                font.family: Theme.font
                font.bold: true
                font.pixelSize: win.thickness * 4 + 12
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: -4
                    z: -1
                    color: "transparent"
                    border.width: 1
                    border.color: Theme.alpha(Theme.foreground, 0.5)
                    radius: 4
                }
                // Enter places, Shift+Enter newline, Esc drops
                Keys.onPressed: event => {
                    if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && !(event.modifiers & Qt.ShiftModifier)) {
                        win.commitText()
                        event.accepted = true
                    } else if (event.key === Qt.Key_Escape) {
                        textInput.text = ""
                        win.typing = false
                        keys.forceActiveFocus()
                        event.accepted = true
                    }
                }
            }

            // --- toolbar, under the region (over it when there's no room) ----------------------------
            Rectangle {
                id: bar
                visible: win.hasSel && win.drag === ""
                readonly property real below: win.sel.y + win.sel.height + 12
                x: Math.max(8, Math.min(win.width - width - 8, win.sel.x + win.sel.width / 2 - width / 2))
                y: below + height + 8 < win.height ? below : Math.max(8, win.sel.y - height - 12 > 8 ? win.sel.y - height - 12 : win.sel.y + win.sel.height - height - 12)
                width: barRow.implicitWidth + 12
                height: 48
                radius: height / 2
                color: Theme.alpha(Theme.background, 0.92)
                border.width: 1
                border.color: Theme.alpha(Theme.accent, 0.4)

                RowLayout {
                    id: barRow
                    anchors.centerIn: parent
                    spacing: 4

                    Repeater {
                        model: win.tools
                        Rectangle {
                            id: t
                            required property var modelData
                            readonly property bool on: win.tool === modelData.id
                            implicitWidth: 36
                            implicitHeight: 36
                            radius: 18
                            color: on ? Theme.alpha(Theme.accent, 0.25) : tArea.containsMouse ? Theme.hover : "transparent"
                            Text {
                                anchors.centerIn: parent
                                text: t.modelData.glyph
                                color: t.on ? Theme.accent : Theme.foreground
                                font.family: Theme.font
                                font.pointSize: Theme.iconSm
                            }
                            MouseArea {
                                id: tArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: win.setTool(t.modelData.id)
                            }
                            // name and key on hover
                            Rectangle {
                                visible: tArea.containsMouse
                                anchors.bottom: parent.top
                                anchors.bottomMargin: 8
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: tip.implicitWidth + 12
                                height: 22
                                radius: 6
                                color: Theme.alpha(Theme.background, 0.95)
                                Text {
                                    id: tip
                                    anchors.centerIn: parent
                                    text: t.modelData.name + "  " + t.modelData.key
                                    color: Theme.foreground
                                    font.family: Theme.font
                                    font.pointSize: Theme.popupFontSize - 2
                                }
                            }
                        }
                    }

                    Rectangle { implicitWidth: 1; implicitHeight: 24; color: Theme.alpha(Theme.foreground, 0.2) }

                    Repeater {
                        model: win.palette
                        Rectangle {
                            id: sw
                            required property var modelData
                            implicitWidth: 22
                            implicitHeight: 22
                            radius: 11
                            color: modelData
                            border.width: Qt.colorEqual(win.colour, modelData) ? 3 : 1
                            border.color: Qt.colorEqual(win.colour, modelData) ? Theme.foreground : Theme.alpha(Theme.background, 0.6)
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: win.colour = sw.modelData
                            }
                        }
                    }

                    // stroke width as a dot; click for the next
                    Rectangle {
                        implicitWidth: 36
                        implicitHeight: 36
                        radius: 18
                        color: widthArea.containsMouse ? Theme.hover : "transparent"
                        Rectangle {
                            anchors.centerIn: parent
                            width: win.thickness + 2
                            height: width
                            radius: width / 2
                            color: win.colour
                        }
                        MouseArea {
                            id: widthArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: win.thickness = win.thickness >= 12 ? 2 : win.thickness + 2
                        }
                    }

                    Rectangle { implicitWidth: 1; implicitHeight: 24; color: Theme.alpha(Theme.foreground, 0.2) }

                    Repeater {
                        model: [
                            { glyph: "󰕌", act: () => win.undo(), tint: Theme.foreground },
                            { glyph: "󰅖", act: () => Shot.cancel(), tint: Theme.red },
                            { glyph: "󰆏", act: () => win.save(), tint: Theme.green }
                        ]
                        Rectangle {
                            id: act
                            required property var modelData
                            implicitWidth: 36
                            implicitHeight: 36
                            radius: 18
                            color: actArea.containsMouse ? Theme.hover : "transparent"
                            Text {
                                anchors.centerIn: parent
                                text: act.modelData.glyph
                                color: act.modelData.tint
                                font.family: Theme.font
                                font.pointSize: Theme.iconSm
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

            // --- what to do, before there's a region -----------------------------------------------
            Rectangle {
                visible: !win.hasSel && win.drag === ""
                anchors.horizontalCenter: parent.horizontalCenter
                y: 60
                width: hint.implicitWidth + 32
                height: 40
                radius: 20
                color: Theme.alpha(Theme.background, 0.88)
                Text {
                    id: hint
                    anchors.centerIn: parent
                    text: "Drag a region  ·  click a window  ·  Enter: the whole screen  ·  Esc: cancel"
                    color: Theme.foreground
                    font.family: Theme.font
                    font.pointSize: Theme.popupFontSize
                }
            }

            Item {
                id: keys
                focus: true
                Component.onCompleted: forceActiveFocus()
                Keys.onPressed: event => {
                    const ctrl = event.modifiers & Qt.ControlModifier
                    const k = event.key
                    if (k === Qt.Key_Escape) Shot.cancel()
                    else if (k === Qt.Key_Return || k === Qt.Key_Enter || (ctrl && (k === Qt.Key_C || k === Qt.Key_S))) win.save()
                    else if (ctrl && k === Qt.Key_Z) win.undo()
                    else if (k === Qt.Key_V || k === Qt.Key_S) win.setTool("select")
                    else if (k === Qt.Key_P) win.setTool("pen")
                    else if (k === Qt.Key_A) win.setTool("arrow")
                    else if (k === Qt.Key_R) win.setTool("rect")
                    else if (k === Qt.Key_H) win.setTool("marker")
                    else if (k === Qt.Key_T) win.setTool("text")
                    else if (k === Qt.Key_B) win.setTool("redact")
                    else if (k >= Qt.Key_1 && k <= Qt.Key_6) win.colour = win.palette[k - Qt.Key_1]
                    else if (k === Qt.Key_BracketLeft) win.thickness = Math.max(2, win.thickness - 2)
                    else if (k === Qt.Key_BracketRight) win.thickness = Math.min(16, win.thickness + 2)
                    else return
                    event.accepted = true
                }
            }
        }
    }
}
