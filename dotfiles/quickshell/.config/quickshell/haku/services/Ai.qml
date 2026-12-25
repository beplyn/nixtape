pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Chat with local Ollama (localhost:11434); nothing leaves the machine. Answers stream;
// thinking is off where possible. The model choice is remembered. Big models fill the
// GPU and a full GPU once took Hyprland down, so the model is unloaded five minutes
// after an answer and when the Ask drawer closes.
Singleton {
    id: root

    readonly property string host: "http://127.0.0.1:11434"
    property var models: []
    property string model: ""
    // [{ role: "user" | "assistant", content }]
    property var messages: []
    property bool busy: chat.running
    property string error: ""
    property bool reachable: false
    property bool noThink: true

    function refresh() {
        if (!tags.running) tags.running = true
    }

    function send(text) {
        const t = (text ?? "").trim()
        if (t === "" || busy) return
        if (model === "") { error = "No model: is Ollama running?"; refresh(); return }
        error = ""
        messages = messages.concat([{ role: "user", content: t }, { role: "assistant", content: "" }])
        start()
    }

    function start() {
        const body = { model: model, stream: true, keep_alive: "5m", messages: messages.slice(0, -1) }
        if (noThink) body.think = false
        chat.command = [Theme.bin.curl, "-sN", "--max-time", "600", host + "/api/chat", "--data-binary", JSON.stringify(body)]
        chat.running = true
    }

    function stop() {
        chat.running = false
    }

    // unload the model now
    function unload() {
        if (model === "") return
        stop()
        Quickshell.execDetached([Theme.bin.curl, "-s", "--max-time", "5", host + "/api/generate",
            "--data-binary", JSON.stringify({ model: model, keep_alive: 0 })])
    }

    function clear() {
        stop()
        messages = []
        error = ""
    }

    function append(piece) {
        const m = messages.slice()
        const last = Object.assign({}, m[m.length - 1])
        last.content += piece
        m[m.length - 1] = last
        messages = m
    }

    function pick(name) {
        model = name
        store.setText(JSON.stringify({ model }))
    }

    function cycleModel() {
        if (models.length === 0) return
        pick(models[(models.indexOf(model) + 1) % models.length])
    }

    Process {
        id: tags
        command: [Theme.bin.curl, "-fsS", "--max-time", "3", root.host + "/api/tags"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.models = JSON.parse(text).models.map(m => m.name)
                    root.reachable = true
                    if (!root.models.includes(root.model)) root.model = root.models[0] ?? ""
                } catch (e) {
                    root.reachable = false
                }
            }
        }
        onExited: code => { if (code !== 0) root.reachable = false }
    }

    Process {
        id: chat
        stdout: SplitParser {
            onRead: line => {
                let d
                try { d = JSON.parse(line) } catch (e) { return }
                if (d.error) {
                    // model can't disable thinking: retry without asking
                    if (root.noThink && /think/i.test(d.error)) {
                        root.noThink = false
                        Qt.callLater(root.start)
                        return
                    }
                    root.error = d.error
                    return
                }
                if (d.message?.content) root.append(d.message.content)
            }
        }
        onExited: code => {
            if (code !== 0 && root.error === "" && root.messages.length > 0
                && root.messages[root.messages.length - 1].content === "") root.error = "Ollama didn't answer"
        }
    }

    FileView {
        id: store
        path: Quickshell.statePath("ai.json")
        atomicWrites: true
        printErrors: false
        onLoaded: {
            try { root.model = JSON.parse(text()).model ?? "" } catch (e) {}
            root.refresh()
        }
        onLoadFailed: root.refresh()
    }

    IpcHandler {
        target: "ai"
        function ask(text: string): void {
            root.send(text)
            Panels.open("ai")
        }
    }
}
