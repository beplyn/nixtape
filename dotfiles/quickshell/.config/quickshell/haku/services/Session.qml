pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Mpris

// Session actions and the followed media player, shared by the panels.
Singleton {
    id: root

    // followed player: one playing, else the last that played (so pause keeps it), else
    // one with a track
    property MprisPlayer last: null
    readonly property MprisPlayer player: {
        const players = Mpris.players.values
        return players.find(p => p.isPlaying)
            ?? (players.includes(last) ? last : null)
            ?? players.find(p => (p.trackTitle ?? "") !== "")
            ?? players[0] ?? null
    }
    onPlayerChanged: if (player?.isPlaying) last = player
    Instantiator {
        model: Mpris.players
        delegate: Connections {
            required property MprisPlayer modelData
            target: modelData
            function onIsPlayingChanged() { if (modelData.isPlaying) root.last = modelData }
        }
    }

    function run(cmd) {
        Quickshell.execDetached(["sh", "-c", cmd])
    }

    function mixer() { Quickshell.execDetached([Theme.bin.mixer]) }
    function wallpaper() { Panels.open("wallpapers") }
    function randomWallpaper() { WallSwitch.random() }
    function lock() { run(Theme.bin.lock) }
    function logout() { Wm.quit() }
    function suspend() { Quickshell.execDetached([Theme.bin.systemctl, "suspend"]) }
    function reboot() { Quickshell.execDetached([Theme.bin.systemctl, "reboot"]) }
    function poweroff() { Quickshell.execDetached([Theme.bin.systemctl, "poweroff"]) }
}
