pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Weather where the night light thinks we are, from open-meteo (no key), every 30
// minutes; the last answer is on disk for instant reloads.
Singleton {
    id: root

    property bool ready: false
    property real updated: 0
    // { temp, feels, code, day, wind, humidity }
    property var now: null
    // next 24 hours: [{ time, temp, code, rain, day }]
    property var hours: []
    // next two hours by quarter (open-meteo's 15-minute data): [{ time, mm }], and minutes
    // until rain (-1: none within the hour, 0: raining)
    property var quarters: []
    readonly property int rainIn: {
        const now = Date.now()
        for (const q of quarters) {
            const t = new Date(q.time).getTime()
            if (t + 15 * 60000 < now) continue
            if (t - now > 60 * 60000) break
            if (q.mm >= 0.1) return Math.max(0, Math.round((t - now) / 60000))
        }
        return -1
    }
    // six days: [{ date, code, max, min, rain, sunrise, sunset }]
    property var days: []

    readonly property string icon: now ? Icons.weather(now.code, now.day) : Icons.cloudy
    readonly property string temp: now ? Math.round(now.temp) + "°" : "—"

    function describe(code) {
        if (code === 0) return "Clear"
        if (code === 1) return "Mostly clear"
        if (code === 2) return "Partly cloudy"
        if (code === 3) return "Overcast"
        if (code === 45 || code === 48) return "Fog"
        if (code >= 51 && code <= 55) return "Drizzle"
        if (code === 56 || code === 57) return "Freezing drizzle"
        if (code >= 61 && code <= 65) return code === 65 ? "Heavy rain" : "Rain"
        if (code === 66 || code === 67) return "Freezing rain"
        if (code >= 71 && code <= 75) return code === 75 ? "Heavy snow" : "Snow"
        if (code === 77) return "Snow grains"
        if (code >= 80 && code <= 82) return "Showers"
        if (code === 85 || code === 86) return "Snow showers"
        if (code >= 95) return "Thunderstorm"
        return "—"
    }

    readonly property string url: "https://api.open-meteo.com/v1/forecast"
        + "?latitude=" + NightLight.latitude.toFixed(2) + "&longitude=" + NightLight.longitude.toFixed(2)
        + "&current=temperature_2m,apparent_temperature,weather_code,is_day,wind_speed_10m,relative_humidity_2m"
        + "&hourly=temperature_2m,weather_code,precipitation_probability,is_day"
        + "&minutely_15=precipitation&forecast_minutely_15=8"
        + "&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max,sunrise,sunset"
        + "&timezone=auto&forecast_days=6"

    function refresh() {
        if (!fetch.running) fetch.running = true
    }

    function parse(text) {
        let d
        try { d = JSON.parse(text) } catch (e) { return false }
        if (!d.current || !d.hourly || !d.daily) return false
        const c = d.current
        now = { temp: c.temperature_2m, feels: c.apparent_temperature, code: c.weather_code,
                day: c.is_day === 1, wind: c.wind_speed_10m, humidity: c.relative_humidity_2m }
        // from the current hour
        const h = d.hourly
        const hourNow = c.time.slice(0, 13)
        const start = Math.max(0, h.time.findIndex(t => t.slice(0, 13) === hourNow))
        const hs = []
        for (let i = start; i < Math.min(h.time.length, start + 24); i++)
            hs.push({ time: h.time[i], temp: h.temperature_2m[i], code: h.weather_code[i],
                      rain: h.precipitation_probability[i] ?? 0, day: h.is_day[i] === 1 })
        hours = hs
        const m = d.minutely_15
        quarters = m ? m.time.map((t, i) => ({ time: t, mm: m.precipitation[i] ?? 0 })) : []
        const y = d.daily
        days = y.time.map((t, i) => ({ date: t, code: y.weather_code[i], max: y.temperature_2m_max[i],
            min: y.temperature_2m_min[i], rain: y.precipitation_probability_max[i] ?? 0,
            sunrise: y.sunrise[i], sunset: y.sunset[i] }))
        ready = true
        return true
    }

    Timer {
        // quarter hours, for the rain notice
        interval: 15 * 60 * 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }

    Process {
        id: fetch
        command: [Theme.bin.curl, "-fsS", "--max-time", "15", root.url]
        stdout: StdioCollector {
            onStreamFinished: {
                if (root.parse(text)) {
                    root.updated = Date.now()
                    cache.setText(text)
                }
            }
        }
    }

    FileView {
        id: cache
        path: Quickshell.cachePath("weather.json")
        printErrors: false
        atomicWrites: true
        onLoaded: if (!root.ready) root.parse(text())
    }

    IpcHandler {
        target: "weather"
        function refresh(): void { root.refresh() }
    }
}
