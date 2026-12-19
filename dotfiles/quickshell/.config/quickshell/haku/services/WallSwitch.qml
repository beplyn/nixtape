pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Changing the wallpaper with a transition. hyprpaper swaps at once, so the new
// picture is first drawn over the old by the shell (wallpapers/WallTransition: a
// slanted wipe on every monitor, under the windows); once it covers the screen,
// `wallpaper set` hands it to hyprpaper and the drawing goes away.
Singleton {
    id: root

    // the picture coming in, while a transition runs
    property string source: ""
    property bool active: false
    // monitors whose wipe has finished
    property int done: 0
    // how this one comes in: "wipe" (the slanted sweep) or "dissolve" (burning
    // through noise, shaders/dissolve.frag), picked at random each time
    property string style: "wipe"

    function change(path) {
        if (path === "" || root.active) return
        root.source = path
        root.style = root.shadersReady && Math.random() < 0.5 ? "dissolve" : "wipe"
        root.done = 0
        root.active = true
        safety.restart()
    }

    // the compiled shaders (shaders/build.sh, at startup: the repo keeps no binaries)
    readonly property string shaderDir: Quickshell.cachePath("shaders")
    property bool shadersReady: false
    Process {
        running: true
        command: [Quickshell.shellPath("shaders/build.sh"), root.shaderDir]
        onExited: code => root.shadersReady = code === 0
    }

    // --- parallax (wallpapers/WallParallax) ---------------------------------
    // The shell draws the wallpaper itself, a little larger than the screen, and
    // slides it as the workspaces go up and down. hyprpaper stays under it.
    // the picture now, as `wallpaper set` linked it
    property string current: ""
    // how much larger than the screen: the room it has to slide in
    readonly property real zoom: 0.06
    // where in that room a monitor's workspace puts it: 0 for the first, 1 for the ninth
    function shift(monitor) {
        return (Math.min(9, Wm.activeWorkspaceNumber(monitor)) - 1) / 8
    }
    // still while gaming: GameMode drops the drawing for hyprpaper's
    readonly property bool parallax: !GameMode.active

    Process {
        id: readCurrent
        running: true
        command: ["readlink", "-f", Quickshell.env("HOME") + "/.cache/wallpapers/current.jpg"]
        stdout: StdioCollector {
            onStreamFinished: if (text.trim() !== "") root.current = text.trim()
        }
    }
    // changed by `wallpaper` from a terminal too: look again now and then
    Timer {
        running: true
        repeat: true
        interval: 15000
        onTriggered: readCurrent.running = true
    }

    // a random one of the folder, like `wallpaper random`, but through the wipe
    function random() {
        if (!pick.running) pick.running = true
    }

    // a monitor's wipe is over; when all are, the real wallpaper follows
    function screenDone() {
        root.done++
        if (root.done >= Quickshell.screens.length) root.commit()
    }

    function commit() {
        safety.stop()
        if (!setter.running) setter.running = true
    }

    Process {
        id: setter
        command: [Theme.bin.wallpaper, "set", root.source]
        // hyprpaper decodes it after the call returns: a moment more before letting go
        onExited: {
            root.current = root.source
            release.restart()
        }
    }

    Timer {
        id: release
        interval: 450
        onTriggered: root.active = false
    }

    // a picture that never loads doesn't leave the wipe up
    Timer {
        id: safety
        interval: 6000
        onTriggered: root.commit()
    }

    Process {
        id: pick
        command: ["sh", "-c", "now=$(readlink \"$HOME/.cache/wallpapers/current.jpg\"); "
            + "find \"$HOME/.cache/wallpapers\" -maxdepth 1 -name '*.jpg' ! -name current.jpg | grep -vxF \"$now\" | shuf -n1"]
        stdout: StdioCollector {
            onStreamFinished: root.change(text.trim())
        }
    }

    IpcHandler {
        target: "wallpaper"
        function set(path: string): void { root.change(path) }
        function random(): void { root.random() }
    }
}
