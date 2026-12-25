pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Launcher dictionary: ">define <word>" via dictionaryapi.dev (no key), sent once typing
// pauses.
Singleton {
    id: root

    property bool active: false
    property string query: ""
    property string result: ""
    property string summary: ""   // first definition, for the list
    property string note: ""      // phonetics and parts of speech
    readonly property bool busy: fetch.running || wait.running

    // ">define …" asks once settled; anything else clears
    function ask(rest) {
        const m = rest.match(/^(?:define|def|dict)\s+(.+)$/i)
        active = m !== null
        if (!m) return
        const q = m[1].trim()
        if (q === query) return
        query = q
        result = ""; summary = ""; note = ""
        wait.restart()
    }

    Timer {
        id: wait
        interval: 500
        onTriggered: {
            if (root.query === "") return
            fetch.running = false
            fetch.asked = root.query
            fetch.command = [Theme.bin.curl, "-sS", "--max-time", "8",
                "https://api.dictionaryapi.dev/api/v2/entries/en/" + encodeURIComponent(root.query.toLowerCase())]
            fetch.running = true
        }
    }

    Process {
        id: fetch
        property string asked: ""
        stdout: StdioCollector {
            onStreamFinished: {
                // a request cut short by a newer one ends empty: not an answer
                if (fetch.asked !== root.query || text.trim() === "") return
                try {
                    const d = JSON.parse(text)
                    if (!Array.isArray(d)) {
                        root.result = "No definition found"
                        root.summary = root.result
                        return
                    }
                    const meanings = d.reduce((all, e) => all.concat(e.meanings ?? []), [])
                    root.note = [d[0].phonetic ?? "", [...new Set(meanings.map(x => x.partOfSpeech))].join(", ")].filter(s => s).join("  ")
                    root.result = meanings.slice(0, 4).map(x => x.partOfSpeech + "\n"
                        + x.definitions.slice(0, 3).map((df, i) => (i + 1) + ". " + df.definition).join("\n")).join("\n\n")
                    root.summary = meanings[0]?.definitions[0]?.definition ?? root.result
                } catch (e) {
                    console.warn("dictionary:", e)
                    root.result = "Couldn't reach the dictionary"
                    root.summary = root.result
                }
            }
        }
    }
}
