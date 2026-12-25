pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Screenshots: the focused screen is captured and frozen under shot/ShotOverlay.qml for
// picking and drawing; Enter or Ctrl+C saves to ~/Pictures/Screenshots and copies.
Singleton {
    id: root

    property bool active: false
    // captured output: name, position, windows (for click-to-pick)
    property string output: ""
    property var monitor: null
    property var windows: []
    readonly property string file: Quickshell.cachePath("shot.png")
    property int stamp: 0
    readonly property string dir: Quickshell.env("HOME") + "/Pictures/Screenshots"

    function area() {
        if (active || capture.running) return
        capture.running = true
    }

    function cancel() {
        active = false
    }

    // captured screen's window under a point (screen-local), front first
    function windowAt(x, y) {
        return windows.find(w => x >= w.x && y >= w.y && x < w.x + w.width && y < w.y + w.height) ?? null
    }

    // stage as png: saved, copied, announced
    function save(stage) {
        const path = dir + "/screenshot_" + Qt.formatDateTime(new Date(), "yyyy-MM-dd_HH-mm-ss") + ".png"
        stage.grabToImage(result => {
            if (!result.saveToFile(path)) {
                Quickshell.execDetached(["notify-send", "--app-name=Screenshot", "Screenshot failed", "Couldn't write " + path])
                root.active = false
                return
            }
            root.active = false
            Sounds.play("camera-shutter")
            Quickshell.execDetached(["sh", "-c", `
                wl-copy --type image/png < "$1"
                a=$(notify-send --app-name=Screenshot --icon="$1" --hint="string:image-path:$1" \\
                    --action=open=Open --action=folder=Folder --wait \\
                    "Screenshot saved" "$(basename "$1") · copied to clipboard") || exit 0
                case "$a" in
                    open) xdg-open "$1" ;;
                    folder) xdg-open "$(dirname "$1")" ;;
                esac`, "sh", path])
        })
    }

    // focused output into the cache, with current monitors and windows
    Process {
        id: capture
        command: ["sh", "-c", `
            m=$(hyprctl -j monitors) && c=$(hyprctl -j clients) || exit 1
            o=$(printf '%s' "$m" | jq -r '.[] | select(.focused).name')
            mkdir -p "$(dirname "$1")" "$2"
            grim -o "$o" "$1" || exit 1
            printf '%s' "$m" | jq -c '.[] | select(.focused)'
            printf '%s' "$c" | jq -c '.'`, "sh", root.file, root.dir]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n")
                if (lines.length < 2) return
                try {
                    const m = JSON.parse(lines[0])
                    const ws = m.activeWorkspace?.id
                    root.monitor = m
                    root.output = m.name
                    root.windows = JSON.parse(lines[1])
                        .filter(w => w.mapped && !w.hidden && (w.workspace?.id === ws || w.pinned) && w.monitor === m.id)
                        .sort((a, b) => (b.floating - a.floating) || (a.focusHistoryID - b.focusHistoryID))
                        .map(w => ({ x: w.at[0] - m.x, y: w.at[1] - m.y, width: w.size[0], height: w.size[1], title: w.title }))
                    root.stamp++
                    root.active = true
                } catch (e) {
                    console.warn("shot:", e)
                }
            }
        }
    }

    IpcHandler {
        target: "shot"
        function area(): void { root.area() }
        function cancel(): void { root.cancel() }
    }
}
