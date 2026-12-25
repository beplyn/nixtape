pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Wallpaper changes with a transition: hyprpaper swaps at once, so the shell draws the
// new picture over the old (WallTransition, under the windows), then `wallpaper set`
// hands it to hyprpaper and the drawing goes.
Singleton {
    id: root

    // incoming picture during a transition
    property string source: ""
    property bool active: false
    // monitors whose wipe finished
    property int done: 0
    // "wipe" (slanted sweep) or "dissolve" (noise burn, shaders/dissolve.frag), random
    property string style: "wipe"

    function change(path) {
        if (path === "" || root.active) return
        root.source = path
        root.style = root.shadersReady && Math.random() < 0.5 ? "dissolve" : "wipe"
        root.done = 0
        root.active = true
        safety.restart()
    }

    // shaders compiled at startup (shaders/build.sh): no binaries in the repo
    readonly property string shaderDir: Quickshell.cachePath("shaders")
    property bool shadersReady: false
    Process {
        running: true
        command: [Quickshell.shellPath("shaders/build.sh"), root.shaderDir]
        onExited: code => root.shadersReady = code === 0
    }

    // The shell draws the wallpaper slightly oversized and slides it with the workspaces;
    // hyprpaper stays under it.
    // current picture, as `wallpaper set` linked it
    property string current: ""
    // oversize: the room to slide
    readonly property real zoom: 0.06
    // position per workspace: 0 first, 1 ninth
    function shift(monitor) {
        return (Math.min(9, Wm.activeWorkspaceNumber(monitor)) - 1) / 8
    }
    // still while gaming: GameMode hands over to hyprpaper
    readonly property bool parallax: !GameMode.active

    Process {
        id: readCurrent
        running: true
        command: ["readlink", "-f", Quickshell.env("HOME") + "/.cache/wallpapers/current.jpg"]
        stdout: StdioCollector {
            onStreamFinished: if (text.trim() !== "") root.current = text.trim()
        }
    }
    // `wallpaper` may change it from a terminal: recheck now and then
    Timer {
        running: true
        repeat: true
        interval: 15000
        onTriggered: readCurrent.running = true
    }

    // random from the folder, like `wallpaper random`, with the wipe
    function random() {
        if (!pick.running) pick.running = true
    }

    // one monitor done; when all are, the real wallpaper follows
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
        // hyprpaper decodes after the call returns: wait a moment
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
