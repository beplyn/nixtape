pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

// sudo's askpass (haku-askpass, sudo -A): the helper makes a private pipe in
// $XDG_RUNTIME_DIR and asks here; the typed password goes down it via stdin, never argv.
// Cancel or Escape closes it empty, so sudo gives up. A request right after a submit
// means the password was wrong.
Scope {
    id: root

    property string fifo: ""
    property string prompt: ""
    property string command: ""
    property bool retry: false
    property real lastSubmit: 0

    readonly property string runtimeDir: Quickshell.env("XDG_RUNTIME_DIR") ?? ""

    function ask(prompt, fifo, command) {
        if (runtimeDir === "" || !fifo.startsWith(runtimeDir + "/haku-askpass.") || fifo.includes("/..")) return
        if (root.fifo !== "") answer("")
        root.retry = Date.now() - lastSubmit < 4000
        root.prompt = prompt
        root.command = command
        root.fifo = fifo
    }

    // write once, then close; empty means cancel
    function answer(text) {
        if (root.fifo === "") return
        writer.pending = text
        writer.target = root.fifo
        writer.running = true
        if (text !== "") lastSubmit = Date.now()
        root.fifo = ""
    }

    Process {
        id: writer
        property string pending: ""
        property string target: ""
        // only into a pipe, never a file
        command: ["sh", "-c", '[ -p "$1" ] && exec cat > "$1"', "sh", target]
        stdinEnabled: true
        onStarted: {
            write(pending + "\n")
            pending = ""
            stdinEnabled = false
        }
        onExited: stdinEnabled = true
    }

    Loader {
        active: root.fifo !== ""
        sourceComponent: AuthWindow {
            title: "sudo"
            detail: root.command.replace(/\s+/g, " ").trim()
            message: "A command wants to run as root."
            // sudo's passprompt minus its glyph: "Password for you"
            prompt: { const p = root.prompt.replace(/^[^A-Za-z]*/, ""); return p ? p[0].toUpperCase() + p.slice(1) : "Password" }
            note: root.retry ? "Wrong password, try again." : ""
            noteIsError: root.retry
            onSubmitted: text => root.answer(text)
            onCancelled: root.answer("")
            Component.onCompleted: if (root.retry) shake()
        }
    }

    IpcHandler {
        target: "askpass"
        function ask(prompt: string, fifo: string, command: string): void { root.ask(prompt, fifo, command) }
        function cancel(): void { root.answer("") }
    }
}
