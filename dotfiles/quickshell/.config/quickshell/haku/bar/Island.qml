pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.services
import qs.widgets

// The centre island. Its pill sits in the bar: the clock, and beside it what's going
// on (a recording, the playing track with a small spectrum). Below it a tongue drops
// out of the bar for what needs more room, most urgent first:
//   osd    volume / brightness / mic muted or on, for a moment after a change
//   notif  the newest notification, until its timeout (paused while hovered)
//   media  the player's controls, while the pointer rests on the island
//   shelf  files dropped on the island, to drag out again (Shelf): while a drag is
//          over it, from the pill's file count, or on hover when nothing plays
// Only the focused screen's island speaks; none while a drawer is open on its screen.
// Click the pill for the dashboard, or pull it down.
Item {
    id: root

    required property var bar
    // the strip's y, so the tongue follows the bar when it slides away
    property real stripY: 0
    readonly property alias pill: pill
    readonly property alias tongue: tongue

    anchors.fill: parent

    // the bar takes the keys on a click while a popup can be answered inline
    readonly property bool wantsKeys: mode === "notif" && (notif?.hasInlineReply ?? false)
    readonly property bool here: Panels.focusedScreen === bar.screen
    readonly property bool drawerHere: Panels.current !== "" && Panels.screen === bar.screen

    // --- what the tongue shows --------------------------------------------
    property string osdKind: "volume"
    property bool osdShown: false
    property bool osdArmed: false
    readonly property var notif: Notifs.popups[0] ?? null
    property bool mediaHover: false
    // the shelf: a drag of files over the island, or opened from the pill's count
    property bool dragOver: false
    property bool shelfOpen: false
    property bool draggingOut: false
    readonly property bool hasShelf: Shelf.items.length > 0
    onHasShelfChanged: if (!hasShelf) shelfOpen = false

    readonly property string mode: dragOver ? "shelf"
        : drawerHere ? ""
        : osdShown && here ? "osd"
        : notif && here ? "notif"
        : (shelfOpen || draggingOut) && hasShelf ? "shelf"
        : mediaHover && Media.player ? "media"
        : mediaHover && hasShelf ? "shelf"
        : ""
    // keeps the last content while the tongue shrinks away
    property string shownMode: ""
    onModeChanged: if (mode !== "") shownMode = mode

    signal osdPinged()
    function showOsd(kind) {
        if (!osdArmed) return
        osdPinged()
        osdKind = kind
        osdShown = true
        osdHide.restart()
    }
    Timer {
        id: osdHide
        interval: 1500
        onTriggered: root.osdShown = false
    }
    // startup and sink switches report changes too; wait for things to settle
    Timer {
        running: true
        interval: 2000
        onTriggered: root.osdArmed = true
    }
    Connections {
        target: Audio
        function onVolumeChanged() { root.showOsd("volume") }
        function onMutedChanged() { root.showOsd("volume") }
        // the default mic: mic-mute (Super + M) sets every mic the same way
        function onMicMutedChanged() { root.showOsd("mic") }
    }
    Connections {
        target: Brightness
        function onPercentChanged() { if (Brightness.ready) root.showOsd("brightness") }
    }

    // the shown notification's time; restarts for each new one, paused on hover
    Timer {
        id: notifTimer
        interval: root.notif ? Notifs.timeoutFor(root.notif) : 0
        running: root.mode === "notif" && interval > 0 && !tongueHover.hovered && !notifReply.typing && !notifReply.hasText
        onTriggered: if (root.notif) Notifs.hidePopup(root.notif.id)
    }
    onNotifChanged: notifTimer.restart()

    // media: rest on the pill to open it, and it stays while the pointer is on it
    readonly property bool overIsland: pillHover.hovered || tongueHover.hovered
    onOverIslandChanged: {
        if (overIsland) mediaOn.restart()
        else mediaOn.stop()
        if (!overIsland) mediaOff.restart()
    }
    Timer {
        id: mediaOn
        interval: 350
        onTriggered: root.mediaHover = true
    }
    Timer {
        id: mediaOff
        interval: 260
        onTriggered: if (!root.overIsland && !root.draggingOut) {
            root.mediaHover = false
            root.shelfOpen = false
        }
    }
    // MPRIS doesn't push its position; ask while the controls show
    Timer {
        running: root.mode === "media" && Media.playing
        interval: 1000
        repeat: true
        onTriggered: Media.player?.positionChanged()
    }

    // --- the pill -----------------------------------------------------------
    component Seg: Text {
        color: Theme.foreground
        font.family: Theme.font
        font.pointSize: Theme.popupFontSize
        font.features: Theme.numeric
        anchors.verticalCenter: parent.verticalCenter
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    Rectangle {
        id: pill
        x: (root.width - width) / 2
        y: root.stripY + 4
        width: pillRow.implicitWidth + Theme.padMd * 2
        height: Theme.barHeight - 8
        radius: height / 2
        color: pillHover.hovered ? Theme.alpha(Theme.surface, 0.9) : Theme.alpha(Theme.surface, 0.6)
        Behavior on color {
            ColorAnimation { duration: Theme.quick }
        }
        Behavior on width {
            NumberAnimation { duration: Theme.slow; easing.type: Easing.OutBack; easing.overshoot: 1.2 }
        }

        HoverHandler {
            id: pillHover
        }

        // click: dashboard; pull down: dashboard too, like a shade
        MouseArea {
            id: pillArea
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            property real pressY: 0
            property bool pulled: false
            onPressed: m => { pressY = m.y; pulled = false }
            onPositionChanged: m => {
                if (pressed && !pulled && m.y - pressY > 24) {
                    pulled = true
                    Panels.openAt("dashboard", root.bar.screen, root.bar.centreOf(pill))
                }
            }
            onClicked: if (!pulled) root.bar.toggle("dashboard", pill)
        }

        Row {
            id: pillRow
            anchors.centerIn: parent
            spacing: Theme.gapSm
            clip: true

            // the shelf's files: click to show them
            Item {
                visible: root.hasShelf
                anchors.verticalCenter: parent.verticalCenter
                implicitWidth: shelfBadge.implicitWidth
                implicitHeight: shelfBadge.implicitHeight
                Row {
                    id: shelfBadge
                    spacing: 3
                    Seg {
                        text: Icons.file
                        color: root.shownMode === "shelf" && root.open ? Theme.accent : Theme.subtext
                    }
                    Seg {
                        text: Shelf.items.length
                        color: Theme.subtext
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -6
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.shelfOpen = !root.shelfOpen
                }
            }

            // a recording: click it to stop
            Row {
                visible: Recorder.recording
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.gapXs
                Rectangle {
                    width: 8
                    height: 8
                    radius: 4
                    color: Theme.red
                    anchors.verticalCenter: parent.verticalCenter
                    SequentialAnimation on opacity {
                        running: Recorder.recording
                        loops: Animation.Infinite
                        NumberAnimation { to: 0.3; duration: 700 }
                        NumberAnimation { to: 1; duration: 700 }
                    }
                }
                Seg {
                    text: Recorder.elapsed
                    color: Theme.red
                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -4
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Recorder.stop()
                    }
                }
            }

            // GPU memory nearly full: click for the GPU page
            Seg {
                visible: Warnings.gpuHigh
                anchors.verticalCenter: parent.verticalCenter
                text: Icons.gpu + " " + Warnings.vramPercent + "%"
                color: Theme.red
                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -4
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Panels.openDetail("gpu")
                }
            }

            // a countdown or the stopwatch: click opens the dashboard's Focus tab
            Row {
                visible: Timers.active || Timers.swActive
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.gapXs
                Seg {
                    readonly property color tint: Timers.phase === "focus" ? Theme.red
                        : Timers.phase === "break" || Timers.phase === "long" ? Theme.green : Theme.accent
                    text: Timers.active
                        ? (Timers.pomodoro ? Icons.pomodoro : Icons.timer) + " " + Timers.clock(Timers.remaining)
                        : Icons.stopwatch + " " + Timers.clock(Timers.swElapsed)
                    color: (Timers.active ? Timers.paused : !Timers.swRunning) ? Theme.subtext : tint
                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -4
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            Panels.dashboardMode = 2
                            Panels.openAt("dashboard", root.bar.screen, root.bar.centreOf(pill))
                        }
                    }
                }
            }

            Seg {
                text: Qt.formatDateTime(clock.date, "ddd dd")
                color: Theme.subtext
            }
            Seg {
                text: Qt.formatDateTime(clock.date, "HH:mm")
                font.pointSize: Theme.popupFontSize + 1
                font.bold: true
            }

            // the track: a small spectrum while it plays, a pause mark while it
            // waits, and its title
            Row {
                visible: (Media.player?.trackTitle ?? "") !== ""
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.gapXs + 2

                Seg {
                    visible: !Media.playing
                    text: Icons.pause
                    color: Theme.muted
                }
                Row {
                    visible: Media.playing
                    anchors.verticalCenter: parent.verticalCenter
                    height: 14
                    spacing: 1
                    Repeater {
                        model: 14
                        Rectangle {
                            required property int index
                            anchors.bottom: parent.bottom
                            width: 2
                            radius: 1
                            height: 2 + 12 * (Media.spectrum[index * 2] ?? 0) / 7
                            color: Media.tint
                            Behavior on height {
                                NumberAnimation { duration: 60 }
                            }
                        }
                    }
                }
                Seg {
                    width: Math.min(implicitWidth, 180)
                    text: Media.player?.trackTitle ?? ""
                    color: Theme.subtext
                    elide: Text.ElideRight
                }
            }
        }
    }

    // --- the tongue ---------------------------------------------------------
    readonly property var contentFor: ({ osd: osdView, notif: notifView, media: mediaView, shelf: shelfView })
    readonly property Item content: contentFor[shownMode] ?? null
    readonly property bool open: mode !== ""

    // files dragged from anywhere land on the shelf; the tongue opens to take them
    DropArea {
        x: Math.min(pill.x, tongue.x) - 24
        y: 0
        width: Math.max(pill.width, tongue.width) + 48
        height: tongue.y + Math.max(tongue.height, 60)
        keys: ["text/uri-list"]
        onEntered: drag => {
            if (root.draggingOut) return
            root.dragOver = true
            drag.accept(Qt.CopyAction)
        }
        onExited: root.dragOver = false
        onDropped: drop => {
            root.dragOver = false
            if (root.draggingOut || !drop.hasUrls) return
            Shelf.add(drop.urls)
            drop.accept(Qt.CopyAction)
            root.shelfOpen = true
            shelfLinger.restart()
        }
    }
    // after a drop the shelf shows what it took, then folds unless hovered
    Timer {
        id: shelfLinger
        interval: 2500
        onTriggered: if (!root.overIsland) root.shelfOpen = false
    }

    Item {
        id: tongue
        readonly property real fullWidth: (root.content?.wantWidth ?? 300) + Theme.padMd * 2
        readonly property real fullHeight: (root.content?.implicitHeight ?? 0) + Theme.padMd * 2

        // flush with the bar's bottom, or the screen's top when the bar is away
        y: Math.max(0, root.stripY + Theme.barHeight)
        width: root.open ? fullWidth : pill.width
        height: root.open ? fullHeight : 0
        x: (root.width - width) / 2
        clip: false
        Behavior on width {
            NumberAnimation { duration: Theme.slow; easing.type: Easing.OutBack; easing.overshoot: 0.9 }
        }
        Behavior on height {
            NumberAnimation {
                duration: root.open ? Theme.slow : Theme.fast
                easing.type: root.open ? Easing.OutBack : Easing.InCubic
                easing.overshoot: 0.6
            }
        }

        HoverHandler {
            id: tongueHover
        }

        Flare {
            anchors.right: parent.left
            size: Math.min(Theme.radius, tongue.height)
            color: Theme.barColor
            mirror: true
        }
        Flare {
            anchors.left: parent.right
            size: Math.min(Theme.radius, tongue.height)
            color: Theme.barColor
        }

        Rectangle {
            anchors.fill: parent
            color: Theme.barColor
            topLeftRadius: 0
            topRightRadius: 0
            bottomLeftRadius: Math.min(Theme.radius, height / 2)
            bottomRightRadius: Math.min(Theme.radius, height / 2)
            clip: true

            Item {
                anchors.fill: parent
                anchors.margins: Theme.padMd
                opacity: root.open ? 1 : 0
                Behavior on opacity {
                    NumberAnimation { duration: Theme.fast }
                }
                // out of the notch: it slides down as the tongue opens, and drops in
                // again each time it changes to another kind (a popup over the controls)
                transform: Translate {
                    id: drop
                    y: root.open ? 0 : -14
                    Behavior on y {
                        NumberAnimation { duration: Theme.slow; easing.type: Easing.OutBack; easing.overshoot: 1.4 }
                    }
                }
                Connections {
                    target: root
                    function onShownModeChanged() { if (root.open) settle.restart() }
                }
                SequentialAnimation {
                    id: settle
                    PropertyAction { target: drop; property: "y"; value: -10 }
                    NumberAnimation { target: drop; property: "y"; to: 0; duration: Theme.slow; easing.type: Easing.OutBack; easing.overshoot: 1.4 }
                }

                // --- osd --------------------------------------------------
                RowLayout {
                    id: osdView
                    visible: root.shownMode === "osd"
                    anchors.left: parent.left
                    anchors.right: parent.right
                    property real wantWidth: 300
                    spacing: Theme.padMd

                    readonly property bool mic: root.osdKind === "mic"
                    readonly property real value: root.osdKind === "volume"
                        ? (Audio.muted ? 0 : Audio.volume) : Brightness.percent / 100

                    Text {
                        Layout.preferredWidth: 22
                        horizontalAlignment: Text.AlignHCenter
                        text: osdView.mic ? (Audio.micMuted ? Icons.micOff : Icons.mic)
                            : root.osdKind === "volume"
                            ? (Audio.muted ? Icons.muted : Icons.level(Icons.volume, Audio.percent))
                            : Icons.level(Icons.backlight, Brightness.percent)
                        color: osdView.mic && Audio.micMuted ? Theme.red : Theme.accent
                        font.family: Theme.font
                        font.pointSize: Theme.iconMd
                        // a bump on each change
                        Connections {
                            target: root
                            function onOsdPinged() { bump.restart() }
                        }
                        SequentialAnimation on scale {
                            id: bump
                            running: false
                            NumberAnimation { to: 1.25; duration: 70; easing.type: Easing.OutQuad }
                            NumberAnimation { to: 1; duration: Theme.slow; easing.type: Easing.OutBack; easing.overshoot: 3 }
                        }
                    }
                    // the mic: what it is now, in words, in place of the level
                    Text {
                        visible: osdView.mic
                        Layout.fillWidth: true
                        text: Audio.micMuted ? "Microphone muted" : "Microphone on"
                        color: Audio.micMuted ? Theme.red : Theme.foreground
                        font.family: Theme.font
                        font.pointSize: Theme.popupFontSize
                    }
                    Rectangle {
                        visible: !osdView.mic
                        Layout.fillWidth: true
                        implicitHeight: 6
                        radius: 3
                        color: Theme.track
                        Rectangle {
                            width: parent.width * Math.min(1, osdView.value)
                            height: parent.height
                            radius: 3
                            color: Theme.accent
                            Behavior on width {
                                NumberAnimation { duration: Theme.quick }
                            }
                        }
                    }
                    Text {
                        visible: !osdView.mic
                        Layout.preferredWidth: 34
                        horizontalAlignment: Text.AlignRight
                        text: Math.round(osdView.value * 100)
                        color: Theme.foreground
                        font.family: Theme.font
                        font.pointSize: Theme.popupFontSize
                        font.features: Theme.numeric
                    }
                }

                // a click on the notification runs its default action (and hides it);
                // under it, so its close button still gets its own clicks
                MouseArea {
                    anchors.fill: parent
                    visible: root.shownMode === "notif"
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        const n = notifView.n
                        if (!n) return
                        Notifs.hidePopup(n.id)
                        Notifs.activate(n)
                    }
                }

                // --- notification -----------------------------------------
                RowLayout {
                    id: notifView
                    visible: root.shownMode === "notif"
                    anchors.left: parent.left
                    anchors.right: parent.right
                    property real wantWidth: 380
                    spacing: Theme.padSm

                    // the last one stays readable while the tongue closes
                    property var n: null
                    Connections {
                        target: root
                        function onNotifChanged() { if (root.notif) notifView.n = root.notif }
                    }
                    Component.onCompleted: n = root.notif

                    readonly property string picture: {
                        const img = n?.image ?? ""
                        if (img !== "") return img
                        const icon = n?.appIcon ?? ""
                        if (icon.startsWith("/") || icon.startsWith("file://")) return icon
                        return icon !== "" ? Quickshell.iconPath(icon, true) : ""
                    }

                    ClippingRectangle {
                        Layout.preferredWidth: 40
                        Layout.preferredHeight: 40
                        Layout.alignment: Qt.AlignTop
                        visible: notifView.picture !== ""
                        radius: Theme.innerRadius
                        color: "transparent"
                        Image {
                            anchors.fill: parent
                            source: notifView.picture
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            sourceSize: Qt.size(80, 80)
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                Layout.fillWidth: true
                                text: notifView.n?.appName ?? ""
                                color: Theme.subtext
                                font.family: Theme.font
                                font.pointSize: Theme.popupFontSize - 1
                                elide: Text.ElideRight
                            }
                            Text {
                                visible: Notifs.popups.length > 1
                                text: "+" + (Notifs.popups.length - 1)
                                color: Theme.subtext
                                font.family: Theme.font
                                font.pointSize: Theme.popupFontSize - 1
                            }
                            Text {
                                text: Icons.close
                                color: closeArea.containsMouse ? Theme.red : Theme.subtext
                                font.family: Theme.font
                                font.pointSize: Theme.popupFontSize
                                MouseArea {
                                    id: closeArea
                                    anchors.fill: parent
                                    anchors.margins: -4
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: notifView.n?.dismiss()
                                }
                            }
                        }
                        Text {
                            Layout.fillWidth: true
                            text: notifView.n?.summary ?? ""
                            color: Theme.foreground
                            font.family: Theme.font
                            font.pointSize: Theme.popupFontSize
                            font.bold: true
                            elide: Text.ElideRight
                        }
                        Text {
                            Layout.fillWidth: true
                            visible: text !== ""
                            text: notifView.n?.body ?? ""
                            textFormat: Text.StyledText
                            color: Theme.subtext
                            font.family: Theme.font
                            font.pointSize: Theme.popupFontSize - 1
                            wrapMode: Text.Wrap
                            maximumLineCount: 3
                            elide: Text.ElideRight
                        }
                        // its buttons (Open, Free the GPU…): one click runs it and hides the card
                        Flow {
                            Layout.fillWidth: true
                            Layout.topMargin: Theme.gapXs
                            visible: actionRepeater.count > 0
                            spacing: Theme.gapXs
                            Repeater {
                                id: actionRepeater
                                model: (notifView.n?.actions ?? []).filter(a => a.identifier !== "default")
                                Rectangle {
                                    id: actionButton
                                    required property var modelData
                                    width: actionText.implicitWidth + Theme.padMd * 2
                                    height: 26
                                    radius: height / 2
                                    color: actionArea.containsMouse ? Theme.alpha(Theme.accent, 0.3) : Theme.track
                                    Text {
                                        id: actionText
                                        anchors.centerIn: parent
                                        text: actionButton.modelData.text
                                        color: Theme.foreground
                                        font.family: Theme.font
                                        font.pointSize: Theme.popupFontSize - 2
                                    }
                                    MouseArea {
                                        id: actionArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            const n = notifView.n
                                            actionButton.modelData.invoke()
                                            if (n) Notifs.hidePopup(n.id)
                                        }
                                    }
                                }
                            }
                        }
                        // a chat app's inline reply: click, type, Enter
                        ReplyField {
                            id: notifReply
                            Layout.fillWidth: true
                            Layout.topMargin: Theme.gapXs
                            notif: notifView.n
                            onSent: Notifs.hidePopup(notifView.n?.id)
                        }
                    }
                }

                // --- shelf ------------------------------------------------
                ColumnLayout {
                    id: shelfView
                    visible: root.shownMode === "shelf"
                    anchors.left: parent.left
                    anchors.right: parent.right
                    property real wantWidth: 440
                    spacing: Theme.gapSm

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            Layout.fillWidth: true
                            text: root.dragOver ? "Drop to keep it on the shelf"
                                : "SHELF · drag out, click opens, right-click removes"
                            color: root.dragOver ? Theme.accent : Theme.muted
                            font.family: Theme.font
                            font.pointSize: root.dragOver ? Theme.popupFontSize : Theme.micro
                            font.letterSpacing: root.dragOver ? 0 : 1
                        }
                        Text {
                            visible: root.hasShelf && !root.dragOver
                            text: "Clear"
                            color: clearArea.containsMouse ? Theme.red : Theme.subtext
                            font.family: Theme.font
                            font.pointSize: Theme.micro
                            MouseArea {
                                id: clearArea
                                anchors.fill: parent
                                anchors.margins: -4
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Shelf.clear()
                            }
                        }
                    }

                    // the drop target while dragging in, dashed in the accent
                    Rectangle {
                        Layout.fillWidth: true
                        visible: root.dragOver && !root.hasShelf
                        implicitHeight: 56
                        radius: Theme.innerRadius
                        color: Theme.alpha(Theme.accent, 0.08)
                        border.width: Theme.borderWidth
                        border.color: Theme.alpha(Theme.accent, 0.6)
                        Text {
                            anchors.centerIn: parent
                            text: Icons.file
                            color: Theme.accent
                            font.family: Theme.font
                            font.pointSize: Theme.iconLg
                        }
                    }

                    Flow {
                        Layout.fillWidth: true
                        visible: root.hasShelf
                        spacing: Theme.gapSm

                        Repeater {
                            model: Shelf.items

                            Rectangle {
                                id: chip
                                required property var modelData
                                width: Math.min(chipRow.implicitWidth + Theme.padSm * 2, 200)
                                height: 34
                                radius: Theme.innerRadius
                                color: chipArea.containsMouse ? Theme.hover : Theme.track
                                border.width: root.dragOver ? Theme.borderWidth : 0
                                border.color: Theme.alpha(Theme.accent, 0.4)

                                Drag.active: chipArea.drag.active
                                Drag.dragType: Drag.Automatic
                                Drag.supportedActions: Qt.CopyAction
                                Drag.mimeData: ({ "text/uri-list": Shelf.uri(chip.modelData.path) + "\r\n" })
                                Drag.onDragStarted: root.draggingOut = true
                                Drag.onDragFinished: root.draggingOut = false

                                Row {
                                    id: chipRow
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: Theme.padSm
                                    spacing: Theme.gapXs
                                    Item {
                                        width: 24
                                        height: 24
                                        anchors.verticalCenter: parent.verticalCenter
                                        ClippingRectangle {
                                            anchors.fill: parent
                                            visible: chip.modelData.image
                                            radius: 4
                                            color: "transparent"
                                            Image {
                                                anchors.fill: parent
                                                source: chip.modelData.image ? "file://" + chip.modelData.path : ""
                                                fillMode: Image.PreserveAspectCrop
                                                sourceSize: Qt.size(48, 48)
                                                asynchronous: true
                                            }
                                        }
                                        Text {
                                            anchors.centerIn: parent
                                            visible: !chip.modelData.image
                                            text: Icons.file
                                            color: Theme.subtext
                                            font.family: Theme.font
                                            font.pointSize: Theme.popupFontSize + 2
                                        }
                                    }
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: Math.min(implicitWidth, 200 - 24 - Theme.gapXs - Theme.padSm * 2)
                                        text: chip.modelData.name
                                        elide: Text.ElideMiddle
                                        color: Theme.foreground
                                        font.family: Theme.font
                                        font.pointSize: Theme.popupFontSize - 1
                                    }
                                }

                                // what the pointer drags: nothing moves on the island itself
                                Item {
                                    id: ghost
                                }
                                MouseArea {
                                    id: chipArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                                    cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                                    drag.target: ghost
                                    onPressed: chip.grabToImage(r => chip.Drag.imageSource = r.url)
                                    onClicked: m => {
                                        if (m.button === Qt.RightButton) Shelf.remove(chip.modelData.path)
                                        else Quickshell.execDetached(["xdg-open", chip.modelData.path])
                                    }
                                }
                            }
                        }
                    }
                }

                // --- media ------------------------------------------------
                RowLayout {
                    id: mediaView
                    visible: root.shownMode === "media"
                    anchors.left: parent.left
                    anchors.right: parent.right
                    property real wantWidth: 380
                    spacing: Theme.padMd

                    readonly property var p: Media.player

                    ClippingRectangle {
                        Layout.preferredWidth: 64
                        Layout.preferredHeight: 64
                        radius: Theme.innerRadius
                        color: Theme.surface
                        Text {
                            anchors.centerIn: parent
                            text: Icons.music
                            color: Theme.muted
                            font.family: Theme.font
                            font.pointSize: Theme.iconLg
                        }
                        Image {
                            anchors.fill: parent
                            source: mediaView.p?.trackArtUrl ?? ""
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 3
                        Text {
                            Layout.fillWidth: true
                            text: mediaView.p?.trackTitle || "Unknown track"
                            color: Theme.foreground
                            font.family: Theme.font
                            font.pointSize: Theme.popupFontSize
                            font.bold: true
                            elide: Text.ElideRight
                        }
                        Text {
                            Layout.fillWidth: true
                            text: mediaView.p?.trackArtist ?? ""
                            color: Theme.subtext
                            font.family: Theme.font
                            font.pointSize: Theme.popupFontSize - 1
                            elide: Text.ElideRight
                        }
                        Text {
                            Layout.fillWidth: true
                            visible: Lyrics.has
                            text: Lyrics.current || "…"
                            color: Media.tint
                            font.family: Theme.font
                            font.pointSize: Theme.popupFontSize - 1
                            font.italic: true
                            elide: Text.ElideRight
                        }
                        // progress; click to seek
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.topMargin: 2
                            visible: mediaView.p?.lengthSupported ?? false
                            implicitHeight: 4
                            radius: 2
                            color: Theme.track
                            Rectangle {
                                height: parent.height
                                radius: 2
                                color: Media.tint
                                width: parent.width * Math.min(1, (mediaView.p?.position ?? 0) / Math.max(1, mediaView.p?.length ?? 1))
                            }
                            MouseArea {
                                anchors.fill: parent
                                anchors.margins: -4
                                cursorShape: Qt.PointingHandCursor
                                onClicked: m => mediaView.p.position = m.x / width * mediaView.p.length
                            }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Theme.gapSm
                            Text {
                                Layout.fillWidth: true
                                visible: mediaView.p?.lengthSupported ?? false
                                text: Media.time(mediaView.p?.position ?? 0) + " / " + Media.time(mediaView.p?.length ?? 0)
                                color: Theme.subtext
                                font.family: Theme.font
                                font.pointSize: Theme.popupFontSize - 2
                                font.features: Theme.numeric
                            }
                            Repeater {
                                model: [
                                    { glyph: Icons.previous, act: () => mediaView.p?.previous() },
                                    { glyph: Media.playing ? Icons.pause : Icons.play, act: () => mediaView.p?.togglePlaying() },
                                    { glyph: Icons.next, act: () => mediaView.p?.next() }
                                ]
                                Rectangle {
                                    id: ctl
                                    required property var modelData
                                    implicitWidth: 28
                                    implicitHeight: 24
                                    radius: Theme.innerRadius
                                    color: ctlArea.containsMouse ? Theme.hover : "transparent"
                                    Text {
                                        anchors.centerIn: parent
                                        text: ctl.modelData.glyph
                                        color: Theme.foreground
                                        font.family: Theme.font
                                        font.pointSize: Theme.iconSm
                                    }
                                    MouseArea {
                                        id: ctlArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: ctl.modelData.act()
                                    }
                                }
                            }
                        }
                        // the spectrum, mirrored around its middle; it settles flat
                        // when paused
                        Item {
                            id: wave
                            Layout.fillWidth: true
                            Layout.topMargin: 2
                            implicitHeight: 26
                            readonly property int bars: 28
                            Row {
                                anchors.fill: parent
                                spacing: 2
                                Repeater {
                                    model: wave.bars
                                    Item {
                                        required property int index
                                        width: (wave.width - (wave.bars - 1) * 2) / wave.bars
                                        height: wave.height
                                        Rectangle {
                                            readonly property real level: Media.playing ? (Media.spectrum[parent.index] ?? 0) / 7 : 0
                                            anchors.centerIn: parent
                                            width: parent.width
                                            height: Math.max(2, parent.height * level)
                                            radius: width / 2
                                            color: Qt.tint(Media.tint, Qt.rgba(1, 1, 1, 0.35 * (1 - level)))
                                            opacity: 0.45 + 0.55 * level
                                            Behavior on height {
                                                NumberAnimation { duration: 70 }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
