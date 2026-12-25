pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Instant replay: while a game runs, gpu-screen-recorder keeps the last minute of its
// monitor and sound in memory; Super+Alt+r saves to ~/Videos/Replays with a shutter
// sound (fullscreen hides notifications). Off in the control center stops it.
Singleton {
    id: root

    property bool enabled: true
    readonly property int seconds: 60
    readonly property string dir: Quickshell.env("HOME") + "/Videos/Replays"
    readonly property bool running: rec.running
    readonly property bool wanted: enabled && Games.running && Games.monitor !== ""
    // recorded monitor, fixed per run
    property string monitor: ""

    function toggle() {
        enabled = !enabled
        store.setText(JSON.stringify({ enabled }))
    }

    function save() {
        if (!rec.running) {
            Quickshell.execDetached([Theme.bin.notifySend, "--app-name=Replay", "--icon=media-record",
                "No replay to save", enabled ? "It runs while a game is open." : "Instant replay is off (control center)."])
            return
        }
        Quickshell.execDetached(["kill", "-USR1", String(rec.processId)])
    }

    // gpu-screen-recorder's -sc script reports saved files over IPC
    function saved(path) {
        Games.replays++
        Quickshell.execDetached(["pw-play", "--volume", String(Sounds.level),
            Sounds.dir + "camera-shutter.oga"])
        const name = path.split("/").pop()
        Quickshell.execDetached(["sh", "-c", `
            a=$(${Theme.bin.notifySend} --app-name=Replay --icon=media-record --action=open="Show" --wait "$1" "$2") || exit 0
            [ "$a" = open ] && exec ${Theme.bin.xdgOpen} "$3"`,
            "sh", "Replay saved", "The last " + root.seconds + " seconds: " + name, root.dir])
    }

    onWantedChanged: {
        if (wanted) {
            monitor = Games.monitor
            startLater.restart()
        } else {
            startLater.stop()
            rec.running = false
        }
    }
    // let the game settle on its monitor and mode first
    Timer {
        id: startLater
        interval: 3000
        onTriggered: if (root.wanted) {
            root.monitor = Games.monitor
            rec.running = true
        }
    }

    Process {
        id: rec
        command: ["sh", "-c", `mkdir -p "$1" && exec gpu-screen-recorder -w "$2" -f 60 -r "$3" -replay-storage ram -c mp4 -k h264 -bm cbr -q 30000 -a default_output -cursor no -o "$1" -sc "$4"`,
            "sh", root.dir, root.monitor, String(root.seconds), Quickshell.env("HOME") + "/.local/bin/replay-saved"]
        stderr: SplitParser {
            onRead: line => { if (/error/i.test(line)) console.warn("replay:", line) }
        }
    }

    FileView {
        id: store
        path: Quickshell.statePath("replay.json")
        printErrors: false
        onLoaded: {
            try { root.enabled = JSON.parse(text()).enabled ?? true } catch (e) {}
        }
    }

    IpcHandler {
        target: "replay"
        function save(): void { root.save() }
        function toggle(): void { root.toggle() }
        function saved(path: string): void { root.saved(path) }
        function status(): string { return JSON.stringify({ enabled: root.enabled, running: root.running, monitor: root.monitor }) }
    }
}
