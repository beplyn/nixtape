pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Synced lyrics from lrclib.net (no key): title, artist and length are sent on track
// change. Video titles ("Artist - Song (Official Video)") are tidied first.
Singleton {
    id: root

    // [{ time: seconds, text }]
    property var lines: []
    property string key: ""
    readonly property bool has: lines.length > 0

    readonly property var player: Media.player
    readonly property real position: player?.position ?? 0
    // current line: the last started
    readonly property int index: {
        if (!has) return -1
        let i = -1
        for (let j = 0; j < lines.length; j++) {
            if (lines[j].time <= position + 0.3) i = j
            else break
        }
        return i
    }
    readonly property string current: index >= 0 ? lines[index].text : ""
    readonly property string next: index + 1 < lines.length ? lines[index + 1].text : ""

    // tidy video and remaster titles
    function tidy(s) {
        return (s ?? "").replace(/\s*[\(\[][^\)\]]*(official|video|audio|lyric|visualizer|remaster|hd|4k|mv)[^\)\]]*[\)\]]/gi, "")
            .replace(/\s+/g, " ").trim()
    }
    readonly property var wanted: {
        let title = tidy(player?.trackTitle), artist = (player?.trackArtist ?? "").replace(/ - Topic$/, "").trim()
        const dash = title.indexOf(" - ")
        if (dash > 0) {
            artist = title.slice(0, dash).trim()
            title = title.slice(dash + 3).trim()
        }
        return { title, artist, length: Math.round(player?.length ?? 0) }
    }
    onWantedChanged: lookup.restart()

    // settle first: title and artist arrive separately
    Timer {
        id: lookup
        interval: 800
        onTriggered: {
            const w = root.wanted
            const k = w.artist + "\n" + w.title
            if (k === root.key) return
            root.key = k
            root.lines = []
            if (w.title === "" || w.artist === "") return
            const q = "artist_name=" + encodeURIComponent(w.artist) + "&track_name=" + encodeURIComponent(w.title)
                + (w.length > 0 ? "&duration=" + w.length : "")
            fetch.command = ["sh", "-c",
                Theme.bin.curl + " -fsS --max-time 8 \"$1\" || " + Theme.bin.curl + " -fsS --max-time 8 \"$2\"", "sh",
                "https://lrclib.net/api/get?" + q,
                "https://lrclib.net/api/search?" + q]
            fetch.running = true
        }
    }

    function parse(text) {
        let d
        try { d = JSON.parse(text) } catch (e) { return [] }
        if (Array.isArray(d)) d = d.find(r => r.syncedLyrics) ?? null
        const lrc = d?.syncedLyrics ?? ""
        const out = []
        for (const line of lrc.split("\n")) {
            const m = line.match(/^\[(\d+):(\d+(?:\.\d+)?)\]\s*(.*)$/)
            if (m) out.push({ time: Number(m[1]) * 60 + Number(m[2]), text: m[3] || "♪" })
        }
        return out
    }

    Process {
        id: fetch
        stdout: StdioCollector {
            onStreamFinished: {
                const k = root.key
                const parsed = root.parse(text)
                if (k === root.key) root.lines = parsed
            }
        }
    }
}
