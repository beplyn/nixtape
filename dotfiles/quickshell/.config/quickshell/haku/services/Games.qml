pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// Steam library for the launcher (covers, playtime), the running game, and a summary
// notification when it closes (duration, GPU peak temperature and VRAM).
Singleton {
    id: root

    function isGame(ipc) {
        const cls = ipc?.class ?? ""
        // Roblox Studio is an editor (no replay, no summary)
        if (/^robloxstudio/i.test(cls)) return false
        return ipc?.contentType === "game" || /^steam_app_\d+$/.test(cls) || cls.endsWith(".exe")
            || ["cs2", "gamescope", "steam_proton", "Minecraft", "minecraft", "osu!", "factorio", "hl2_linux", "org.vinegarhq.Sober"].includes(cls)
    }

    readonly property var gameWindow: Hyprland.toplevels.values.find(t => root.isGame(t.lastIpcObject)) ?? null
    readonly property bool running: gameWindow !== null
    readonly property string monitor: Hyprland.monitors.values.find(m => m.id === gameWindow?.lastIpcObject?.monitor)?.name ?? ""

    property string name: ""
    property real startedAt: 0
    property int peakTemp: 0
    property real peakVram: 0
    property int replays: 0
    // a game that restarts its window (launcher, then game) stays one session
    property bool inSession: false

    onRunningChanged: {
        if (running) {
            ending.stop()
            if (!inSession) {
                inSession = true
                startedAt = Date.now()
                peakTemp = 0
                peakVram = 0
                replays = 0
            }
        } else if (inSession) {
            ending.restart()
        }
    }
    // title once the game names its window
    onGameWindowChanged: if (gameWindow) name = root.title(gameWindow.lastIpcObject)
    Connections {
        target: root.gameWindow
        function onLastIpcObjectChanged() { if (root.gameWindow) root.name = root.title(root.gameWindow.lastIpcObject) }
    }
    function title(ipc) {
        const id = /^steam_app_(\d+)$/.exec(ipc?.class ?? "")?.[1]
        const owned = id ? library.find(g => g.id === id) : null
        return owned?.name || (ipc?.title ?? "").trim() || (ipc?.class ?? "A game")
    }

    Timer {
        id: ending
        interval: 8000
        onTriggered: {
            root.inSession = false
            const mins = Math.round((Date.now() - root.startedAt) / 60000)
            if (mins < 2) return
            const parts = []
            if (root.peakTemp > 0) parts.push("GPU peaked at " + root.peakTemp + " °C")
            if (root.peakVram > 0) parts.push("VRAM " + root.peakVram.toFixed(1) + " / " + Stats.vramTotalGiB.toFixed(0) + " GiB")
            if (root.replays > 0) parts.push(root.replays + " replay" + (root.replays === 1 ? "" : "s") + " saved")
            Quickshell.execDetached([Theme.bin.notifySend, "--app-name=Game", "--icon=input-gaming",
                root.name + " · " + root.duration(mins), parts.join(" · ")])
            root.refresh()
        }
    }
    function duration(mins) {
        if (mins < 60) return mins + " min"
        return Math.floor(mins / 60) + " h " + (mins % 60 > 0 ? (mins % 60) + " min" : "")
    }

    // discrete GPU's hottest sensor (junction), while a game runs
    property string tempFile: ""
    Process {
        running: Stats.hasGpu && root.tempFile === ""
        command: ["sh", "-c", `for f in "${Stats.gpuDir}"/hwmon/hwmon*/temp2_input "${Stats.gpuDir}"/hwmon/hwmon*/temp1_input; do [ -r "$f" ] && { echo "$f"; exit; }; done`]
        stdout: StdioCollector {
            onStreamFinished: root.tempFile = text.trim()
        }
    }
    FileView {
        id: temp
        path: root.tempFile
        onLoaded: root.peakTemp = Math.max(root.peakTemp, Math.round(Number(text()) / 1000))
    }
    Timer {
        running: root.running
        interval: 5000
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (root.tempFile !== "") temp.reload()
            root.peakVram = Math.max(root.peakVram, Stats.vramUsedGiB)
        }
    }

    // [{ id, name, cover, hero, minutes, last }], most recent first
    property var library: []
    function refresh() {
        if (!scan.running) scan.running = true
    }
    function launch(game) {
        Quickshell.execDetached([Theme.bin.xdgOpen, "steam://rungameid/" + game.id])
    }
    function played(game) {
        const bits = []
        if (game.minutes > 0) bits.push(game.minutes >= 120 ? Math.round(game.minutes / 60) + " h played" : game.minutes + " min played")
        if (game.last > 0) {
            const days = Math.floor((Date.now() / 1000 - game.last) / 86400)
            bits.push(days === 0 ? "played today" : days === 1 ? "yesterday" : days < 30 ? days + " days ago" : Qt.formatDate(new Date(game.last * 1000), "MMM yyyy"))
        }
        return bits.length > 0 ? bits.join(" · ") : "never played"
    }

    Component.onCompleted: refresh()
    Process {
        id: scan
        // tools Steam installs as apps
        readonly property string tools: "^(Proton|Steam Linux Runtime|Steamworks Common|SteamVR)"
        command: ["sh", "-c", `
            S="$HOME/.local/share/Steam"
            [ -d "$S/steamapps" ] || exit 0
            libs=$(sed -n 's/^[[:space:]]*"path"[[:space:]]*"\\(.*\\)"$/\\1/p' "$S/steamapps/libraryfolders.vdf" 2>/dev/null)
            for lib in "$S" $libs; do
                for m in "$lib"/steamapps/appmanifest_*.acf; do
                    [ -r "$m" ] || continue
                    id=$(sed -n 's/^[[:space:]]*"appid"[[:space:]]*"\\([0-9]*\\)".*/\\1/p' "$m" | head -n1)
                    name=$(sed -n 's/^[[:space:]]*"name"[[:space:]]*"\\(.*\\)"$/\\1/p' "$m" | head -n1)
                    art="$S/appcache/librarycache/$id"
                    cover=$(find "$art" -name library_600x900.jpg 2>/dev/null | head -n1)
                    [ -n "$cover" ] || cover=$(find "$art" -name library_capsule.jpg 2>/dev/null | head -n1)
                    hero=$(find "$art" -name library_hero.jpg 2>/dev/null | head -n1)
                    printf 'game\\t%s\\t%s\\t%s\\t%s\\n' "$id" "$name" "$cover" "$hero"
                done
            done | sort -u
            # minutes played and last played, per app, from each user's localconfig
            for f in "$S"/userdata/*/config/localconfig.vdf; do
                [ -r "$f" ] || continue
                awk '{ gsub(/^[ \\t]+|[ \\t]+$/, "") }
                    /^"[^"]*"$/ { key = substr($0, 2, length($0) - 2); next }
                    $0 == "{" { stack[++depth] = key; next }
                    $0 == "}" { depth--; next }
                    /^"(Playtime|LastPlayed)"/ { if (stack[depth - 1] == "apps") { split($0, a, "\\""); print "play\\t" stack[depth] "\\t" a[2] "\\t" a[4] } }' "$f"
            done`]
        stdout: StdioCollector {
            onStreamFinished: {
                const games = {}
                const play = {}
                for (const line of text.split("\n")) {
                    const f = line.split("\t")
                    if (f[0] === "game" && f[1] && !new RegExp(scan.tools).test(f[2]))
                        games[f[1]] = { id: f[1], name: f[2], cover: f[3] ?? "", hero: f[4] ?? "", minutes: 0, last: 0 }
                    else if (f[0] === "play") {
                        const p = play[f[1]] ?? (play[f[1]] = { minutes: 0, last: 0 })
                        if (f[2] === "Playtime") p.minutes = Math.max(p.minutes, Number(f[3]) || 0)
                        else p.last = Math.max(p.last, Number(f[3]) || 0)
                    }
                }
                for (const id in games) Object.assign(games[id], play[id] ?? {})
                root.library = Object.values(games).sort((a, b) => b.last - a.last || a.name.localeCompare(b.name))
            }
        }
    }

    IpcHandler {
        target: "games"
        function list(): string { return JSON.stringify(root.library.map(g => [g.name, root.played(g), g.cover !== ""])) }
        function now(): string { return JSON.stringify({ running: root.running, name: root.name, monitor: root.monitor, peakTemp: root.peakTemp, peakVram: root.peakVram }) }
    }
}
