pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

// Who is listening, watching or looking: the apps Pipewire links to a microphone,
// a camera or a shared screen (xdg-desktop-portal-hyprland's stream), for the bar's
// privacy pill. haku's own cava hears the speakers, not a mic, and the rnnoise filter
// is part of the mic itself: neither counts.
Singleton {
    id: root

    // [{ node, name }] each, one entry per app
    readonly property var mic: users(g => isMic(g.source))
    readonly property var camera: users(g => isCamera(g.source))
    readonly property var screen: users(g => isScreen(g.source))
    readonly property bool active: mic.length > 0 || camera.length > 0 || screen.length > 0

    function isMic(n) {
        return n?.type === PwNodeType.AudioSource
    }
    function isScreen(n) {
        return (n?.name ?? "").startsWith("xdph-streaming")
    }
    function isCamera(n) {
        return n?.type === PwNodeType.VideoSource && !isScreen(n)
    }

    // an app's own stream, not a filter or loopback in the middle of the chain
    function isApp(n) {
        if (!n?.isStream) return false
        const p = n.properties ?? {}
        return !p["node.link-group"] && !p["stream.capture.sink"]
    }

    function appName(n) {
        const p = n?.properties ?? {}
        return p["application.name"] || p["application.process.binary"] || n?.description || n?.name || "An app"
    }

    function users(test) {
        const out = []
        const seen = []
        for (const g of Pipewire.linkGroups.values) {
            if (!test(g) || !isApp(g.target)) continue
            const name = appName(g.target)
            if (seen.includes(name)) continue
            seen.push(name)
            out.push({ node: g.target, name: name })
        }
        return out
    }

    // stream properties only fill in once tracked
    PwObjectTracker {
        objects: Pipewire.linkGroups.values.map(g => g.target).filter(n => n?.isStream)
    }
}
