import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import qs.services
import qs.widgets

// Mod+Space: apps, math, shell and web search. Opens typing; Esc for vim keys
// (j/k, Enter, p, 1-9), / or i to type, ? lists all keys.
// A first character picks a mode: ":" emoji, "=" calculator, ">" commands,
// "/" files, "!" clipboard, "?" ask the local model. "=" also converts units and
// currencies ("10 km in mi", "100 eur in huf"); ">define word" looks a word up.
Panel {
    id: root

    name: "launcher"
    align: Qt.AlignHCenter
    exclusiveKeys: true
    cardWidth: 800
    spacing: Theme.gapMd

    property string tab: "apps"
    // the (i) tab: every key, over the list
    property bool showKeys: false
    property int current: 0
    // the first key of gg, as vim's showcmd
    property string pending: ""

    readonly property bool searching: search.activeFocus
    // nothing typed: only the search bar, until l or ? asks for more
    readonly property bool minimal: query === "" && tab === "apps" && !showKeys

    // one tint for every kind's icon, so the list reads as one set
    readonly property color iconTint: Theme.accent
    readonly property var kinds: ({
        app: { icon: Icons.apps, label: "App", tint: iconTint },
        calc: { icon: Icons.calculator, label: "Calc", tint: iconTint },
        run: { icon: Icons.terminal, label: "Run", tint: iconTint },
        web: { icon: Icons.web, label: "Web", tint: iconTint },
        emoji: { icon: Icons.emoji, label: "Emoji", tint: iconTint },
        cmd: { icon: Icons.terminal, label: "Command", tint: iconTint },
        file: { icon: Icons.file, label: "File", tint: iconTint },
        clip: { icon: Icons.clipboard, label: "Clipboard", tint: iconTint },
        ai: { icon: "󰚩", label: "Ask", tint: iconTint },
        define: { icon: Icons.book, label: "Dictionary", tint: iconTint },
        game: { icon: Icons.gamepad, label: "Game", tint: iconTint }
    })

    // --- prefix modes ---------------------------------------------------------
    readonly property var prefixes: ({
        ":": "emoji", "=": "calc", ">": "cmd", "/": "file", "!": "clip", "?": "ai"
    })
    readonly property string mode: tab === "apps" ? (prefixes[search.text.charAt(0)] ?? "") : ""
    // the search without its prefix
    readonly property string rest: mode !== "" ? search.text.slice(1).trim() : query
    readonly property var restTerms: rest.toLowerCase().split(/\s+/).filter(t => t !== "")

    // emoji: [{ glyph, name, group }], from launcher/emoji.tsv (Unicode's emoji-test.txt)
    property var emojis: []
    FileView {
        path: Quickshell.shellDir + "/launcher/emoji.tsv"
        printErrors: false
        onLoaded: root.emojis = text().split("\n").filter(l => l !== "").map(l => {
            const f = l.split("\t")
            return { glyph: f[0], name: f[1], group: f[2] ?? "", hay: (f[1] + " " + (f[2] ?? "")).toLowerCase() }
        })
    }
    // kaomoji and symbols, in the same list: launcher/charms.tsv (glyph, name, "kaomoji" or
    // "symbol <set>"), so "shrug", "degree" or "kaomoji" find them
    property var charms: []
    FileView {
        path: Quickshell.shellDir + "/launcher/charms.tsv"
        printErrors: false
        onLoaded: root.charms = text().split("\n").filter(l => l !== "").map(l => {
            const f = l.split("\t")
            return { glyph: f[0], name: f[1], group: f[2] ?? "", wide: [...f[0]].length > 2,
                     hay: (f[1] + " " + (f[2] ?? "")).toLowerCase() }
        })
    }

    // "=" takes anything Math has: sqrt(2), PI*2, 2^10, sin(PI/2); pi and e too
    readonly property var mathResult: {
        if (mode !== "calc" || rest === "" || /[;{}\[\]`'"\\]|=>/.test(rest)) return null
        try {
            // Math's names as arguments (QML's JS is strict: no `with`)
            const names = Object.getOwnPropertyNames(Math).concat(["pi", "e"])
            const vals = names.map(n => n === "pi" ? Math.PI : n === "e" ? Math.E : Math[n])
            const r = Function(...names, "return (" + rest.replace(/\^/g, "**") + ")")(...vals)
            return typeof r === "number" && isFinite(r) ? String(Number(r.toPrecision(12))) : null
        } catch (e) {
            return null
        }
    }

    // ">": the shell's actions; a number after "timer" sets it ("timer 10")
    readonly property var commands: [
        { name: "Lock screen", detail: "The quickshell lock", icon: Icons.lock, act: () => Session.lock() },
        { name: "Pick a colour", detail: "Off the screen, copied as hex", icon: Icons.eyedropper, act: () => Tools.pickColour() },
        { name: "Text from screen", detail: "OCR a region, copied", icon: Icons.ocr, act: () => Tools.ocrRegion() },
        { name: "Emoji", detail: "This launcher's : mode", icon: Icons.emoji, keep: true, act: () => { search.text = ":" } },
        { name: "Define a word", detail: "define <word>: an English dictionary", icon: Icons.book, keep: true, act: () => { search.text = ">define " } },
        { name: "Timer", detail: "timer 10: a 10 minute countdown", icon: Icons.timer, act: () => Timers.start(root.timerMinutes > 0 ? root.timerMinutes : 5) },
        { name: "Pomodoro", detail: Timers.focusMin + " focus, " + Timers.breakMin + " break", icon: Icons.pomodoro, act: () => Timers.startPomodoro() },
        { name: "Stopwatch", detail: Timers.swRunning ? "Running: pause it" : "Start it", icon: Icons.stopwatch, act: () => Timers.swToggle() },
        { name: "Cancel the timer", detail: Timers.active ? Timers.phaseName(Timers.phase) + ", " + Timers.clock(Timers.remaining) + " left" : "None running", icon: Icons.stop, act: () => Timers.cancel() },
        { name: "New note", detail: "note <text>: saved to the dashboard's notes", icon: Icons.note, act: () => { Notes.add(root.noteText); Panels.dashboardMode = 2; Panels.open("dashboard") } },
        { name: "New todo", detail: "todo <text>: onto the Focus tab's list", icon: Icons.check, act: () => { Todos.add(root.todoText); Panels.dashboardMode = 2; Panels.open("dashboard") } },
        { name: "Notes and timers", detail: "The dashboard's Focus tab", icon: Icons.note, act: () => { Panels.dashboardMode = 2; Panels.open("dashboard") } },
        { name: "Weather", detail: Weather.ready ? Weather.describe(Weather.now.code) + ", " + Weather.temp : "Fetching", icon: Weather.icon, act: () => Panels.openDetail("weather") },
        { name: Audio.micMuted ? "Unmute the microphones" : "Mute the microphones", detail: "Every mic at once, as Super + M", icon: Audio.micMuted ? Icons.mic : Icons.micOff, act: () => Quickshell.execDetached(["mic-mute"]) },
        { name: "Hints on the bar", detail: "Super + Alt + F: a key for every button up there", icon: Icons.keyboard, act: () => Panels.hintBar() },
        { name: "Do not disturb", detail: Notifs.dnd ? "On: turn it off" : "Off: turn it on", icon: Icons.dnd, act: () => { Notifs.dnd = !Notifs.dnd } },
        { name: "Game mode", detail: GameMode.active ? "On: turn it off" : "No animations, blur or shadows; do not disturb", icon: Icons.performance, act: () => GameMode.toggle() },
        { name: "Night light", detail: NightLight.enabled ? "On: turn it off" : "Off: turn it on", icon: Icons.nightLight, act: () => NightLight.toggle() },
        { name: "Record the screen", detail: Recorder.recording ? "Recording: stop it" : "Start a recording", icon: Icons.record, act: () => Recorder.toggle() },
        { name: "Wallpapers", detail: "The wallpaper picker", icon: Icons.wallpaper, act: () => Panels.open("wallpapers") },
        { name: "Overview", detail: "Every workspace", icon: Icons.monitor, act: () => Panels.open("overview") },
        { name: "Keybinds", detail: "The hotkeys sheet", icon: Icons.keyboard, act: () => Panels.open("hotkeys") },
        { name: "Power menu", detail: "Log out, suspend, reboot, power off", icon: Icons.power, act: () => Panels.open("power") },
        { name: "Reload the shell", detail: "Re-read haku's QML", icon: Icons.repeat, act: () => Quickshell.reload(false) }
    ]
    readonly property int timerMinutes: {
        const m = rest.match(/^(?:timer\s*)?(\d+)\s*(?:m|min)?$/i)
        return m ? Number(m[1]) : 0
    }
    readonly property string noteText: rest.replace(/^(?:new\s+)?note\s*/i, "")
    readonly property string todoText: rest.replace(/^(?:new\s+)?todo\s*/i, "")

    // "/": fd under ~, while typing (hidden and git-ignored files left out)
    property var files: []
    Timer {
        id: fileSearch
        interval: 140
        onTriggered: {
            if (root.mode !== "file" || root.rest.length < 2) { root.files = []; return }
            fd.running = false
            fd.command = [Theme.bin.fd, "--ignore-case", "--max-results", "60", "--", root.rest, Quickshell.env("HOME")]
            fd.running = true
        }
    }
    onRestChanged: {
        if (mode === "file") fileSearch.restart()
        Lookup.ask(mode === "cmd" ? rest : "")
    }
    // the clipboard's history is read when asked for
    onModeChanged: if (mode === "clip") Clipboard.refresh()
    Process {
        id: fd
        stdout: StdioCollector {
            onStreamFinished: {
                const home = Quickshell.env("HOME")
                root.files = text.split("\n").filter(l => l !== "").map(path => {
                    const clean = path.replace(/\/$/, "")
                    const cut = clean.lastIndexOf("/")
                    return { key: "file:" + path, kind: "file", name: clean.slice(cut + 1), path: clean,
                             detail: clean.slice(0, cut).replace(home, "~") || "/" }
                }).sort((a, b) => a.path.length - b.path.length)
            }
        }
    }

    readonly property var modeEntries: {
        const t = restTerms
        const has = hay => t.every(w => hay.includes(w))
        if (mode === "emoji")
            return (Launcher.charmsFirst ? charms.concat(emojis) : emojis.concat(charms)).filter(e => has(e.hay)).slice(0, 120)
                .map(e => ({ key: "emoji:" + e.glyph, kind: "emoji", name: e.glyph, label: e.name, detail: e.group, wide: e.wide ?? false }))
        if (mode === "calc") {
            if (mathResult !== null) return [{ key: "calc", kind: "calc", name: mathResult, input: rest }]
            // "10 km in mi", "100 eur in huf"
            const c = Convert.parse(rest)
            if (c === null) return []
            return [{ key: "calc", kind: "calc", name: c.pending ? "fetching rates…" : c.result, input: c.input,
                      conversion: true, currency: c.currency || c.pending }]
        }
        if (mode === "cmd" && Lookup.active)
            return [{ key: "define", kind: "define", name: Lookup.summary || (Lookup.busy ? "Looking up “" + Lookup.query + "”…" : "No definition found"), detail: Lookup.note || Lookup.query }]
        if (mode === "cmd") {
            const timerish = timerMinutes > 0, noteish = /^(new\s+)?note\b/i.test(rest), todoish = /^(new\s+)?todo\b/i.test(rest)
            return commands.filter(c => timerish ? c.name === "Timer" : noteish ? c.name === "New note" : todoish ? c.name === "New todo"
                    : has((c.name + " " + c.detail).toLowerCase()))
                .map(c => Object.assign({ key: "cmd:" + c.name, kind: "cmd" }, c))
        }
        if (mode === "file") return files
        if (mode === "ai")
            return rest !== "" ? [{ key: "ai", kind: "ai", name: rest, detail: "local · " + (Ai.model || "Ollama") }] : []
        if (mode === "clip")
            return Clipboard.history.filter(c => has(c.preview.toLowerCase())).slice(0, 60)
                .map(c => ({ key: "clip:" + c.key, kind: "clip", entry: c,
                    name: c.kind === "image" ? "Image · " + c.width + "×" + c.height + " " + c.ext : c.preview.replace(/\s+/g, " "),
                    detail: c.kind === "image" ? c.size : c.kind }))
        return []
    }

    // The (i) tab, and the footer's picks from it.
    readonly property var keymap: [
        { name: "Move", binds: [
            { keys: ["j", "k"], title: "Down / up (or arrows)" },
            { keys: ["gg", "G"], title: "First / last" },
            { keys: ["Ctrl+d", "Ctrl+u"], title: "Half a page down / up" },
            { keys: ["h", "l"], title: "Apps / pinned / games" },
            { keys: ["Tab"], title: "The next tab" }
        ] },
        { name: "Entry", binds: [
            { keys: ["y", "Enter"], title: "Launch and close" },
            { keys: ["1-9"], title: "An app's action" },
            { keys: ["p"], title: "Pin / unpin" }
        ] },
        { name: "Search", binds: [
            { keys: ["/", "i"], title: "Search" },
            { keys: ["Enter"], title: "Launch the selection" },
            { keys: ["Esc"], title: "Normal mode, then drop the filter" },
            { keys: ["Ctrl+j", "Ctrl+k"], title: "Move while typing" },
            { keys: ["1+2"], title: "A sum: Enter copies it" }
        ] },
        { name: "Panel", binds: [
            { keys: ["?"], title: "These keys" },
            { keys: ["q", "Esc"], title: "Close" }
        ] }
    ]

    // the Steam library, as launcher entries: cover art, playtime
    readonly property var games: Games.library.map(g => ({
        key: "game:" + g.id, kind: "game", name: g.name, detail: Games.played(g), hay: g.name.toLowerCase(), game: g
    }))
    readonly property var tabOrder: ["apps", "pinned", "games"]
    function stepTab(d) {
        setTab(tabOrder[(tabOrder.indexOf(tab) + d + tabOrder.length) % tabOrder.length])
    }
    readonly property var source: tab === "pinned" ? Launcher.pinned : tab === "games" ? games : Launcher.apps
    readonly property string query: search.text.trim()
    readonly property var terms: query.toLowerCase().split(/\s+/).filter(t => t !== "")

    // "2*(3+4)" -> 14; null for anything that isn't a plain sum
    readonly property var sum: {
        if (!/^[\d\s.+\-*/%^()]+$/.test(query) || !/\d/.test(query) || !/[+\-*/%^]/.test(query)) return null
        try {
            const r = Function("return (" + query.replace(/\^/g, "**") + ")")()
            return typeof r === "number" && isFinite(r) ? String(Number(r.toPrecision(12))) : null
        } catch (e) {
            return null
        }
    }

    // How well an app's name fits the search: lower is better.
    function rank(app) {
        const n = app.name.toLowerCase()
        const q = terms.join(" ")
        if (n === q) return 0
        if (n.startsWith(q)) return 1
        if (n.split(/[\s\-_.]+/).some(w => w.startsWith(terms[0]))) return 2
        if (n.includes(terms[0])) return 3
        return 4
    }

    // every word somewhere in the app; on the apps tab a sum, then the
    // matches, then the line to run and the web search
    readonly property var entries: {
        if (mode !== "") return modeEntries
        if (terms.length === 0) return source
        // on the apps tab the games join in, in place of Steam's own shortcuts to them
        const pool = tab !== "apps" ? source
            : source.filter(a => !(games.length > 0 && /steam:\/\/rungameid\//.test(a.entry?.execString ?? ""))).concat(games)
        const apps = pool.filter(a => terms.every(t => a.hay.includes(t)))
            .map(a => ({ app: a, rank: rank(a) }))
            .sort((a, b) => a.rank - b.rank)
            .map(m => m.app)
        if (tab !== "apps") return apps
        const out = []
        if (sum !== null) out.push({ key: "calc", kind: "calc", name: sum, input: query })
        return out.concat(apps, [
            { key: "run", kind: "run", name: query },
            { key: "web", kind: "web", name: query }
        ])
    }
    readonly property var selected: entries.length > 0 ? entries[Math.min(current, entries.length - 1)] : null
    readonly property var actions: selected?.kind === "app" ? Array.from(selected.entry.actions) : []

    function select(i) {
        current = Math.max(0, Math.min(i, entries.length - 1))
    }

    function setTab(name) {
        showKeys = false
        if (tab === name) return
        tab = name
        current = 0
    }

    function toNormal() {
        normalKeys.forceActiveFocus()
    }

    function activate(entry, action) {
        if (!entry || minimal) return
        if (entry.kind === "app") Launcher.launch(entry, action)
        else if (entry.kind === "game") Games.launch(entry.game)
        else if (entry.kind === "calc") Launcher.copy(entry.conversion ? entry.name.replace(/\s+\S+$/, "") : entry.name)
        else if (entry.kind === "define") Launcher.copy(Lookup.result)
        else if (entry.kind === "run") Launcher.run(entry.name)
        else if (entry.kind === "web") Launcher.web(entry.name)
        else if (entry.kind === "emoji") Launcher.copy(entry.name)
        else if (entry.kind === "file") Launcher.spawn([Theme.bin.xdgOpen, entry.path])
        else if (entry.kind === "clip") Clipboard.copy(entry.entry)
        else if (entry.kind === "ai") {
            Ai.send(entry.name)
            Panels.open("ai")
            return
        }
        else if (entry.kind === "cmd") {
            if (entry.keep) { entry.act(); return }
            Panels.close()
            entry.act()
            return
        }
        Panels.close()
    }

    function togglePin(entry) {
        if (entry?.kind === "app") Launcher.togglePin(entry)
    }

    function iconSource(icon) {
        if (!icon) return ""
        if (icon.startsWith("/")) return "file://" + icon
        return Quickshell.iconPath(icon, true)
    }

    readonly property var modifierKeys: [Qt.Key_Shift, Qt.Key_Control, Qt.Key_Alt, Qt.Key_Meta, Qt.Key_Super_L, Qt.Key_Super_R]

    function normalKey(e) {
        if (modifierKeys.includes(e.key)) return
        const ctrl = e.modifiers & Qt.ControlModifier
        const t = e.text
        const prefix = pending
        const half = Math.max(1, Math.floor(list.height / 64 / 2))
        pending = ""

        if (showKeys) {
            if (t === "h") stepTab(-1)
            else if (t === "l") stepTab(1)
            else if (t === "q" && !ctrl) Panels.close()
            else if (t === "?" || e.key === Qt.Key_Escape || e.key === Qt.Key_Tab) showKeys = false
            e.accepted = true
            return
        }

        if (ctrl && e.key === Qt.Key_D) select(current + half)
        else if (ctrl && e.key === Qt.Key_U) select(current - half)
        else if (ctrl) return
        else if (t === "j" || e.key === Qt.Key_Down) select(current + 1)
        else if (t === "k" || e.key === Qt.Key_Up) select(current - 1)
        else if (t === "g") {
            if (prefix === "g") select(0)
            else pending = "g"
        }
        else if (t === "G" || e.key === Qt.Key_End) select(entries.length - 1)
        else if (e.key === Qt.Key_Home) select(0)
        else if (t === "h") stepTab(-1)
        else if (t === "l") stepTab(1)
        else if (e.key === Qt.Key_Tab) stepTab(1)
        else if (e.key === Qt.Key_Backtab) stepTab(-1)
        else if (t === "y" || e.key === Qt.Key_Return || e.key === Qt.Key_Enter) activate(selected)
        else if (/^[1-9]$/.test(t)) {
            if (+t <= actions.length) activate(selected, actions[+t - 1])
        }
        else if (t === "p") togglePin(selected)
        else if (t === "/" || t === "i") search.forceActiveFocus()
        else if (t === "?") showKeys = true
        else if (t === "q") Panels.close()
        else if (e.key === Qt.Key_Escape) {
            if (search.text !== "") search.text = ""
            else Panels.close()
        }
        else return
        e.accepted = true
    }

    onEntriesChanged: if (current >= entries.length) current = Math.max(0, entries.length - 1)
    onCurrentChanged: list.positionViewAtIndex(current, ListView.Contain)
    onPendingChanged: if (pending !== "") pendingReset.restart()

    onOpenChanged: {
        if (!open) return
        tab = "apps"
        showKeys = false
        current = 0
        pending = ""
        if (Launcher.preset === "") Launcher.charmsFirst = false
        search.text = Launcher.preset
        Launcher.preset = ""
        Qt.callLater(() => search.forceActiveFocus())
    }

    // a lone g is dropped after a second, as vim's timeoutlen
    Timer {
        id: pendingReset
        interval: 1000
        onTriggered: root.pending = ""
    }

    component Caption: Text {
        color: Theme.subtext
        font.family: Theme.font
        font.pointSize: Theme.popupFontSize - 1
        elide: Text.ElideRight
    }

    // A key cap, as in the hotkey overlay.
    component Cap: Rectangle {
        property alias text: capText.text
        implicitWidth: Math.max(capText.implicitWidth + 12, implicitHeight)
        implicitHeight: capText.implicitHeight + 6
        radius: Theme.innerRadius
        color: Theme.well
        border.color: Theme.cardBorder
        border.width: Theme.borderWidth

        Text {
            id: capText
            anchors.centerIn: parent
            color: Theme.subtext
            font.family: Theme.font
            font.pointSize: Theme.popupFontSize - 2
            font.bold: true
        }
    }

    // caps for each key, with a slash between alternatives
    component KeyCaps: Row {
        id: keyRow
        property var keys: []
        spacing: Theme.gapXs

        Repeater {
            model: keyRow.keys

            Row {
                required property string modelData
                required property int index
                spacing: Theme.gapXs

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: parent.index > 0
                    text: "/"
                    color: Theme.muted
                    font.family: Theme.font
                    font.pointSize: Theme.popupFontSize - 2
                }
                Cap {
                    text: parent.modelData
                }
            }
        }
    }

    component Hint: Row {
        id: hint
        property var keys: []
        property string label: ""
        spacing: Theme.padXs

        KeyCaps {
            keys: hint.keys
        }
        Caption {
            anchors.verticalCenter: parent.verticalCenter
            text: hint.label
        }
    }

    // An app's icon from the theme, or the kind's glyph when it has none.
    component Glyph: Rectangle {
        id: glyph
        property var entry: null
        property int glyphSize: Theme.popupFontSize + 5
        readonly property var kind: entry ? root.kinds[entry.kind] : root.kinds.app

        radius: Math.max(0, Theme.innerRadius - 2)
        color: icon.status === Image.Ready || shot.status === Image.Ready ? "transparent" : Theme.alpha(kind.tint, 0.14)
        // a copied image: its own thumbnail, in its own colours
        readonly property string thumbSource: entry?.kind === "clip" ? Clipboard.thumb(entry.entry)
            : entry?.kind === "game" && entry.game.cover ? "file://" + entry.game.cover : ""

        Image {
            id: shot
            anchors.fill: parent
            source: glyph.thumbSource
            fillMode: Image.PreserveAspectCrop
            sourceSize.width: width * 2
            asynchronous: true
            visible: status === Image.Ready
        }

        Text {
            anchors.centerIn: parent
            visible: icon.status !== Image.Ready && shot.status !== Image.Ready
            text: glyph.entry?.kind === "emoji" ? (glyph.entry.wide ? "ツ" : glyph.entry.name) : glyph.entry?.kind === "cmd" ? glyph.entry.icon : glyph.kind.icon
            horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                Layout.preferredWidth: Theme.iconBox
            color: glyph.kind.tint
            font.family: Theme.font
            font.pointSize: glyph.glyphSize
        }

        Image {
            id: icon
            anchors.fill: parent
            anchors.margins: Theme.gapXs
            source: glyph.entry?.kind === "app" ? root.iconSource(glyph.entry.icon) : ""
            sourceSize.width: width * 2
            sourceSize.height: height * 2
            fillMode: Image.PreserveAspectFit
            asynchronous: true
            smooth: true
            mipmap: true

            // app icons keep their shape, in one colour
            layer.enabled: true
            layer.effect: MultiEffect {
                colorization: 1
                colorizationColor: root.iconTint
            }
        }
    }

    // --- header: title, tabs ----------------------------------------------
    RowLayout {
        Layout.fillWidth: true
        visible: !root.minimal
        spacing: Theme.gapMd

        Rectangle {
            implicitWidth: 42
            implicitHeight: 42
            radius: height / 2
            color: Theme.accent

            Text {
                anchors.centerIn: parent
                text: Icons.apps
                horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    Layout.preferredWidth: Theme.iconBox
                color: Theme.background
                font.family: Theme.font
                font.pointSize: Theme.iconMd
            }
        }

        ColumnLayout {
            spacing: 0

            Text {
                text: "Launcher"
                color: Theme.foreground
                font.family: Theme.font
                font.pointSize: Theme.popupFontSize + 4
                font.bold: true
            }
            Caption {
                text: Launcher.apps.length + (Launcher.apps.length === 1 ? " app" : " apps") + "  ·  " + Launcher.pinned.length + " pinned"
            }
        }

        Item {
            Layout.fillWidth: true
        }

        // Apps | Pinned | (i), the highlight sliding between them
        Rectangle {
            id: tabs
            readonly property var items: [
                { key: "apps", icon: Icons.apps, label: "Apps", count: Launcher.apps.length, width: 132 },
                { key: "pinned", icon: Icons.pin, label: "Pinned", count: Launcher.pinned.length, width: 132 },
                { key: "games", icon: Icons.gamepad, label: "Games", count: Games.library.length, width: 132 },
                { key: "keys", icon: Icons.info, label: "", count: -1, width: 40 }
            ]
            readonly property int active: root.showKeys ? 3 : Math.max(0, root.tabOrder.indexOf(root.tab))

            implicitWidth: items.reduce((w, t) => w + t.width, 0) + 8
            implicitHeight: 38
            radius: Theme.innerRadius
            color: Theme.well

            Rectangle {
                x: 4 + tabs.items.slice(0, tabs.active).reduce((w, t) => w + t.width, 0)
                y: 4
                width: tabs.items[tabs.active].width
                height: parent.height - 8
                radius: Math.max(0, Theme.innerRadius - 3)
                color: Theme.activeTint
                border.width: Theme.borderWidth
                border.color: Theme.activeColor

                Behavior on x {
                    NumberAnimation { duration: Theme.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easing }
                }
                Behavior on width {
                    NumberAnimation { duration: Theme.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easing }
                }
            }

            Row {
                x: 4
                anchors.verticalCenter: parent.verticalCenter

                Repeater {
                    model: tabs.items

                    Item {
                        id: tabItem
                        required property var modelData
                        required property int index
                        readonly property bool active: tabs.active === index
                        readonly property color fg: active ? Theme.activeColor : tabMouse.containsMouse ? Theme.foreground : Theme.subtext

                        width: modelData.width
                        height: 30

                        Row {
                            anchors.centerIn: parent
                            spacing: Theme.padXs

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: tabItem.modelData.icon
                                horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                    Layout.preferredWidth: Theme.iconBox
                                color: tabItem.fg
                                font.family: Theme.font
                                font.pointSize: Theme.iconSm
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: tabItem.modelData.label !== ""
                                text: tabItem.modelData.label
                                color: tabItem.fg
                                font.family: Theme.font
                                font.pointSize: Theme.popupFontSize
                                font.bold: true
                            }
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: tabItem.modelData.count >= 0
                                implicitWidth: Math.max(countText.implicitWidth + 10, implicitHeight)
                                implicitHeight: countText.implicitHeight + 2
                                radius: height / 2
                                color: tabItem.active ? Theme.alpha(Theme.background, 0.25) : Theme.alpha(Theme.surface, 0.8)

                                Text {
                                    id: countText
                                    anchors.centerIn: parent
                                    text: tabItem.modelData.count
                                    color: tabItem.fg
                                    font.family: Theme.font
                                    font.pointSize: Theme.popupFontSize - 3
                                    font.bold: true
                                }
                            }
                        }

                        MouseArea {
                            id: tabMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (tabItem.modelData.key === "keys") root.showKeys = !root.showKeys
                                else root.setTab(tabItem.modelData.key)
                                root.toNormal()
                            }
                        }
                    }
                }
            }
        }
    }

    // --- mode and search ---------------------------------------------------
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 40
        radius: Theme.innerRadius
        color: Theme.alpha(Theme.background, 0.6)
        border.color: root.searching ? Theme.green : Theme.surface
        border.width: Theme.borderWidth

        Behavior on border.color {
            ColorAnimation { duration: Theme.fast }
        }

        // normal mode's keys land here
        Item {
            id: normalKeys
            Keys.onPressed: e => root.normalKey(e)
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Theme.padXs
            anchors.rightMargin: Theme.gapMd
            spacing: Theme.padSm

            // vim's mode in the statusline
            Rectangle {
                implicitWidth: modeText.implicitWidth + 16
                implicitHeight: 28
                radius: Math.max(0, Theme.innerRadius - 4)
                color: root.searching ? Theme.green : Theme.accent

                Behavior on color {
                    ColorAnimation { duration: Theme.fast }
                }

                Text {
                    id: modeText
                    anchors.centerIn: parent
                    text: root.searching ? "SEARCH" : "NORMAL"
                    color: Theme.background
                    font.family: Theme.font
                    font.pointSize: Theme.popupFontSize - 2
                    font.bold: true
                    font.letterSpacing: 1
                }
            }

            Text {
                text: root.searching || search.text !== "" ? "/" : Icons.search
                color: root.searching ? Theme.green : Theme.muted
                font.family: Theme.font
                font.pointSize: Theme.popupFontSize + 1
                font.bold: true
            }

            TextInput {
                id: search
                Layout.fillWidth: true
                Layout.fillHeight: true
                verticalAlignment: TextInput.AlignVCenter
                color: Theme.foreground
                selectionColor: Theme.alpha(Theme.accent, 0.4)
                font.family: Theme.font
                font.pointSize: Theme.popupFontSize + 1
                clip: true
                onTextChanged: root.current = 0
                onActiveFocusChanged: if (activeFocus) root.showKeys = false

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: search.text === ""
                    text: root.searching ? "An app or a sum · : emoji  = calc  > commands  / files  ! clipboard  ? ask" : "Press / to search, ? for keys"
                    color: Theme.muted
                    font: search.font
                }

                Keys.onPressed: e => {
                    const ctrl = e.modifiers & Qt.ControlModifier
                    if (e.key === Qt.Key_Down || (ctrl && e.key === Qt.Key_J)) root.select(root.current + 1)
                    else if (e.key === Qt.Key_Up || (ctrl && e.key === Qt.Key_K)) root.select(root.current - 1)
                    else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) root.activate(root.selected)
                    else if (e.key === Qt.Key_Escape) root.toNormal()
                    else return
                    e.accepted = true
                }
            }

            // showcmd: the waiting g
            Text {
                visible: root.pending !== ""
                text: root.pending
                color: Theme.accent
                font.family: Theme.font
                font.pointSize: Theme.popupFontSize + 1
                font.bold: true
            }

            Caption {
                visible: root.terms.length > 0
                text: root.entries.filter(e => e.kind === "app" || e.kind === "game").length + " / " + root.source.length
            }
        }
    }

    // --- list and preview, or the keys --------------------------------------
    Item {
        Layout.fillWidth: true
        visible: !root.minimal
        Layout.preferredHeight: 440

        RowLayout {
            anchors.fill: parent
            spacing: Theme.gapMd
            visible: !root.showKeys

            ListView {
                id: list
                Layout.preferredWidth: 410
                Layout.fillHeight: true
                clip: true
                spacing: Theme.gapXs
                boundsBehavior: Flickable.StopAtBounds
                currentIndex: root.current
                highlightFollowsCurrentItem: false
                model: ScriptModel {
                    values: root.entries
                    objectProp: "key"
                }

                delegate: Rectangle {
                    id: row
                    required property var modelData
                    required property int index
                    readonly property var kind: root.kinds[modelData.kind]
                    readonly property bool isApp: modelData.kind === "app"
                    readonly property bool selected: index === root.current
                    readonly property bool pinned: isApp && Launcher.isPinned(modelData)
                    readonly property bool hovered: rowMouse.containsMouse || pinButton.hovered

                    width: ListView.view.width
                    height: 60
                    radius: Theme.innerRadius
                    color: selected ? Theme.alpha(Theme.accent, 0.16)
                        : hovered ? Theme.alpha(Theme.surface, 0.5)
                        : "transparent"
                    border.width: Theme.borderWidth
                    border.color: selected ? Theme.alpha(Theme.accent, 0.55) : "transparent"

                    Behavior on color {
                        ColorAnimation { duration: Theme.fast }
                    }

                    MouseArea {
                        id: rowMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.activate(row.modelData)
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: Theme.gapSm
                        spacing: Theme.padSm

                        Glyph {
                            implicitWidth: 44
                            implicitHeight: 44
                            entry: row.modelData
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: Theme.gapXs

                            Text {
                                Layout.fillWidth: true
                                text: row.modelData.kind === "calc" ? "= " + row.modelData.name
                                    : row.modelData.kind === "run" ? "$ " + row.modelData.name
                                    : row.modelData.kind === "web" ? "Search “" + row.modelData.name + "”"
                                    : row.modelData.kind === "emoji" ? (row.modelData.wide ? row.modelData.name + "   " + row.modelData.label : row.modelData.label)
                                    : row.modelData.name
                                textFormat: Text.PlainText
                                color: Theme.foreground
                                font.family: Theme.font
                                font.pointSize: Theme.popupFontSize
                                elide: Text.ElideRight
                                maximumLineCount: 1
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: Theme.padXs

                                Text {
                                    text: row.kind.label
                                    color: row.kind.tint
                                    font.family: Theme.font
                                    font.pointSize: Theme.popupFontSize - 2
                                    font.bold: true
                                }
                                Text {
                                    Layout.fillWidth: true
                                    readonly property string detail: row.modelData.kind === "calc" ? row.modelData.input
                                        : row.modelData.kind === "run" ? "in sh"
                                        : row.modelData.kind === "web" ? "Google"
                                        : row.modelData.detail !== undefined ? row.modelData.detail
                                        : row.modelData.generic || row.modelData.comment
                                    visible: detail !== ""
                                    text: "· " + detail
                                    textFormat: Text.PlainText
                                    color: Theme.muted
                                    font.family: Theme.font
                                    font.pointSize: Theme.popupFontSize - 2
                                    elide: Text.ElideRight
                                }
                                Text {
                                    visible: row.pinned && root.tab === "apps"
                                    text: Icons.pin
                                    horizontalAlignment: Text.AlignHCenter
                                        verticalAlignment: Text.AlignVCenter
                                        Layout.preferredWidth: Theme.iconBox
                                    color: Theme.yellow
                                    font.family: Theme.font
                                    font.pointSize: Theme.iconSm
                                }
                            }
                        }

                        IconButton {
                            id: pinButton
                            visible: row.isApp && (row.hovered || row.selected)
                            size: 30
                            icon: row.pinned ? Icons.pinOff : Icons.pinOutline
                            tint: Theme.yellow
                            onClicked: {
                                Launcher.togglePin(row.modelData)
                                root.toNormal()
                            }
                        }
                    }
                }

                add: Transition {
                    NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Theme.fast }
                }
                remove: Transition {
                    NumberAnimation { property: "opacity"; to: 0; duration: Theme.fast }
                }
                displaced: Transition {
                    NumberAnimation { property: "y"; duration: Theme.fast; easing.type: Easing.OutCubic }
                }

                // no pins, or nothing pinned matches
                ColumnLayout {
                    anchors.centerIn: parent
                    width: parent.width - 40
                    visible: root.entries.length === 0
                    spacing: Theme.gapSm

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: root.terms.length > 0 ? Icons.search : root.tab === "pinned" ? Icons.pinOutline : Icons.apps
                        color: Theme.muted
                        font.family: Theme.font
                        font.pointSize: Theme.popupFontSize + 18
                    }
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: root.terms.length > 0 ? "Nothing matches"
                            : root.tab === "pinned" ? "Nothing pinned" : "No apps found"
                        color: Theme.subtext
                        font.family: Theme.font
                        font.pointSize: Theme.popupFontSize + 1
                        font.bold: true
                    }
                    Caption {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        text: root.terms.length > 0 ? "Esc twice drops the filter"
                            : root.tab === "pinned" ? "p on an app keeps it here"
                            : "No .desktop files on XDG_DATA_DIRS"
                        color: Theme.muted
                    }
                }
            }

            // the selected entry in full
            Rectangle {
                id: preview
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: Theme.innerRadius
                color: Theme.well
                clip: true

                readonly property var entry: root.selected
                readonly property var kind: entry ? root.kinds[entry.kind] : root.kinds.app
                readonly property bool isApp: entry?.kind === "app"

                Caption {
                    anchors.centerIn: parent
                    visible: !preview.entry
                    text: "Nothing selected"
                    color: Theme.muted
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: Theme.padMd
                    visible: !!preview.entry
                    spacing: Theme.padSm

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Theme.gapSm

                        Rectangle {
                            implicitWidth: chip.implicitWidth + 16
                            implicitHeight: chip.implicitHeight + 6
                            radius: height / 2
                            color: Theme.alpha(chip.color, 0.15)

                            Text {
                                id: chip
                                anchors.centerIn: parent
                                text: preview.kind.icon + "  " + preview.kind.label
                                color: preview.kind.tint
                                font.family: Theme.font
                                font.pointSize: Theme.popupFontSize - 1
                                font.bold: true
                            }
                        }

                        Text {
                            visible: preview.isApp && Launcher.isPinned(preview.entry)
                            text: Icons.pin + " Pinned"
                            color: Theme.yellow
                            font.family: Theme.font
                            font.pointSize: Theme.popupFontSize - 1
                            font.bold: true
                        }

                        Item {
                            Layout.fillWidth: true
                        }

                        Caption {
                            color: Theme.muted
                            text: {
                                if (!preview.isApp) return ""
                                const n = Launcher.counts[preview.entry.id] ?? 0
                                return n === 0 ? "Never launched" : "Launched " + n + (n === 1 ? " time" : " times")
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 1
                        color: Theme.cardBorder
                    }

                    // app: icon, name, what it is, the command and its actions
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        visible: preview.isApp
                        spacing: Theme.padSm

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Theme.gapMd

                            Glyph {
                                implicitWidth: 64
                                implicitHeight: 64
                                glyphSize: Theme.popupFontSize + 16
                                entry: preview.isApp ? preview.entry : null
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: Theme.gapXs

                                Text {
                                    Layout.fillWidth: true
                                    text: preview.entry?.name ?? ""
                                    textFormat: Text.PlainText
                                    color: Theme.foreground
                                    font.family: Theme.font
                                    font.pointSize: Theme.popupFontSize + 4
                                    font.bold: true
                                    elide: Text.ElideRight
                                }
                                Caption {
                                    Layout.fillWidth: true
                                    visible: text !== ""
                                    text: preview.isApp ? preview.entry.generic : ""
                                }
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            visible: text !== ""
                            text: preview.isApp ? preview.entry.comment : ""
                            textFormat: Text.PlainText
                            wrapMode: Text.Wrap
                            color: Theme.foreground
                            font.family: Theme.font
                            font.pointSize: Theme.popupFontSize
                            lineHeight: 1.15
                        }

                        Text {
                            Layout.fillWidth: true
                            text: preview.isApp ? preview.entry.entry.execString : ""
                            textFormat: Text.PlainText
                            wrapMode: Text.WrapAnywhere
                            maximumLineCount: 3
                            elide: Text.ElideRight
                            color: Theme.muted
                            font.family: Theme.font
                            font.pointSize: Theme.popupFontSize - 1
                        }

                        // the .desktop actions, on 1-9
                        Repeater {
                            model: root.actions.slice(0, 9)

                            RowLayout {
                                id: actionRow
                                required property var modelData
                                required property int index
                                spacing: Theme.padSm

                                Cap {
                                    text: actionRow.index + 1
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: actionRow.modelData.name
                                    textFormat: Text.PlainText
                                    color: actionMouse.containsMouse ? Theme.accent : Theme.foreground
                                    font.family: Theme.font
                                    font.pointSize: Theme.popupFontSize
                                    elide: Text.ElideRight

                                    MouseArea {
                                        id: actionMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.activate(preview.entry, actionRow.modelData)
                                    }
                                }
                            }
                        }

                        Item {
                            Layout.fillHeight: true
                        }
                    }

                    // calc, run, web: the input and what Enter does with it
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        visible: !!preview.entry && !preview.isApp
                        spacing: Theme.gapMd

                        // a game: its hero banner with the cover over it
                        Item {
                            id: gameArt
                            Layout.fillWidth: true
                            Layout.preferredHeight: 250
                            visible: preview.entry?.kind === "game"
                            readonly property var game: visible ? preview.entry.game : null
                            ClippingRectangle {
                                anchors.fill: parent
                                anchors.bottomMargin: 50
                                radius: Theme.innerRadius
                                color: Theme.surface
                                Image {
                                    anchors.fill: parent
                                    source: gameArt.game?.hero ? "file://" + gameArt.game.hero : ""
                                    fillMode: Image.PreserveAspectCrop
                                    sourceSize.width: 720
                                    asynchronous: true
                                }
                                Rectangle {
                                    anchors.fill: parent
                                    gradient: Gradient {
                                        GradientStop { position: 0.4; color: "transparent" }
                                        GradientStop { position: 1.0; color: Theme.alpha(Theme.background, 0.75) }
                                    }
                                }
                            }
                            ClippingRectangle {
                                x: Theme.padMd
                                anchors.bottom: parent.bottom
                                width: 133
                                height: 200
                                radius: Theme.innerRadius
                                color: Theme.surface
                                border.width: Theme.borderWidth
                                border.color: Theme.alpha(Theme.foreground, 0.15)
                                Text {
                                    anchors.centerIn: parent
                                    text: Icons.gamepad
                                    color: Theme.muted
                                    font.family: Theme.font
                                    font.pointSize: Theme.iconLg
                                }
                                Image {
                                    anchors.fill: parent
                                    source: gameArt.game?.cover ? "file://" + gameArt.game.cover : ""
                                    fillMode: Image.PreserveAspectCrop
                                    sourceSize.width: 266
                                    asynchronous: true
                                }
                            }
                        }

                        // a copied image, whole
                        Image {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 260
                            visible: preview.entry?.kind === "clip" && preview.entry.entry.kind === "image"
                            source: visible ? Clipboard.thumb(preview.entry.entry) : ""
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                        }
                        Caption {
                            Layout.fillWidth: true
                            visible: preview.entry?.kind === "calc"
                            text: preview.entry?.input ?? ""
                            textFormat: Text.PlainText
                            font.pointSize: Theme.popupFontSize + 2
                        }
                        Text {
                            Layout.fillWidth: true
                            text: preview.entry?.kind === "calc" ? "= " + preview.entry.name
                                : preview.entry?.kind === "define" ? (Lookup.result || preview.entry.name)
                                : preview.entry?.kind === "file" ? preview.entry.path.replace(Quickshell.env("HOME"), "~")
                                : preview.entry?.name ?? ""
                            textFormat: Text.PlainText
                            wrapMode: preview.entry?.kind === "define" ? Text.WordWrap : Text.WrapAnywhere
                            color: preview.entry?.kind === "calc" ? Theme.green : preview.entry?.kind === "web" ? Theme.blue : Theme.foreground
                            font.family: Theme.font
                            font.pointSize: preview.entry?.kind === "calc" ? Theme.popupFontSize + 10
                                : preview.entry?.kind === "emoji" ? (preview.entry.wide ? 26 : 48)
                                : preview.entry?.kind === "define" ? Theme.popupFontSize : Theme.popupFontSize + 2
                            font.bold: preview.entry?.kind !== "define"
                        }
                        Caption {
                            Layout.fillWidth: true
                            wrapMode: Text.WordWrap
                            color: Theme.muted
                            text: preview.entry?.kind === "calc" ? (preview.entry.currency ? "ECB rates of the day (frankfurter.dev) · Enter copies the number"
                                    : preview.entry.conversion ? "Enter copies the number" : "Enter copies the result")
                                : preview.entry?.kind === "define" ? Lookup.query + (Lookup.note ? "  ·  " + Lookup.note : "") + " · Enter copies it"
                                : preview.entry?.kind === "run" ? "Enter runs it in sh, on its own"
                                : preview.entry?.kind === "emoji" ? preview.entry.label + " · Enter copies it"
                                : preview.entry?.kind === "cmd" ? preview.entry.detail
                                : preview.entry?.kind === "file" ? "Enter opens it"
                                : preview.entry?.kind === "game" ? Games.played(preview.entry.game) + " · Enter starts it in Steam"
                                : preview.entry?.kind === "clip" ? "Enter copies it back"
                                : preview.entry?.kind === "ai" ? "Enter asks the local model (" + (Ai.model || "Ollama") + ")"
                                : "Enter opens a Google search in the browser"
                        }

                        Item {
                            Layout.fillHeight: true
                        }
                    }
                }
            }
        }

        // the (i) tab: every key, by section, in two columns
        Rectangle {
            anchors.fill: parent
            visible: root.showKeys
            radius: Theme.innerRadius
            color: Theme.well

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: Theme.padLg
                spacing: Theme.gapLg

                RowLayout {
                    spacing: Theme.padSm

                    Text {
                        text: Icons.keyboard
                        horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        color: Theme.accent
                        font.family: Theme.font
                        font.pointSize: Theme.iconLg
                    }
                    ColumnLayout {
                        spacing: 0

                        Text {
                            text: "Keys"
                            color: Theme.foreground
                            font.family: Theme.font
                            font.pointSize: Theme.popupFontSize + 3
                            font.bold: true
                        }
                        Caption {
                            text: "Vim style: it opens typing, Esc for normal mode"
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: Theme.gapXl

                    Repeater {
                        model: [root.keymap.slice(0, 2), root.keymap.slice(2)]

                        ColumnLayout {
                            id: keyColumn
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignTop
                            spacing: Theme.padMd

                            Repeater {
                                model: keyColumn.modelData

                                ColumnLayout {
                                    id: section
                                    required property var modelData
                                    spacing: Theme.padXs

                                    Text {
                                        text: section.modelData.name
                                        color: Theme.accent
                                        font.family: Theme.font
                                        font.pointSize: Theme.popupFontSize - 1
                                        font.bold: true
                                        font.capitalization: Font.AllUppercase
                                        font.letterSpacing: 1
                                    }

                                    Repeater {
                                        model: section.modelData.binds

                                        RowLayout {
                                            id: bind
                                            required property var modelData
                                            spacing: Theme.gapMd

                                            KeyCaps {
                                                Layout.preferredWidth: 140
                                                keys: bind.modelData.keys
                                            }
                                            Text {
                                                text: bind.modelData.title
                                                color: Theme.foreground
                                                font.family: Theme.font
                                                font.pointSize: Theme.popupFontSize
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // --- footer: the main keys of the mode it's in -------------------------
    Item {
        Layout.fillWidth: true
        visible: !root.minimal
        implicitHeight: hints.implicitHeight

        Row {
            id: hints
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Theme.gapLg
            visible: !root.showKeys && !root.searching

            Hint { keys: ["j", "k"]; label: "Move" }
            Hint { keys: ["Enter"]; label: "Launch" }
            Hint { keys: ["1-9"]; label: "Actions" }
            Hint { keys: ["p"]; label: root.selected && root.selected.kind === "app" && Launcher.isPinned(root.selected) ? "Unpin" : "Pin" }
            Hint { keys: ["h", "l"]; label: "Tabs" }
            Hint { keys: ["/"]; label: "Search" }
            Hint { keys: ["?"]; label: "All keys" }
            Hint { keys: ["q"]; label: "Close" }
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Theme.gapLg
            visible: !root.showKeys && root.searching

            Hint { keys: ["Ctrl+j", "Ctrl+k"]; label: "Move" }
            Hint { keys: ["Enter"]; label: "Launch" }
            Hint { keys: ["Esc"]; label: "Normal mode" }
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Theme.gapLg
            visible: root.showKeys

            Hint { keys: ["?", "Esc"]; label: "Back to the list" }
            Hint { keys: ["q"]; label: "Close" }
        }
    }
}
