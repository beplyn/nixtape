pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// File shelf: files dropped on the island wait to be dragged out again. Only paths are
// kept (on disk); files that went away drop off.
Singleton {
    id: root

    // [{ path, name, image }], newest last
    property var items: []
    property bool loaded: false

    readonly property var imageTypes: ["png", "jpg", "jpeg", "webp", "gif", "bmp", "svg", "avif"]

    function entry(path) {
        const name = path.split("/").pop()
        const ext = name.includes(".") ? name.split(".").pop().toLowerCase() : ""
        return { path, name, image: root.imageTypes.includes(ext) }
    }

    // file:// urls (or paths), as a drop gives them
    function add(urls) {
        const next = root.items.slice()
        for (const u of urls) {
            let p = String(u)
            if (p.startsWith("file://")) p = decodeURIComponent(p.slice(7))
            if (!p.startsWith("/") || next.some(i => i.path === p)) continue
            next.push(root.entry(p))
        }
        root.items = next
        save()
    }
    function remove(path) {
        root.items = root.items.filter(i => i.path !== path)
        save()
    }
    function clear() {
        root.items = []
        save()
    }
    function uri(path) {
        return "file://" + path.split("/").map(encodeURIComponent).join("/")
    }

    function save() {
        if (root.loaded) store.setText(JSON.stringify(root.items.map(i => i.path)))
    }

    FileView {
        id: store
        path: Quickshell.statePath("shelf.json")
        atomicWrites: true
        printErrors: false
        onLoaded: {
            try {
                root.items = JSON.parse(text()).map(p => root.entry(p))
            } catch (e) {}
            root.loaded = true
            prune.running = root.items.length > 0
        }
        onLoadFailed: root.loaded = true
    }

    // those still there after a restart
    Process {
        id: prune
        command: ["sh", "-c", "for f; do [ -e \"$f\" ] && printf '%s\\n' \"$f\"; done", "sh"].concat(root.items.map(i => i.path))
        stdout: StdioCollector {
            onStreamFinished: {
                const there = text.split("\n").filter(l => l !== "")
                root.items = root.items.filter(i => there.includes(i.path))
                root.save()
            }
        }
    }

    IpcHandler {
        target: "shelf"
        function add(path: string): void { root.add([path]) }
        function clear(): void { root.clear() }
    }
}
