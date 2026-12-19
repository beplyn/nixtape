pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The one open panel (or ""); driven by `qs -c haku ipc call panels toggle <name>`
// and by the bar's modules.
Singleton {
    id: root

    property string current: ""

    // The output the compositor has focused, for surfaces that follow focus (OSD).
    readonly property ShellScreen focusedScreen: Quickshell.screens.find(s => s.name === Wm.focusedOutput) ?? Quickshell.screens[0] ?? null

    // Pinned when a panel opens, so it doesn't jump outputs while open.
    property ShellScreen screen: focusedScreen

    // Where on the bar the panel was opened from (the module's centre, in screen x),
    // so its drawer drops out right under it; -1 when a bind opened it.
    property real anchorX: -1

    // a dashboard tab asked for from elsewhere (the launcher); the dashboard takes it
    // and puts this back to -1
    property int dashboardMode: -1
    // a page inside the dashboard asked for from elsewhere: "weather", "battery",
    // "cpu", "memory", "gpu" or "temperature"; the dashboard takes it and empties this
    property string dashboardDetail: ""

    // the dashboard, open on one of its inner pages
    function openDetail(name) {
        dashboardDetail = name
        open("dashboard")
    }
    // the same, or closed when it's already showing (a bar pill's click)
    property string shownDetail: ""
    function toggleDetail(name) {
        if (current === "dashboard" && shownDetail === name) close()
        else openDetail(name)
    }

    // the bar whose hints are up (Super + Alt + F): it takes the keys till one is
    // typed or Esc; null when none
    property ShellScreen hintScreen: null
    onFocusedScreenChanged: hintScreen = null
    function hintBar() {
        if (peeking) close()
        hintScreen = hintScreen ? null : focusedScreen
    }

    // A peek: a drawer a bar module opened on hover. It takes no keys and no outside
    // clicks, and goes once the pointer has left both the module and the drawer; a
    // click on the module pins it, as if it had been clicked open.
    property bool peeking: false
    property bool peekOnModule: false
    property bool peekOnDrawer: false

    function open(name) {
        screen = focusedScreen
        anchorX = -1
        peeking = false
        current = name
    }

    // from a bar module: on that module's screen, under it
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

    // never over a drawer opened on purpose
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

    // a moment's grace to cross the gap between module and drawer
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
        // the dashboard on a tab: 0 home, 1 calendar, 2 focus, 3 system
        function dashboard(tab: int): void {
            root.dashboardMode = tab
            root.open("dashboard")
        }
        // the dashboard on an inner page: weather, battery, cpu, memory, gpu, temperature
        function detail(name: string): void { root.openDetail(name) }
    }

    IpcHandler {
        target: "hints"
        // Vimium-style labels on the focused screen's bar, island and its popups
        function bar(): void { root.hintBar() }
    }
}
