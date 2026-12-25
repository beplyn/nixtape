pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// cliphist history and pins via `clipboard`, loaded when the panel opens
Singleton {
    id: root

    // [{ store, id, preview, kind, ... }], newest first
    property var history: []
    property var pinned: []

    // pin previews, to mark pinned entries in history
    readonly property var pinnedPreviews: {
        const m = {}
        for (const e of pinned) m[e.preview] = e.id
        return m
    }

    function isPinned(entry) {
        return entry.store === "pinned" || pinnedPreviews[entry.preview] !== undefined
    }

    // an entry's kind from its preview; images carry their size
    function classify(preview) {
        const img = preview.match(/^\[\[ binary data (.+) (\w+) (\d+)x(\d+) \]\]$/)
        if (img) return { kind: "image", size: img[1], ext: img[2], width: +img[3], height: +img[4] }
        if (/^\[\[ binary data .* \]\]$/.test(preview)) return { kind: "binary" }
        if (/^#(?:[0-9a-f]{3,4}|[0-9a-f]{6}|[0-9a-f]{8})$/i.test(preview)) return { kind: "color" }
        if (/^(?:https?|ftp|file):\/\/\S+$/i.test(preview)) return { kind: "link" }
        if (/^[^\s@]+@[^\s@]+\.[a-z]{2,}$/i.test(preview)) return { kind: "email" }
        if (/^(?:~|\.{1,2})?\/\S*$/.test(preview)) return { kind: "path" }
        if (/^[-+]?\d[\d.,_ ]*$/.test(preview)) return { kind: "number" }
        if (/[{};]|=>|::|^\$ |^\s*(?:import|from|const|let|def|fn|function|class|#include)\b/.test(preview)) return { kind: "code" }
        return { kind: "text" }
    }

    function parse(store, text) {
        const out = []
        for (const line of text.split("\n")) {
            const tab = line.indexOf("\t")
            if (tab < 0) continue
            const preview = line.slice(tab + 1)
            out.push(Object.assign({ store: store, id: line.slice(0, tab), key: store + "/" + line.slice(0, tab), preview: preview }, classify(preview)))
        }
        return out
    }

    function refresh() {
        listHistory.running = true
        listPinned.running = true
    }

    function copy(entry) {
        run(["copy", entry.store, entry.id].concat(entry.kind === "image" ? ["image/" + entry.ext] : []))
    }

    function remove(entry) {
        drop(entry)
        run(["delete", entry.store, entry.id])
    }

    function togglePin(entry) {
        const pin = entry.store === "pinned" ? entry.id : pinnedPreviews[entry.preview]
        if (pin !== undefined) {
            pinned = pinned.filter(e => e.id !== pin)
            run(["delete", "pinned", pin])
        } else {
            run(["pin", entry.store, entry.id])
        }
    }

    function wipe(store) {
        if (store === "pinned") pinned = []
        else history = []
        run(["wipe", store])
    }

    function drop(entry) {
        if (entry.store === "pinned") pinned = pinned.filter(e => e.id !== entry.id)
        else history = history.filter(e => e.id !== entry.id)
    }

    // one `clipboard` call at a time, then a reload
    property var queue: []

    function run(args) {
        queue = queue.concat([args])
        next()
    }

    function next() {
        if (action.running || queue.length === 0) return
        action.command = [Theme.bin.clipboard].concat(queue[0])
        queue = queue.slice(1)
        action.running = true
    }

    Process {
        id: action
        onExited: {
            if (root.queue.length > 0) Qt.callLater(root.next)
            else root.refresh()
        }
    }

    Process {
        id: listHistory
        command: [Theme.bin.clipboard, "list", "history"]
        stdout: StdioCollector {
            onStreamFinished: root.history = root.parse("history", text)
        }
    }

    Process {
        id: listPinned
        command: [Theme.bin.clipboard, "list", "pinned"]
        stdout: StdioCollector {
            onStreamFinished: root.pinned = root.parse("pinned", text)
        }
    }

    property var thumbs: ({})
    property var thumbQueue: []
    function thumb(entry) {
        if (!entry || entry.kind !== "image") return ""
        if (thumbs[entry.key] === undefined && !thumbQueue.some(e => e.key === entry.key)) {
            thumbQueue = thumbQueue.concat([entry])
            nextThumb()
        }
        return thumbs[entry.key] ?? ""
    }
    function nextThumb() {
        if (thumbProc.running || thumbQueue.length === 0) return
        const e = thumbQueue[0]
        thumbProc.key = e.key
        thumbProc.command = [Theme.bin.clipboard, "thumb", e.store, e.id, e.ext ?? "png"]
        thumbProc.running = true
    }
    Process {
        id: thumbProc
        property string key: ""
        stdout: StdioCollector {
            onStreamFinished: {
                const t = Object.assign({}, root.thumbs)
                t[thumbProc.key] = text.trim() !== "" ? "file://" + text.trim() : ""
                root.thumbs = t
            }
        }
        onExited: {
            root.thumbQueue = root.thumbQueue.slice(1)
            Qt.callLater(root.nextThumb)
        }
    }
}
