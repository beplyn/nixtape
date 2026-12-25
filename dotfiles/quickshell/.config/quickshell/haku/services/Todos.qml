pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Todos: open first (newest on top), done ones below until cleared.
Singleton {
    id: root

    // [{ id, text, done, created }]
    property var items: []
    property bool loaded: false

    readonly property var open: items.filter(t => !t.done)
    readonly property var done: items.filter(t => t.done)

    function add(text) {
        const t = (text ?? "").trim()
        if (t === "") return
        items = [{ id: Date.now().toString(36), text: t, done: false, created: Date.now() }].concat(items)
        save()
    }

    function toggle(id) {
        items = items.map(t => t.id === id ? Object.assign({}, t, { done: !t.done }) : t)
        save()
    }

    function remove(id) {
        items = items.filter(t => t.id !== id)
        save()
    }

    function clearDone() {
        items = items.filter(t => !t.done)
        save()
    }

    function save() {
        if (loaded) store.setText(JSON.stringify(items))
    }

    FileView {
        id: store
        path: Quickshell.statePath("todos.json")
        atomicWrites: true
        printErrors: false
        onLoaded: {
            try { root.items = JSON.parse(text()) } catch (e) {}
            root.loaded = true
        }
        onLoadFailed: root.loaded = true
    }

    IpcHandler {
        target: "todos"
        function add(text: string): void { root.add(text) }
    }
}
