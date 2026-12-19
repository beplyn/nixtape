import QtQuick
import qs.services

// Vimium-style link hints over a panel: start() labels everything clickable under
// `scope` that's on screen, and typing a label clicks it. Clickable means a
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

            visible: matches
            x: Math.min(modelData.x, root.width - width)
            y: Math.min(modelData.y, root.height - height)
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
