pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Commits per day across every git repo under $HOME, every 30 minutes.
Singleton {
    id: root

    // history days: the 26-week grid, and how far the streak can look back
    readonly property int span: 189

    // "yyyy-MM-dd" -> count
    property var counts: ({})

    Timer {
        interval: 1800000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!read.running) read.running = true
        }
    }

    Process {
        id: read
        // find skips caches and node_modules; prints each repo's own commit dates
        command: ["sh", "-c", "find \"$HOME\" -maxdepth 6 \\( -name node_modules -o -name .cache -o -name .local -o -name .cargo -o -name .npm -o -name .steam -o -name .var \\) -prune -o -name .git -print -prune 2>/dev/null | while read -r g; do r=\"$(dirname \"$g\")\"; e=\"$(git -C \"$r\" config user.email)\" || continue; [ -n \"$e\" ] && git -C \"$r\" log --author=\"<$e>\" --since=\"$1 days ago\" --date=short --pretty=format:%ad 2>/dev/null; echo; done", "sh", String(root.span + 1)]
        stdout: StdioCollector {
            onStreamFinished: {
                const m = {}
                for (const line of text.split("\n")) {
                    const k = line.trim()
                    if (k !== "") m[k] = (m[k] || 0) + 1
                }
                root.counts = m
            }
        }
    }
}
