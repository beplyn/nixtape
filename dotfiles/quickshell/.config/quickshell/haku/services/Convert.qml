pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Conversions for the launcher's "=": "10 km in mi", "72 f to c", "100 eur in huf".
// Currency rates: ECB daily via frankfurter.dev, fetched once a day on demand.
Singleton {
    id: root

    // unit -> [dimension, factor to base]; temperature separate
    readonly property var units: ({
        mm: ["length", 0.001], cm: ["length", 0.01], m: ["length", 1], km: ["length", 1000],
        in: ["length", 0.0254], inch: ["length", 0.0254], ft: ["length", 0.3048], foot: ["length", 0.3048], feet: ["length", 0.3048],
        yd: ["length", 0.9144], mi: ["length", 1609.344], mile: ["length", 1609.344], miles: ["length", 1609.344], nmi: ["length", 1852],
        mg: ["mass", 0.001], g: ["mass", 1], kg: ["mass", 1000], t: ["mass", 1e6], oz: ["mass", 28.349523125],
        lb: ["mass", 453.59237], lbs: ["mass", 453.59237], st: ["mass", 6350.29318],
        ml: ["volume", 0.001], cl: ["volume", 0.01], dl: ["volume", 0.1], l: ["volume", 1], m3: ["volume", 1000],
        tsp: ["volume", 0.00492892], tbsp: ["volume", 0.0147868], floz: ["volume", 0.0295735], cup: ["volume", 0.24],
        pt: ["volume", 0.473176], qt: ["volume", 0.946353], gal: ["volume", 3.78541],
        m2: ["area", 1], km2: ["area", 1e6], cm2: ["area", 1e-4], ha: ["area", 1e4], acre: ["area", 4046.8564224],
        ft2: ["area", 0.09290304], mi2: ["area", 2589988.110336],
        "m/s": ["speed", 1], ms: ["speed", 1], "km/h": ["speed", 1 / 3.6], kmh: ["speed", 1 / 3.6], kph: ["speed", 1 / 3.6],
        mph: ["speed", 0.44704], kn: ["speed", 0.514444], knots: ["speed", 0.514444],
        sec: ["time", 1], s: ["time", 1], min: ["time", 60], h: ["time", 3600], hr: ["time", 3600], d: ["time", 86400], day: ["time", 86400],
        days: ["time", 86400], wk: ["time", 604800], week: ["time", 604800], weeks: ["time", 604800], yr: ["time", 31557600], year: ["time", 31557600],
        b: ["data", 1], kb: ["data", 1e3], mb: ["data", 1e6], gb: ["data", 1e9], tb: ["data", 1e12],
        kib: ["data", 1024], mib: ["data", 1048576], gib: ["data", 1073741824], tib: ["data", 1099511627776],
        j: ["energy", 1], kj: ["energy", 1000], cal: ["energy", 4.184], kcal: ["energy", 4184], wh: ["energy", 3600], kwh: ["energy", 3.6e6],
        c: ["temp", 0], "°c": ["temp", 0], f: ["temp", 0], "°f": ["temp", 0], k: ["temp", 0]
    })

    // { code: rate against EUR }, and fetch time
    property var rates: ({})
    property real fetched: 0
    readonly property bool ratesReady: Object.keys(rates).length > 0

    function temp(v, from, to) {
        from = from.replace("°", ""); to = to.replace("°", "")
        const c = from === "c" ? v : from === "f" ? (v - 32) * 5 / 9 : v - 273.15
        return to === "c" ? c : to === "f" ? c * 9 / 5 + 32 : c + 273.15
    }

    function nice(n) {
        return String(Number(n.toPrecision(Math.abs(n) >= 1 ? 8 : 6)))
    }

    // "10 km in mi" -> { result: "6.2137119 mi", input } | { pending } | null
    function parse(text) {
        const m = text.trim().toLowerCase().match(/^(-?[\d.,]+)\s*([a-z°/²³0-9]+)\s+(?:in|to|as|->)\s+([a-z°/²³0-9]+)$/)
        if (!m) return null
        const v = Number(m[1].replace(",", "."))
        if (!isFinite(v)) return null
        const from = m[2].replace("²", "2").replace("³", "3"), to = m[3].replace("²", "2").replace("³", "3")
        const a = units[from], b = units[to]
        if (a && b && a[0] === b[0]) {
            const r = a[0] === "temp" ? temp(v, from, to) : v * a[1] / b[1]
            return { result: nice(r) + " " + m[3], input: m[1] + " " + m[2] + " in " + m[3] }
        }
        // currencies: three letters both sides
        if (/^[a-z]{3}$/.test(from) && /^[a-z]{3}$/.test(to)) {
            ensureRates()
            const F = from.toUpperCase(), T = to.toUpperCase()
            if (!ratesReady) return { pending: true, input: m[1] + " " + F + " in " + T }
            const rf = F === "EUR" ? 1 : rates[F], rt = T === "EUR" ? 1 : rates[T]
            if (!rf || !rt) return null
            return { result: (v / rf * rt).toFixed(2) + " " + T, input: m[1] + " " + F + " in " + T, currency: true }
        }
        return null
    }

    function ensureRates() {
        if (Date.now() - fetched < 86400000 && ratesReady) return
        if (!fetch.running) fetch.running = true
    }

    Process {
        id: fetch
        command: [Theme.bin.curl, "-fsS", "--max-time", "8", "https://api.frankfurter.dev/v1/latest?base=EUR"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.rates = JSON.parse(text).rates
                    root.fetched = Date.now()
                    cache.setText(JSON.stringify({ rates: root.rates, fetched: root.fetched }))
                } catch (e) {}
            }
        }
    }

    FileView {
        id: cache
        path: Quickshell.cachePath("rates.json")
        printErrors: false
        onLoaded: {
            try {
                const d = JSON.parse(text())
                root.rates = d.rates
                root.fetched = d.fetched
            } catch (e) {}
        }
    }
}
