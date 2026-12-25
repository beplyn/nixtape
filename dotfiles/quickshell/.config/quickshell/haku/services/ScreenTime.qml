pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland

// Screen time: the focused app per ten-second tick, per day. Idle time (two minutes
// without input, unless idle is inhibited, e.g. video) doesn't count. Two weeks kept.
Singleton {
    id: root

    // { "yyyy-MM-dd": { appId: seconds } }
    property var days: ({})
    property bool loaded: false
    readonly property int tick: 10

    readonly property string today: Qt.formatDate(clock.date ?? new Date(), "yyyy-MM-dd")
    readonly property var todayApps: days[today] ?? ({})
    readonly property int todayTotal: Object.values(todayApps).reduce((a, b) => a + b, 0)
    // [{ app, seconds }], most first
    readonly property var todayTop: Object.entries(todayApps).map(([app, seconds]) => ({ app, seconds }))
        .sort((a, b) => b.seconds - a.seconds)
    // last seven days, oldest first: [{ date, total }]
    readonly property var week: {
        const out = []
        for (let i = 6; i >= 0; i--) {
            const d = new Date(clock.date.getFullYear(), clock.date.getMonth(), clock.date.getDate() - i)
            const k = Qt.formatDate(d, "yyyy-MM-dd")
            out.push({ date: d, total: Object.values(days[k] ?? {}).reduce((a, b) => a + b, 0) })
        }
        return out
    }

    function span(s) {
        const m = Math.round(s / 60)
        if (m < 60) return m + "m"
        return Math.floor(m / 60) + "h " + (m % 60) + "m"
    }

    // desktop entry name, else the id
    function name(app) {
        return DesktopEntries.heuristicLookup(app)?.name ?? app
    }
    function icon(app) {
        return Quickshell.iconPath(DesktopEntries.heuristicLookup(app)?.icon ?? app, "application-x-executable")
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    IdleMonitor {
        id: idle
        timeout: 120
        respectInhibitors: true
    }

    Timer {
        interval: root.tick * 1000
        running: root.loaded
        repeat: true
        onTriggered: {
            if (idle.isIdle) return
            const t = Hyprland.activeToplevel
            const app = t?.wayland?.appId || t?.lastIpcObject?.class || ""
            if (app === "") return
            const d = Object.assign({}, root.days)
            const day = Object.assign({}, d[root.today] ?? {})
            day[app] = (day[app] ?? 0) + root.tick
            d[root.today] = day
            root.days = d
        }
    }

    // saved every minute
    Timer {
        interval: 60000
        running: root.loaded
        repeat: true
        onTriggered: root.save()
    }

    function save() {
        const keep = Object.keys(days).sort().slice(-14)
        const out = {}
        for (const k of keep) out[k] = days[k]
        store.setText(JSON.stringify(out))
    }

    FileView {
        id: store
        path: Quickshell.statePath("screentime.json")
        atomicWrites: true
        printErrors: false
        onLoaded: {
            try { root.days = JSON.parse(text()) } catch (e) {}
            root.loaded = true
        }
        onLoadFailed: root.loaded = true
    }
}
