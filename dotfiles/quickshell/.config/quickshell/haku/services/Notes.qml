pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Quick notes: plain-text pages, saved shortly after each edit.
Singleton {
    id: root

    // [{ id, text, updated }], newest edit first
    property var notes: []
    property bool loaded: false

    function title(n) {
        const first = (n?.text ?? "").split("\n").find(l => l.trim() !== "") ?? ""
        return first.trim().replace(/^#+\s*/, "") || "Empty note"
    }

    function add(text) {
        const n = { id: Date.now().toString(36), text: text ?? "", updated: Date.now() }
        notes = [n].concat(notes)
        save()
        return n.id
    }

    function set(id, text) {
        const i = notes.findIndex(n => n.id === id)
        if (i < 0 || notes[i].text === text) return
        const copy = notes.slice()
        copy[i] = { id, text, updated: Date.now() }
        notes = copy
        saveSoon.restart()
    }

    function remove(id) {
        notes = notes.filter(n => n.id !== id)
        save()
    }

    function save() {
        if (loaded) store.setText(JSON.stringify(notes))
    }

    Timer {
        id: saveSoon
        interval: 600
        onTriggered: root.save()
    }

    FileView {
        id: store
        path: Quickshell.statePath("notes.json")
        atomicWrites: true
        printErrors: false
        onLoaded: {
            try { root.notes = JSON.parse(text()) } catch (e) {}
            root.loaded = true
        }
        onLoadFailed: root.loaded = true
    }

    IpcHandler {
        target: "notes"
        // qs -c haku ipc call notes add "buy milk"
        function add(text: string): void { root.add(text) }
    }
}
