pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Services.Polkit
import Quickshell.Wayland
import qs.services

// Polkit agent: admin requests (pkexec, system settings) get a dimmed screen and a
// password card. Registers only while hyprpolkitagent isn't running; to switch:
// systemctl --user disable --now hyprpolkitagent.
Scope {
    id: root

    property bool otherAgent: true

    Process {
        id: check
        command: ["pgrep", "-x", "hyprpolkitagent"]
        onExited: code => root.otherAgent = code === 0
    }
    Timer {
        interval: 20000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: if (!check.running) check.running = true
    }

    Loader {
        active: !root.otherAgent
        sourceComponent: Scope {
            PolkitAgent {
                id: agent
            }

            Loader {
                active: agent.isActive && agent.flow !== null
                sourceComponent: AuthWindow {
                    readonly property var flow: agent.flow
                    detail: flow?.actionId ?? ""
                    message: flow?.message ?? ""
                    prompt: flow?.inputPrompt ?? "Password"
                    note: flow?.supplementaryMessage ?? ""
                    noteIsError: flow?.supplementaryIsError ?? false
                    showInput: flow?.responseVisible ?? false
                    onSubmitted: text => { if (flow && flow.isResponseRequired) flow.submit(text) }
                    onCancelled: flow?.cancelAuthenticationRequest()
                    Connections {
                        target: flow
                        function onSupplementaryIsErrorChanged() { if (flow.supplementaryIsError) shake() }
                        function onFailedChanged() { if (flow.failed) shake() }
                    }
                }
            }
        }
    }
}
