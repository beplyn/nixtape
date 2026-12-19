import QtQuick
import qs.services

// Vimium-style keys for a panel. start() labels everything clickable under `scope`
// that's on screen, and typing a label clicks it; scroll() moves the biggest
// scrollable area showing. Clickable means a
// MouseArea with the pointing-hand cursor (how haku marks its buttons), a
// TapHandler, or an editable text field (which gets the keys instead). A MouseArea
// can opt out with `property bool hint: false`.
//
// A hinted click has no real mouse event: handlers get null for it, so they read
// `m?.button` (a hinted click counts as a left click).
Item {
    id: root

    // what to search; the labels are drawn over this item, which fills the card
    required property Item scope

    readonly property bool active: hints.length > 0
    // a "g" waiting for a second one (gg: to the top)
    property bool pendingG: false

    // [{ label, kind: "click" | "tap" | "focus", target, x, y }]
    property var hints: []
    property string typed: ""

    // home row first, as Vimium does
    readonly property string chars: "sadfjklewcmpgh"

    function start() {
        const found = []
        walk(root.scope, { x: 0, y: 0, width: root.width, height: root.height }, found)
        const labels = makeLabels(found.length)
        found.forEach((h, i) => h.label = labels[i])
        typed = ""
        hints = found
    }

    function stop() {
        hints = []
        typed = ""
    }

    // the key while hints are up: every key is taken, so none reaches the panel
    function key(event) {
        event.accepted = true
        if (event.key === Qt.Key_Escape) {
            stop()
            return
        }
        if (event.key === Qt.Key_Backspace) {
            if (typed === "") stop()
            else typed = typed.slice(0, -1)
            return
        }
        const ch = event.text.toLowerCase()
        if (ch.length !== 1 || !chars.includes(ch)) return
        const next = typed + ch
        const left = hints.filter(h => h.label.startsWith(next))
        if (left.length === 0) return
        const hit = left.find(h => h.label === next)
        if (hit) {
            stop()
            activate(hit)
        } else {
            typed = next
        }
    }

    // Vimium's scroll keys while no hints are up: j/k (and the arrows) a step, d/u
    // half a page, gg/G the top and bottom. True when the key was one of them.
    function scrollKey(event) {
        const g = pendingG
        pendingG = false
        if (event.modifiers & ~(Qt.ShiftModifier | Qt.KeypadModifier)) return false
        const t = event.text
        const page = target => target.height / 2
        if (t === "j" || event.key === Qt.Key_Down) scroll(() => 80)
        else if (t === "k" || event.key === Qt.Key_Up) scroll(() => -80)
        else if (t === "d" || event.key === Qt.Key_PageDown) scroll(page)
        else if (t === "u" || event.key === Qt.Key_PageUp) scroll(f => -page(f))
        else if (t === "G" || event.key === Qt.Key_End) scroll(() => Infinity)
        else if (event.key === Qt.Key_Home || (t === "g" && g)) scroll(() => -Infinity)
        else if (t === "g") pendingG = true
        else return false
        return true
    }

    // `by(flickable)`: how far, in pixels, down positive
    function scroll(by) {
        const f = scrollTarget()
        if (!f) return
        const top = f.originY - f.topMargin
        const bottom = Math.max(top, f.originY + f.contentHeight + f.bottomMargin - f.height)
        glide.stop()
        glide.target = f
        glide.to = Math.max(top, Math.min(bottom, f.contentY + by(f)))
        glide.start()
    }

    NumberAnimation {
        id: glide
        property: "contentY"
        duration: Theme.fast
        easing.type: Easing.OutCubic
    }

    // the biggest on-screen area that has more to show, as Vimium picks
    function scrollTarget() {
        const found = []
        walkScrollables(root.scope, { x: 0, y: 0, width: root.width, height: root.height }, found)
        let best = null
        for (const s of found)
            if (!best || s.area > best.area) best = s
        return best ? best.target : null
    }

    function walkScrollables(item, clipRect, out) {
        if (!item || !item.visible || item.opacity <= 0.01) return
        const shown = intersect(item.mapToItem(root, 0, 0, item.width, item.height), clipRect)
        if (shown.width <= 1 || shown.height <= 1) return
        if ("contentY" in item && "flickableDirection" in item && item.contentHeight > item.height + 1)
            out.push({ target: item, area: shown.width * shown.height })
        const inner = item.clip ? shown : clipRect
        for (let i = 0; i < item.children.length; i++)
            walkScrollables(item.children[i], inner, out)
    }

    function activate(h) {
        if (h.kind === "focus") h.target.forceActiveFocus()
        else if (h.kind === "tap") h.target.tapped(undefined, Qt.LeftButton)
        else h.target.clicked(null)
    }

    // Shortest labels, none a prefix of another: split the first label into one
    // per char until there are enough.
    function makeLabels(n) {
        const queue = [""]
        while (queue.length < n || queue[0] === "") {
            const h = queue.shift()
            for (const c of chars) queue.push(h + c)
        }
        return queue.slice(0, n)
    }

    function intersect(a, b) {
        const x = Math.max(a.x, b.x)
        const y = Math.max(a.y, b.y)
        return {
            x: x,
            y: y,
            width: Math.min(a.x + a.width, b.x + b.width) - x,
            height: Math.min(a.y + a.height, b.y + b.height) - y
        }
    }

    // `clipRect`: the part of the card still showing at this depth, in our coordinates
    function walk(item, clipRect, out) {
        if (!item || !item.visible || item.opacity <= 0.01) return
        const r = item.mapToItem(root, 0, 0, item.width, item.height)
        const shown = intersect(r, clipRect)
        const onScreen = shown.width > 1 && shown.height > 1

        if (onScreen && item.enabled) {
            let kind = ""
            if ("pressAndHoldInterval" in item && item.cursorShape === Qt.PointingHandCursor && item.hint !== false)
                kind = "click"
            else if ("cursorPosition" in item && "readOnly" in item && !item.readOnly)
                kind = "focus"
            if (kind !== "")
                out.push({ label: "", kind: kind, target: item, x: shown.x, y: shown.y })

            for (let i = 0; i < item.resources.length; i++) {
                const o = item.resources[i]
                if (o && "gesturePolicy" in o && "tapCount" in o && o.enabled)
                    out.push({ label: "", kind: "tap", target: o, x: shown.x, y: shown.y })
            }
        }

        const inner = item.clip ? shown : clipRect
        if (item.clip && !onScreen) return
        for (let i = 0; i < item.children.length; i++)
            walk(item.children[i], inner, out)
    }

    component Part: Text {
        color: Theme.background
        font.family: Theme.font
        font.pointSize: Theme.popupFontSize - 1
        font.bold: true
        font.capitalization: Font.AllUppercase
    }

    Repeater {
        model: root.hints

        Rectangle {
            id: tag
            required property var modelData
            readonly property bool matches: modelData.label.startsWith(root.typed)

            required property int index
            x: Math.min(modelData.x, root.width - width)
            y: Math.min(modelData.y, root.height - height)
            // they pop in one after another, and fade out once typing rules them out
            property bool popped: false
            opacity: popped && matches ? 1 : 0
            scale: !popped ? 0.5 : matches ? 1 : 0.8
            visible: opacity > 0.01
            Behavior on opacity {
                NumberAnimation { duration: Theme.quick }
            }
            Behavior on scale {
                NumberAnimation { duration: Theme.fast; easing.type: Easing.OutBack; easing.overshoot: 2 }
            }
            Timer {
                running: true
                interval: Math.min(tag.index * 8, 160)
                onTriggered: tag.popped = true
            }
            implicitWidth: label.implicitWidth + 8
            implicitHeight: label.implicitHeight + 2
            radius: 4
            color: Theme.yellow
            border.width: 1
            border.color: Theme.alpha(Theme.background, 0.6)

            Row {
                id: label
                anchors.centerIn: parent

                // the typed part dimmed, the rest to go in full
                Part {
                    text: root.typed
                    opacity: 0.45
                }
                Part {
                    text: tag.modelData.label.slice(root.typed.length)
                }
            }
        }
    }
}
