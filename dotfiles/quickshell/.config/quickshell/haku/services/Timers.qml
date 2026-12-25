pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// One countdown (timer or pomodoro) and one stopwatch, on disk so reloads and crashes
// keep them. A finished countdown notifies; a pomodoro moves to its break or back.
Singleton {
    id: root

    // "" | "timer" | "focus" | "break" | "long"
    property string phase: ""
    property string label: ""
    property real endsAt: 0      // ms epoch, while running
    property real left: 0        // ms, while paused
    property real total: 0       // ms, for the ring
    property bool paused: false
    property int round: 0        // pomodoros done in this run

    readonly property bool active: phase !== ""
    readonly property bool pomodoro: phase === "focus" || phase === "break" || phase === "long"
    readonly property real remaining: !active ? 0 : paused ? left : Math.max(0, endsAt - now)
    readonly property real progress: total > 0 ? 1 - remaining / total : 0

    readonly property int focusMin: 25
    readonly property int breakMin: 5
    readonly property int longMin: 15

    property bool swActive: false
    property bool swRunning: false
    property real swStart: 0     // ms epoch of the current run
    property real swBefore: 0    // ms from earlier runs
    property var laps: []

    // finished by day: { "yyyy-MM-dd": { pomodoros, minutes } }, a month kept
    property var log: ({})
    function logged(d) {
        return log[Qt.formatDate(d, "yyyy-MM-dd")] ?? { pomodoros: 0, minutes: 0 }
    }
    function record(minutes, pomodoro) {
        const k = Qt.formatDate(new Date(), "yyyy-MM-dd")
        const l = Object.assign({}, log)
        const day = Object.assign({ pomodoros: 0, minutes: 0 }, l[k])
        day.minutes += Math.round(minutes)
        if (pomodoro) day.pomodoros += 1
        l[k] = day
        const keep = {}
        for (const key of Object.keys(l).sort().slice(-31)) keep[key] = l[key]
        log = keep
    }
    readonly property real swElapsed: !swActive ? 0 : swBefore + (swRunning ? now - swStart : 0)

    property real now: Date.now()

    function clock(ms) {
        const s = Math.max(0, Math.round(ms / 1000))
        const h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60), sec = s % 60
        const mm = String(m).padStart(h > 0 ? 2 : 1, "0") + ":" + String(sec).padStart(2, "0")
        return h > 0 ? h + ":" + mm : mm
    }

    function phaseName(p) {
        return p === "focus" ? "Focus" : p === "break" ? "Break" : p === "long" ? "Long break" : (label || "Timer")
    }

    function start(minutes, name) {
        begin("timer", minutes * 60000)
        label = name ?? ""
    }

    function startPomodoro() {
        round = 0
        begin("focus", focusMin * 60000)
    }

    function begin(p, ms) {
        phase = p
        total = ms
        left = ms
        endsAt = Date.now() + ms
        paused = false
        label = ""
        save()
    }

    function togglePause() {
        if (!active) return
        if (paused) { endsAt = Date.now() + left; paused = false }
        else { left = Math.max(0, endsAt - Date.now()); paused = true }
        save()
    }

    function addMinutes(m) {
        if (!active) return
        if (paused) left += m * 60000
        else endsAt += m * 60000
        total += m * 60000
        save()
    }

    function cancel() {
        phase = ""
        round = 0
        save()
    }

    function skip() {
        if (active) finish(false)
    }

    function finish(notify) {
        const was = phase
        if (notify) say(was === "timer" ? phaseName(was) + " done" : phaseName(was) + " over",
            was === "focus" ? "Time for a break" : was === "timer" ? (label ? "" : clock(total)) : "Back to focus")
        if (was === "focus" || was === "timer") record(total / 60000, was === "focus")
        if (was === "focus") {
            round += 1
            begin(round % 4 === 0 ? "long" : "break", (round % 4 === 0 ? longMin : breakMin) * 60000)
        } else if (was === "break" || was === "long") {
            begin("focus", focusMin * 60000)
        } else {
            phase = ""
            save()
        }
    }

    function say(summary, body) {
        Quickshell.execDetached([Theme.bin.notifySend, "-a", "Timer", "-i", "alarm-symbolic", summary, body])
    }

    function swToggle() {
        if (!swActive) { swActive = true; swBefore = 0; laps = [] }
        if (swRunning) { swBefore += Date.now() - swStart; swRunning = false }
        else { swStart = Date.now(); swRunning = true }
        save()
    }

    function swLap() {
        if (swActive) { laps = [swElapsed].concat(laps).slice(0, 20); save() }
    }

    function swReset() {
        swActive = false
        swRunning = false
        swBefore = 0
        laps = []
        save()
    }

    // second tick while anything runs
    Timer {
        interval: 250
        repeat: true
        running: (root.active && !root.paused) || root.swRunning
        onTriggered: {
            root.now = Date.now()
            if (root.active && !root.paused && root.remaining <= 0) root.finish(true)
        }
    }

    property bool loaded: false

    function save() {
        if (!loaded) return
        store.setText(JSON.stringify({ phase, label, endsAt, left, total, paused, round,
            swActive, swRunning, swStart, swBefore, laps, log }))
    }

    FileView {
        id: store
        path: Quickshell.statePath("timers.json")
        atomicWrites: true
        printErrors: false
        onLoaded: {
            try {
                const d = JSON.parse(text())
                for (const k of ["phase", "label", "endsAt", "left", "total", "paused", "round",
                                 "swActive", "swRunning", "swStart", "swBefore", "laps", "log"])
                    if (d[k] !== undefined) root[k] = d[k]
            } catch (e) {}
            root.now = Date.now()
            root.loaded = true
        }
        onLoadFailed: root.loaded = true
    }

    IpcHandler {
        target: "timers"
        function start(minutes: int): void { root.start(minutes) }
        function pomodoro(): void { root.startPomodoro() }
        function pause(): void { root.togglePause() }
        function cancel(): void { root.cancel() }
        function stopwatch(): void { root.swToggle() }
    }
}
