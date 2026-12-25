pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The open panel (or ""); driven by `qs -c haku ipc call panels toggle <name>` and
// the bar's modules.
Singleton {
    id: root

    property string current: ""

    // focused output, for surfaces that follow focus (OSD)
    readonly property ShellScreen focusedScreen: Quickshell.screens.find(s => s.name === Wm.focusedOutput) ?? Quickshell.screens[0] ?? null

    // pinned on open, so it doesn't jump outputs
    property ShellScreen screen: focusedScreen

    // opening module's centre in screen x, for its drawer; -1 from a bind
    property real anchorX: -1

    // a dashboard tab requested elsewhere (launcher); the dashboard resets it to -1
    property int dashboardMode: -1
    // a dashboard page requested elsewhere: "weather", "battery", "cpu", "memory", "gpu"
    // or "temperature"; the dashboard empties it
    property string dashboardDetail: ""

    // dashboard on an inner page
    function openDetail(name) {
        dashboardDetail = name
        open("dashboard")
    }
    // same, or close if already showing (a pill's click)
    property string shownDetail: ""
    function toggleDetail(name) {
        if (current === "dashboard" && shownDetail === name) close()
        else openDetail(name)
    }

    // the bar with hints up (Super + Alt + F); it has the keys until a hint or Esc
    property ShellScreen hintScreen: null
    onFocusedScreenChanged: hintScreen = null
    function hintBar() {
        if (peeking) close()
        hintScreen = hintScreen ? null : focusedScreen
    }

    // Peek: a drawer opened on hover. No keys or outside clicks; goes when the pointer
    // leaves module and drawer; clicking the module pins it.
    property bool peeking: false
    property bool peekOnModule: false
    property bool peekOnDrawer: false

    function open(name) {
        screen = focusedScreen
        anchorX = -1
        peeking = false
        current = name
    }

    // from a module: its screen, under it
    function openAt(name, shellScreen, x) {
        screen = shellScreen
        anchorX = x
        peeking = false
        current = name
    }

    function close() {
        peeking = false
        current = ""
    }

    function toggle(name) {
        if (current === name) close()
        else open(name)
    }

    function toggleAt(name, shellScreen, x) {
        if (current === name && screen === shellScreen && peeking) peeking = false
        else if (current === name && screen === shellScreen) close()
        else openAt(name, shellScreen, x)
    }

    // never over a deliberately opened drawer
    function peek(name, shellScreen, x) {
        if (current !== "" && !peeking) return
        screen = shellScreen
        anchorX = x
        peeking = true
        current = name
    }

    function setPeekOnModule(on) {
        peekOnModule = on
        if (!on) peekEnd.restart()
    }

    function setPeekOnDrawer(on) {
        peekOnDrawer = on
        if (!on) peekEnd.restart()
    }

    // grace to cross from module to drawer
    Timer {
        id: peekEnd
        interval: 220
        onTriggered: if (root.peeking && !root.peekOnModule && !root.peekOnDrawer) root.close()
    }

    IpcHandler {
        target: "panels"
        function toggle(name: string): void { root.toggle(name) }
        function open(name: string): void { root.open(name) }
        function close(): void { root.close() }
        // dashboard tab: 0 home, 1 calendar, 2 focus, 3 system
        function dashboard(tab: int): void {
            root.dashboardMode = tab
            root.open("dashboard")
        }
        // dashboard page: weather, battery, cpu, memory, gpu, temperature
        function detail(name: string): void { root.openDetail(name) }
    }

    IpcHandler {
        target: "hints"
        // Vimium-style labels on the focused bar, island and popups
        function bar(): void { root.hintBar() }
    }
}
