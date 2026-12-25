pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// Heads-ups, each once until cleared (via the shell's notifications):
//   GPU memory over 90% (a full card once took Hyprland down): names Ollama's loaded
//     models, with a button to free them.
//   a gadget (the phone, headphones) below 15% and not charging
//   rain starting within the hour, while it's dry now
//   50 minutes at the screen without a break (five minutes away), then every 30
Singleton {
    id: root

    readonly property real vram: Stats.vramTotalGiB > 0 ? Stats.vramUsedGiB / Stats.vramTotalGiB : 0
    readonly property bool gpuHigh: vram >= 0.9
    readonly property int vramPercent: Math.round(vram * 100)
    property bool gpuWarned: false

    onGpuHighChanged: {
        if (gpuHigh && !gpuWarned) {
            gpuWarned = true
            gpuNotice.running = true
        }
    }
    onVramChanged: if (vram < 0.8) gpuWarned = false

    // Ollama's models, then the notice; "Free the GPU" unloads all
    Process {
        id: gpuNotice
        command: ["sh", "-c", `
            used="$1"
            models=$(curl -fsS --max-time 2 http://127.0.0.1:11434/api/ps 2>/dev/null \\
                | jq -r '.models[]? | "\\(.name) (\\(.size_vram / 1073741824 | floor) GiB)"' | paste -sd ', ')
            if [ -n "$models" ]; then
                a=$(notify-send --app-name=Shell --urgency=critical --icon=dialog-warning \\
                    --action=free="Free the GPU" --wait \\
                    "GPU memory $used% full" "Ollama has $models loaded. A full GPU can crash the desktop.") || exit 0
                [ "$a" = free ] || exit 0
                curl -fsS --max-time 2 http://127.0.0.1:11434/api/ps | jq -r '.models[]?.name' | while read -r m; do
                    curl -fsS --max-time 5 http://127.0.0.1:11434/api/generate -d "{\\"model\\":\\"$m\\",\\"keep_alive\\":0}" >/dev/null
                done
            else
                notify-send --app-name=Shell --urgency=critical --icon=dialog-warning \\
                    "GPU memory $used% full" "Close something heavy: a full GPU can crash the desktop."
            fi`, "sh", String(root.vramPercent)]
    }

    property var lowWarned: ({})
    Connections {
        target: Battery
        function onGadgetsChanged() {
            const w = Object.assign({}, root.lowWarned)
            for (const g of Battery.gadgets) {
                if (g.charge <= 15 && !g.charging && !w[g.id]) {
                    w[g.id] = true
                    Quickshell.execDetached(["notify-send", "--app-name=Shell", "--icon=battery-caution",
                        g.name + " at " + g.charge + "%", "Time to charge it"])
                } else if (g.charge > 20 || g.charging) {
                    delete w[g.id]
                }
            }
            root.lowWarned = w
        }
    }

    property bool rainWarned: false
    readonly property int rainIn: Weather.rainIn
    onRainInChanged: {
        if (rainIn > 0 && !rainWarned) {
            rainWarned = true
            Quickshell.execDetached(["notify-send", "--app-name=Weather", "--icon=weather-showers",
                "Rain in about " + (Math.round(rainIn / 5) * 5 || 5) + " minutes", Weather.describe(Weather.now?.code ?? 0) + " now"])
        } else if (rainIn < 0) {
            rainWarned = false
        }
    }

    // minutes since the last break (five minutes without input, even with idle inhibited);
    // game mode doesn't count
    property int worked: 0
    IdleMonitor {
        id: away
        timeout: 300
        respectInhibitors: false
        onIsIdleChanged: if (isIdle) root.worked = 0
    }
    Timer {
        interval: 60000
        running: true
        repeat: true
        onTriggered: {
            if (away.isIdle || GameMode.active) return
            root.worked++
            if (root.worked === 50 || (root.worked > 50 && (root.worked - 50) % 30 === 0))
                Quickshell.execDetached(["notify-send", "--app-name=Shell", "--icon=preferences-desktop-screensaver",
                    "Time for a break", root.worked + " minutes at the screen. Stand up and look at something far away for a few minutes."])
        }
    }
}
