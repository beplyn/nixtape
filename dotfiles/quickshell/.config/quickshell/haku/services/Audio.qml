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

    // outputs (speakers, headphones, HDMI…)
    readonly property var outputs: Pipewire.nodes.values.filter(n => !n.isStream && n.isSink && n.audio)
    function outputName(n) {
        return n?.nickname || n?.description || n?.name || "Output"
    }
    function setOutput(n) {
        Pipewire.preferredDefaultAudioSink = n
    }

    // playback streams with their own volume (the dashboard mixer), not recorders like
    // cava or a mic filter; properties fill in only once tracked, so direction decides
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
    // what it plays, when it says (a browser tab's title)
    function appDetail(node) {
        return node?.properties?.["media.name"] ?? ""
    }

    // the output Pipewire linked an app to, or null
    function streamOutput(node) {
        const g = Pipewire.linkGroups.values.find(g => g.source === node && g.target?.isSink && !g.target.isStream)
        return g?.target ?? null
    }
    // move an app to an output; to the default, it follows the default again
    function moveStream(node, out) {
        if (!node || !out) return
        const id = String(node.id)
        Quickshell.execDetached(out === sink
            ? ["pw-metadata", "-d", id, "target.object"]
            : ["pw-metadata", id, "target.object", out.name])
    }
    // next output after the current one (the mixer chip's click)
    function cycleStream(node) {
        const list = outputs
        if (list.length < 2) return
        const i = list.indexOf(streamOutput(node) ?? sink)
        moveStream(node, list[(i + 1) % list.length])
    }

    // Pipewire fills audio state only for bound nodes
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
