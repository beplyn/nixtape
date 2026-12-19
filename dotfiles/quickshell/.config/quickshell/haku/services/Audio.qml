pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

Singleton {
    id: root

    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property PwNode source: Pipewire.defaultAudioSource
    readonly property real volume: sink?.audio?.volume ?? 0
    readonly property bool muted: sink?.audio?.muted ?? false
    readonly property bool micMuted: source?.audio?.muted ?? false
    readonly property real micVolume: source?.audio?.volume ?? 0
    readonly property int percent: Math.round(volume * 100)

    // the outputs to choose from (speakers, headphones, HDMI…)
    readonly property var outputs: Pipewire.nodes.values.filter(n => !n.isStream && n.isSink && n.audio)
    function outputName(n) {
        return n?.nickname || n?.description || n?.name || "Output"
    }
    function setOutput(n) {
        Pipewire.preferredDefaultAudioSink = n
    }

    // apps playing sound, each with its own volume (the mixer in the dashboard)
    // (playback streams only: not recorders like cava, nor a mic filter)
    // (a stream's properties only fill in once tracked, so the direction decides)
    readonly property var streams: Pipewire.nodes.values.filter(n => n.isStream && n.audio && n.isSink)

    function appName(node) {
        const p = node?.properties ?? {}
        return p["application.name"] || node?.description || node?.nickname || node?.name || "App"
    }
    function appIcon(node) {
        const p = node?.properties ?? {}
        const name = p["application.icon-name"] || p["application.process.binary"] || appName(node).toLowerCase()
        return Quickshell.iconPath(DesktopEntries.heuristicLookup(name)?.icon ?? name, "audio-volume-high")
    }
    // what it's playing, when it says (a browser tab's title, say)
    function appDetail(node) {
        return node?.properties?.["media.name"] ?? ""
    }

    // the output an app's sound goes to (the one Pipewire linked it to), or null
    function streamOutput(node) {
        const g = Pipewire.linkGroups.values.find(g => g.source === node && g.target?.isSink && !g.target.isStream)
        return g?.target ?? null
    }
    // send one app to another output; to the default one, it follows the default again
    function moveStream(node, out) {
        if (!node || !out) return
        const id = String(node.id)
        Quickshell.execDetached(out === sink
            ? ["pw-metadata", "-d", id, "target.object"]
            : ["pw-metadata", id, "target.object", out.name])
    }
    // the next output after the one it plays on (the mixer's chip, on a click)
    function cycleStream(node) {
        const list = outputs
        if (list.length < 2) return
        const i = list.indexOf(streamOutput(node) ?? sink)
        moveStream(node, list[(i + 1) % list.length])
    }

    // Pipewire only fills in audio state for bound nodes.
    PwObjectTracker {
        objects: [root.sink, root.source].filter(n => n).concat(root.streams)
    }

    function setVolume(v) {
        if (sink?.audio) {
            sink.audio.muted = false
            sink.audio.volume = Math.max(0, Math.min(1, v))
        }
    }

    function step(delta) {
        setVolume(volume + delta)
    }

    function setMicVolume(v) {
        if (source?.audio) {
            source.audio.muted = false
            source.audio.volume = Math.max(0, Math.min(1, v))
        }
    }

    function toggleMute() {
        if (sink?.audio) sink.audio.muted = !sink.audio.muted
    }

    function toggleMicMute() {
        if (source?.audio) source.audio.muted = !source.audio.muted
    }
}
