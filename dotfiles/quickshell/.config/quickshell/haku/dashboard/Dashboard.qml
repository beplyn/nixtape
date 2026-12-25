pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.services
import qs.widgets

// The dashboard: a header (you, the tabs, lock and power) over one of four tabs.
//   Home      clock and weather · media, up next, captures · quick settings
//   Calendar  the month beside the picked day's agenda
//   Focus     timers, todos and notes · streaks and screen time
//   System    the machine, network and disks, failed units · every process
// Opens from the island (click or pull), Super+d, Super+Shift+d on Focus.
Panel {
    id: root

    name: "dashboard"
    align: Qt.AlignHCenter
    exclusiveKeys: true
    cardWidth: 1120
    // one size for all tabs, so switching doesn't resize
    fixedHeight: 740
    spacing: Theme.gapMd

    // 0 home, 1 calendar, 2 focus, 3 system; kept until restart.
    // Others ask through Panels.dashboardMode.
    property int mode: 0
    readonly property var modes: [
        { name: "Home", icon: Icons.dashboard },
        { name: "Calendar", icon: Icons.today },
        { name: "Focus", icon: Icons.timer },
        { name: "System", icon: Icons.performance }
    ]
    // inner page (weather or a stat); "" for none
    property string detail: ""
    readonly property var stats: [
        { kind: "cpu", name: "CPU", icon: Icons.cpu },
        { kind: "memory", name: "Memory", icon: Icons.memory },
        { kind: "gpu", name: "GPU", icon: Icons.gpu },
        { kind: "temperature", name: "Temperature", icon: Icons.temperature }
    ]
    onModeChanged: detail = ""
    Binding {
        target: Panels
        property: "shownDetail"
        value: root.open ? root.detail : ""
    }

    Connections {
        target: Panels
        function onDashboardModeChanged() {
            if (Panels.dashboardMode < 0) return
            root.mode = Panels.dashboardMode
            root.detail = ""
            Panels.dashboardMode = -1
        }
        function onDashboardDetailChanged() {
            if (Panels.dashboardDetail === "") return
            root.detail = Panels.dashboardDetail
            Panels.dashboardDetail = ""
        }
    }
    onOpenChanged: if (!open) {
        sessionOpen = false
        detail = ""
    }

    // h / l (or Tab) switch tabs while nothing has the keys
    onKeyPressed: event => {
        // inner page: Esc, Backspace or h goes back
        if (root.detail !== "" && (event.key === Qt.Key_Escape || event.key === Qt.Key_Backspace || event.key === Qt.Key_H)) {
            root.detail = ""
            event.accepted = true
            return
        }
        if (event.key === Qt.Key_Tab || event.key === Qt.Key_L) root.mode = (root.mode + 1) % root.modes.length
        else if (event.key === Qt.Key_Backtab || event.key === Qt.Key_H) root.mode = (root.mode + root.modes.length - 1) % root.modes.length
        else if (event.key >= Qt.Key_1 && event.key <= Qt.Key_4) root.mode = event.key - Qt.Key_1
        else if (event.key === Qt.Key_Escape || event.key === Qt.Key_Q) Panels.close()
        else return
        event.accepted = true
    }

    // processes sampled only while System shows
    Binding {
        target: Procs
        property: "active"
        value: root.open && root.mode === 3
    }

    property bool sessionOpen: false

    // tabs under the header, or an inner page over the card
    Item {
        Layout.fillWidth: true
        Layout.fillHeight: true

        ColumnLayout {
            id: main
            anchors.fill: parent
            spacing: root.spacing
            opacity: root.detail !== "" ? 0 : 1
            visible: opacity > 0
            Behavior on opacity {
                NumberAnimation { duration: Theme.fast }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.gapMd

                RowLayout {
                    Layout.preferredWidth: 300
                    spacing: Theme.gapSm

                    ClippingRectangle {
                        implicitWidth: 40
                        implicitHeight: 40
                        radius: height / 2
                        color: Theme.mantle
                        Text {
                            anchors.centerIn: parent
                            visible: pfp.status !== Image.Ready
                            text: Icons.logo
                            color: Theme.foreground
                            font.family: Theme.font
                            font.pointSize: Theme.iconMd
                        }
                        Image {
                            id: pfp
                            anchors.fill: parent
                            source: "file://" + (Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache") + "/pfp.png"
                            sourceSize: Qt.size(80, 80)
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: false
                        }
                    }
                    ColumnLayout {
                        spacing: 0
                        Text {
                            text: (Quickshell.env("USER") ?? "") + "@" + Stats.hostname
                            color: Theme.foreground
                            font.family: Theme.font
                            font.pointSize: Theme.popupFontSize + 1
                            font.bold: true
                        }
                        Text {
                            text: Icons.uptime + "  up " + Stats.uptime
                            color: Theme.subtext
                            font.family: Theme.font
                            font.pointSize: Theme.popupFontSize - 1
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                // a pill per tab, sliding highlight
                Rectangle {
                    id: tabs
                    readonly property real slot: 124
                    implicitWidth: slot * root.modes.length + 8
                    implicitHeight: 40
                    radius: height / 2
                    color: Theme.alpha(Theme.surface, 0.5)

                    Rectangle {
                        x: 4 + root.mode * tabs.slot
                        y: 4
                        width: tabs.slot
                        height: tabs.height - 8
                        radius: height / 2
                        color: Theme.alpha(Theme.accent, 0.22)
                        border.width: Theme.borderWidth
                        border.color: Theme.accent
                        Behavior on x {
                            NumberAnimation { duration: Theme.slow; easing.type: Easing.OutBack; easing.overshoot: 0.8 }
                        }
                    }
                    Row {
                        x: 4
                        y: 4
                        Repeater {
                            model: root.modes
                            Item {
                                id: tab
                                required property var modelData
                                required property int index
                                width: tabs.slot
                                height: tabs.height - 8
                                Text {
                                    anchors.centerIn: parent
                                    text: tab.modelData.icon + "  " + tab.modelData.name
                                    color: root.mode === tab.index ? Theme.foreground : Theme.subtext
                                    font.family: Theme.font
                                    font.pointSize: Theme.popupFontSize
                                    font.bold: root.mode === tab.index
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.mode = tab.index
                                }
                            }
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                // power slides out the choices first, so a stray click can't shut down
                RowLayout {
                    Layout.preferredWidth: 300
                    spacing: Theme.gapXs

                    Item { Layout.fillWidth: true }

                    Row {
                        spacing: Theme.gapXs
                        clip: true
                        Layout.preferredWidth: root.sessionOpen ? implicitWidth : 0
                        opacity: root.sessionOpen ? 1 : 0
                        Behavior on Layout.preferredWidth {
                            NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic }
                        }
                        Behavior on opacity {
                            NumberAnimation { duration: Theme.fast }
                        }
                        Repeater {
                            model: [
                                { icon: Icons.exit, act: () => Session.logout() },
                                { icon: Icons.sleep, act: () => Session.suspend() },
                                { icon: Icons.reboot, act: () => Session.reboot() },
                                { icon: Icons.power, act: () => Session.poweroff() }
                            ]
                            IconButton {
                                required property var modelData
                                icon: modelData.icon
                                tint: Theme.red
                                onClicked: {
                                    Panels.close()
                                    modelData.act()
                                }
                            }
                        }
                    }
                    IconButton {
                        icon: Icons.lock
                        onClicked: {
                            Panels.close()
                            Session.lock()
                        }
                    }
                    IconButton {
                        icon: root.sessionOpen ? Icons.close : Icons.power
                        tint: Theme.red
                        filled: root.sessionOpen
                        onClicked: root.sessionOpen = !root.sessionOpen
                    }
                }
            }

            // --- tabs: side by side, sliding; fixed height, a page scrolls past it ---
            Item {
                id: pages
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true

                // --- Home ---------------------------------------------------------------
                TabPage {
                    current: root.mode
                    index: 0

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: Theme.gapMd

                        ColumnLayout {
                            Layout.preferredWidth: 300
                            Layout.maximumWidth: 300
                            Layout.fillHeight: true
                            spacing: Theme.gapMd
                            ClockCard {
                                Layout.fillWidth: true
                            }
                            WeatherCard {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: Theme.gapMd
                            MediaPlayer {
                                Layout.fillWidth: true
                                implicitHeight: 150
                                active: root.open && root.mode === 0
                            }
                            UpNext {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                            }
                            CapturesCard {
                                Layout.fillWidth: true
                            }
                        }

                        Pane {
                            Layout.preferredWidth: 360
                            Layout.maximumWidth: 360
                            Layout.fillHeight: true
                            ControlContent {
                                Layout.fillWidth: true
                                open: root.open
                            }
                            Item { Layout.fillHeight: true }
                        }
                    }
                }

                // --- Calendar -------------------------------------------------------------
                TabPage {
                    current: root.mode
                    index: 1

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: Theme.gapMd

                        Pane {
                            Layout.preferredWidth: 640
                            Layout.maximumWidth: 640
                            Layout.fillHeight: true
                            Calendar {
                                id: calendar
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                cellSize: 64
                                today: clock.date
                                // back to the current month on open
                                resetOn: root.open
                            }
                        }
                        Pane {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Agenda {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                day: calendar.selected
                                active: root.open && root.mode === 1
                                onJumpTo: d => {
                                    calendar.month = new Date(d.getFullYear(), d.getMonth(), 1)
                                    calendar.selected = Events.midnight(d)
                                }
                            }
                        }
                    }
                }

                // --- Focus ----------------------------------------------------------------
                TabPage {
                    current: root.mode
                    index: 2

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: Theme.gapMd

                        Pane {
                            Layout.preferredWidth: 420
                            Layout.maximumWidth: 420
                            Layout.fillHeight: true
                            title: "Timers"
                            titleIcon: Icons.timer
                            TimerCard {
                                Layout.fillWidth: true
                            }
                            FocusLog {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                Layout.topMargin: Theme.gapSm
                            }
                        }
                        Pane {
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            Layout.fillHeight: true
                            TodoCard {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                            }
                        }
                        Pane {
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            Layout.fillHeight: true
                            NotesCard {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                            }
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        // streak grid whole: the row above gives way
                        Layout.minimumHeight: implicitHeight
                        spacing: Theme.gapMd

                        Pane {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            title: "Streaks"
                            titleIcon: Icons.repeat
                            StreakTabs {
                                Layout.fillWidth: true
                                weeks: 34
                                open: root.open && root.mode === 2
                            }
                        }
                        ScreenTimeCard {
                            Layout.preferredWidth: 380
                            Layout.maximumWidth: 380
                            Layout.fillHeight: true
                        }
                    }
                }

                // --- System ---------------------------------------------------------------
                TabPage {
                    current: root.mode
                    index: 3

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: Theme.gapMd

                        ColumnLayout {
                            Layout.preferredWidth: 360
                            Layout.maximumWidth: 360
                            Layout.fillHeight: true
                            spacing: Theme.gapMd
                            StatsCard {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                            }
                            NetDiskCard {
                                Layout.fillWidth: true
                            }
                            Pane {
                                Layout.fillWidth: true
                                title: "Health"
                                titleIcon: Icons.check
                                SystemHealth {
                                    Layout.fillWidth: true
                                }
                            }
                        }
                        Pane {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            ProcessMonitor {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                            }
                        }
                    }
                }

            }
        }

        // --- an inner page: the weather or a stat in full, over the tab ----------
        Item {
            id: detailPage
            anchors.fill: parent
            readonly property bool shown: root.detail !== ""
            // last one, kept while fading
            property string kind: ""
            Connections {
                target: root
                function onDetailChanged() { if (root.detail !== "") detailPage.kind = root.detail }
            }
            opacity: shown ? 1 : 0
            visible: opacity > 0
            transform: Translate { y: detailPage.shown ? 0 : 24 }
            Behavior on opacity {
                NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic }
            }

            ColumnLayout {
                anchors.fill: parent
                spacing: Theme.gapMd

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Theme.gapSm

                    Rectangle {
                        implicitWidth: backRow.implicitWidth + Theme.padMd * 2
                        implicitHeight: 34
                        radius: height / 2
                        color: backArea.containsMouse ? Theme.hover : Theme.track
                        Row {
                            id: backRow
                            anchors.centerIn: parent
                            spacing: Theme.gapXs
                            Text {
                                text: Icons.chevronLeft
                                color: Theme.foreground
                                font.family: Theme.font
                                font.pointSize: Theme.popupFontSize
                            }
                            Text {
                                text: root.modes[root.mode].name
                                color: Theme.foreground
                                font.family: Theme.font
                                font.pointSize: Theme.popupFontSize
                            }
                        }
                        MouseArea {
                            id: backArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.detail = ""
                        }
                    }

                    Item { Layout.fillWidth: true }

                    // between stats while one is open
                    Rectangle {
                        visible: root.stats.some(t => t.kind === detailPage.kind)
                        implicitWidth: statRow.implicitWidth + 8
                        implicitHeight: 38
                        radius: height / 2
                        color: Theme.track
                        Row {
                            id: statRow
                            anchors.centerIn: parent
                            spacing: 2
                            Repeater {
                                model: root.stats
                                Rectangle {
                                    id: chip
                                    required property var modelData
                                    readonly property bool on: detailPage.kind === modelData.kind
                                    width: chipText.implicitWidth + Theme.padMd * 2
                                    height: 30
                                    radius: height / 2
                                    color: on ? Theme.alpha(Theme.accent, 0.22) : chipArea.containsMouse ? Theme.hover : "transparent"
                                    border.width: on ? Theme.borderWidth : 0
                                    border.color: Theme.accent
                                    Text {
                                        id: chipText
                                        anchors.centerIn: parent
                                        text: chip.modelData.icon + "  " + chip.modelData.name
                                        color: chip.on ? Theme.foreground : Theme.subtext
                                        font.family: Theme.font
                                        font.pointSize: Theme.popupFontSize - 1
                                    }
                                    MouseArea {
                                        id: chipArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.detail = chip.modelData.kind
                                    }
                                }
                            }
                        }
                    }
                }

                Pane {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    Loader {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        sourceComponent: detailPage.kind === "weather" ? weatherDetail
                            : detailPage.kind === "media" ? mediaDetail
                            : detailPage.kind === "network" ? networkDetail
                            : detailPage.kind === "battery" ? batteryDetail
                            : detailPage.kind !== "" ? statDetail : null
                    }
                }
            }

            Component {
                id: weatherDetail
                WeatherDetail {}
            }
            Component {
                id: networkDetail
                NetworkDetail {}
            }
            Component {
                id: mediaDetail
                MediaDetail {}
            }
            Component {
                id: batteryDetail
                BatteryDetail {}
            }
            Component {
                id: statDetail
                StatDetail {
                    kind: detailPage.kind
                }
            }
        }
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }
}
