pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Failed systemd units (system and user) and the last rebuild, every minute; the
// age of the flake's inputs from flake.lock, and updating them (rebuild --update in a
// terminal); and
// after a rebuild, what changed since the generation before (nix store
// diff-closures), as one notification and a line in the System tab.
Singleton {
    id: root

    // [{ scope: "system" | "user", unit: "name.service" }]
    property var failed: []
    // unix seconds: when the running generation was built, when flake.lock last changed
    property real builtAt: 0
    property real lockedAt: 0
    property int generation: 0
    onGenerationChanged: root.checkRebuild()

    // the generation last seen, kept on disk so a rebuild while the shell was down
    // (or restarted by it) is still caught; -1 until read
    property int seen: -1
    // the last rebuild's change: { from, to, updated, added, removed, bytes, lines: [""] }
    property var change: null

    function checkRebuild() {
        if (root.seen === -1 || root.generation <= 0 || root.generation === root.seen) return
        if (root.seen > 0 && root.generation > root.seen && !diff.running) {
            diff.from = root.seen
            diff.to = root.generation
            diff.running = true
        }
        root.seen = root.generation
        seenStore.setText(JSON.stringify({ seen: root.seen, change: root.change }))
    }

    function link(g) { return "/nix/var/nix/profiles/system-" + g + "-link" }

    function size(bytes) {
        const a = Math.abs(bytes)
        const s = a >= 1073741824 ? (a / 1073741824).toFixed(1) + " GiB" : a >= 1048576 ? (a / 1048576).toFixed(1) + " MiB" : Math.round(a / 1024) + " KiB"
        return (bytes < 0 ? "−" : "+") + s
    }
    function summary(c) {
        if (!c) return ""
        const parts = []
        if (c.updated) parts.push(c.updated + " updated")
        if (c.added) parts.push(c.added + " added")
        if (c.removed) parts.push(c.removed + " removed")
        if (parts.length === 0) parts.push("no version changes")
        return parts.join(" · ") + " · " + root.size(c.bytes)
    }
    // the whole list in a terminal
    function showChanges() {
        if (!root.change) return
        Quickshell.execDetached([Theme.bin.terminal, "start", "--", "sh", "-c",
            "nix store diff-closures " + link(root.change.from) + " " + link(root.change.to)
            + " | less -R"])
    }

    FileView {
        id: seenStore
        path: Quickshell.statePath("rebuild.json")
        atomicWrites: true
        printErrors: false
        onLoaded: {
            try {
                const d = JSON.parse(text())
                root.change = d.change ?? null
                root.seen = d.seen ?? 0
            } catch (e) {
                root.seen = 0
            }
            root.checkRebuild()
        }
        onLoadFailed: {
            root.seen = 0
            root.checkRebuild()
        }
    }

    Process {
        id: diff
        property int from: 0
        property int to: 0
        command: ["sh", "-c", "nix store diff-closures \"$1\" \"$2\" 2>/dev/null | sed 's/\\x1b\\[[0-9;]*m//g'",
            "sh", root.link(from), root.link(to)]
        stdout: StdioCollector {
            onStreamFinished: {
                let updated = 0, added = 0, removed = 0, bytes = 0
                const lines = []
                const units = { B: 1, KiB: 1024, MiB: 1048576, GiB: 1073741824 }
                for (const line of text.split("\n")) {
                    const m = line.match(/^(.+?): (.*)$/)
                    if (!m) continue
                    for (const part of m[2].split(", ")) {
                        const sz = part.match(/^([+-]?[\d.]+) (B|KiB|MiB|GiB)$/)
                        if (sz) { bytes += Number(sz[1]) * units[sz[2]]; continue }
                        if (!part.includes("→")) continue
                        const [a, b] = part.split("→").map(v => v.trim())
                        if (a === "∅") added++
                        else if (b === "∅") removed++
                        else {
                            updated++
                            lines.push(m[1] + "  " + a + " → " + b)
                        }
                    }
                }
                root.change = { from: diff.from, to: diff.to, updated, added, removed, bytes, lines: lines.slice(0, 40) }
                seenStore.setText(JSON.stringify({ seen: root.seen, change: root.change }))
                const shown = lines.slice(0, 6).join("\n") + (lines.length > 6 ? "\n+" + (lines.length - 6) + " more" : "")
                notice.command = ["sh", "-c", `
                    a=$(notify-send --app-name=Rebuild --icon=system-software-update --action=all="All changes" --wait "$1" "$2") || exit 0
                    [ "$a" = all ] && exit 7 || exit 0`,
                    "sh", "Rebuilt: generation " + diff.to, root.summary(root.change) + (shown ? "\n" + shown : "")]
                notice.running = true
            }
        }
    }
    Process {
        id: notice
        onExited: code => { if (code === 7) root.showChanges() }
    }
    // the flake's own inputs, oldest first: [{ name, days }]; nixpkgs is the one that matters
    readonly property var inputs: stamps.map(i => ({ name: i.name, days: Math.floor((now - i.at) / 86400) }))
        .sort((a, b) => b.days - a.days)
    property var stamps: []
    property real now: Date.now() / 1000
    readonly property int nixpkgsDays: inputs.find(i => i.name === "nixpkgs")?.days ?? 0
    readonly property bool outdated: nixpkgsDays >= 14

    // --- rebuilding -------------------------------------------------------------
    // `rebuild`, or with update `rebuild --update` (flake inputs and Neovim's plugins, left
    // for you to commit), in a terminal. The password once, in haku's card (sudo -A), then
    // sudo's per-terminal grace kept fresh while it runs so later sudo calls don't ask again
    function rebuild(update) {
        Quickshell.execDetached([Theme.bin.terminal, "start", "--", "sh", "-c", `
            export SUDO_ASKPASS="$HOME/.local/bin/haku-askpass"
            if sudo -A -v; then
                ( while sleep 60; do sudo -n -v 2>/dev/null || exit; done ) & keep=$!
                rebuild $1
                kill "$keep" 2>/dev/null
            else
                echo "Not authenticated."
            fi
            echo; printf 'Enter closes this. '; read -r _`, "sh", update ? "--update" : ""])
    }

    FileView {
        path: "/etc/nixos/flake.lock"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const lock = JSON.parse(text())
                root.stamps = Object.entries(lock.nodes.root.inputs)
                    .map(([name, node]) => ({ name, at: lock.nodes[node]?.locked?.lastModified ?? 0 }))
                    .filter(i => i.at > 0)
            } catch (e) {
                root.stamps = []
            }
        }
    }

    Timer {
        interval: 60000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            root.now = Date.now() / 1000
            if (!poll.running) poll.running = true
        }
    }

    Process {
        id: poll
        command: ["sh", "-c",
            "{ " + Theme.bin.systemctl + " --failed --plain --no-legend 2>/dev/null | sed 's/^/system /'; "
            + Theme.bin.systemctl + " --user --failed --plain --no-legend 2>/dev/null | sed 's/^/user /'; "
            + "stat -c %Y /nix/var/nix/profiles/system 2>/dev/null; "
            + "readlink /nix/var/nix/profiles/system 2>/dev/null; "
            + "git -C /etc/nixos log -1 --format=%ct -- flake.lock 2>/dev/null; } "]
        stdout: StdioCollector {
            onStreamFinished: {
                const units = []
                const nums = []
                for (const line of text.split("\n")) {
                    const u = line.trim().split(/\s+/)
                    if (u[0] === "system" || u[0] === "user") {
                        units.push({ scope: u[0], unit: u[1] })
                    } else if (/^\d+$/.test(u[0])) {
                        nums.push(Number(u[0]))
                    } else {
                        const g = u[0].match(/^system-(\d+)-link$/)
                        if (g) root.generation = Number(g[1])
                    }
                }
                root.failed = units.filter(f => f.unit)
                root.builtAt = nums[0] ?? 0
                root.lockedAt = nums[1] ?? 0
            }
        }
    }
}
