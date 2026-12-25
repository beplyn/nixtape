pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pam
import Quickshell.Wayland
import qs.services

// Lock screen: ext-session-lock with a surface per screen, checked against PAM's
// "hyprlock" service. `preview` shows it as an Esc-closable overlay, never a lock.
// hypridle's lock_cmd calls `lock`; hyprlock stays as fallback.
Scope {
    id: root

    property bool locked: false
    property bool preview: false
    readonly property bool shown: locked || preview

    // typed text, shared by every screen
    property string buffer: ""
    // "" | "checking" | "wrong" | "error"
    property string status: ""
    property string statusText: ""
    property int fails: 0

    function lock() {
        if (locked) return
        reset()
        Quickshell.execDetached(["pfp"])
        locked = true
    }

    function reset() {
        buffer = ""
        status = ""
        statusText = ""
    }

    function unlock() {
        locked = false
        preview = false
        reset()
        fails = 0
    }

    function submit() {
        if (buffer === "" || status === "checking") return
        status = "checking"
        statusText = ""
        pam.active = true
    }

    function type(text) {
        if (status === "checking") return
        if (status === "wrong" || status === "error") { status = ""; statusText = "" }
        buffer += text
    }

    function erase(all) {
        if (status === "checking") return
        buffer = all ? "" : buffer.slice(0, -1)
    }

    PamContext {
        id: pam
        config: "hyprlock"

        onResponseRequiredChanged: {
            if (responseRequired && active) respond(root.buffer)
        }
        onCompleted: result => {
            if (result === PamResult.Success) {
                root.unlock()
                return
            }
            root.fails += 1
            root.buffer = ""
            root.status = "wrong"
            root.statusText = root.fails > 1 ? "Wrong password · " + root.fails + " tries" : "Wrong password"
        }
        onError: err => {
            root.buffer = ""
            root.status = "error"
            root.statusText = "PAM: " + PamError.toString(err)
        }
    }

    WlSessionLock {
        locked: root.locked

        WlSessionLockSurface {
            id: surface
            color: "black"
            LockContent {
                anchors.fill: parent
                lock: root
                screen: surface.screen
            }
        }
    }

    Loader {
        active: root.preview && !root.locked
        sourceComponent: PanelWindow {
            id: previewWindow
            screen: Panels.focusedScreen
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            exclusionMode: ExclusionMode.Ignore
            color: "black"
            WlrLayershell.namespace: "haku-lock-preview"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            LockContent {
                anchors.fill: parent
                lock: root
                screen: previewWindow.screen
                preview: true
            }
        }
    }

    IpcHandler {
        target: "lock"
        function lock(): void { root.lock() }
        // overlay, Esc leaves; a correct password closes it too
        function preview(): void { root.reset(); root.preview = true }
        function isLocked(): bool { return root.locked }
        // closes only the preview; IPC never unlocks a real lock
        function endPreview(): void { root.preview = false }
    }
}
