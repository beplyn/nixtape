pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The followed player and its spectrum: one cava for the island and the dashboard,
// running only while something plays.
Singleton {
    id: root

    readonly property var player: Session.player
    readonly property bool playing: player?.isPlaying ?? false
    // bar heights 0..7, as cava.conf's ascii range gives them
    property var spectrum: []

    // the cover's own colour, for the player views (island, dashboard): its most
    // vivid one that reads on the dark surfaces; the theme's accent with no cover,
    // or a grey one
    property color tint: Theme.accent
    Behavior on tint {
        ColorAnimation { duration: Theme.slow }
    }
    readonly property color coverColour: {
        const url = player?.trackArtUrl ?? ""
        if (url === "") return Theme.accent
        let best = null
        let bestScore = 0.12
        for (const c of quantizer.colors) {
            const score = c.hsvSaturation * (1 - Math.abs(c.hsvValue - 0.75))
            if (c.hsvSaturation > 0.3 && c.hsvValue > 0.25 && score > bestScore) {
                best = c
                bestScore = score
            }
        }
        if (!best) return Theme.accent
        // lifted to a bright, even lightness so it reads like the accent does
        return Qt.hsla(best.hslHue, Math.min(0.85, Math.max(0.5, best.hslSaturation)), 0.65, 1)
    }
    onCoverColourChanged: tint = coverColour

    ColorQuantizer {
        id: quantizer
        source: root.player?.trackArtUrl ?? ""
        depth: 3
        rescaleSize: 64
    }

    function time(secs) {
        const s = Math.max(0, Math.floor(secs))
        return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0")
    }

    Process {
        running: root.playing
        command: [Theme.bin.cava, "-p", Theme.bin.cavaConfig]
        stdout: SplitParser {
            onRead: line => root.spectrum = line.split(";").filter(v => v !== "").map(Number)
        }
        onRunningChanged: if (!running) root.spectrum = []
    }
}
