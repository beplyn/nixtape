pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.services

// Screensaver before the lock: theme wallpapers drifting and crossfading, dimmed, under
// a clock and the playing track. hypridle shows it at 180 s idle, any input hides it, and
// the waking key is swallowed. Not over games.
Scope {
    id: root

    property bool shown: false
    // stays up while fading
    property bool mapped: false
    property var pictures: []
    // slideshow position, shared so each screen shows a different picture
    property int step: 0

    function show() {
        if (shown || Games.running) return
        list.running = true
        shown = true
        mapped = true
    }
    function hide() {
        shown = false
    }

    Process {
        id: list
        command: ["sh", "-c", `find -L "$1" -maxdepth 1 -type f \\( -name '*.jpg' -o -name '*.png' \\) ! -name 'current.*' | shuf`, "sh", Theme.wallpapers]
        stdout: StdioCollector {
            onStreamFinished: root.pictures = text.split("\n").filter(p => p !== "")
        }
    }
    Timer {
        running: root.shown
        interval: 14000
        repeat: true
        onTriggered: root.step++
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win

            required property ShellScreen modelData
            readonly property int index: Quickshell.screens.indexOf(modelData)
            screen: modelData

            visible: root.mapped
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.namespace: "haku-screensaver"
            WlrLayershell.layer: WlrLayer.Overlay
            // one screen takes the keys, so the waking key goes nowhere
            WlrLayershell.keyboardFocus: win.index === 0 && root.shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            Rectangle {
                id: stage
                anchors.fill: parent
                color: "black"
                opacity: root.shown ? 1 : 0
                focus: true
                Keys.onPressed: e => { root.hide(); e.accepted = true }

                Behavior on opacity {
                    NumberAnimation { duration: root.shown ? 2400 : 350; easing.type: Easing.InOutQuad }
                }
                onOpacityChanged: if (opacity === 0 && !root.shown) root.mapped = false

                // two layers: the new picture fades over the old, each drifting
                Repeater {
                    model: 2
                    Image {
                        id: pic
                        required property int index
                        // layer 0 even steps, layer 1 odd
                        readonly property bool front: (root.step % 2) === index
                        readonly property int nth: front ? root.step : root.step - 1
                        anchors.centerIn: parent
                        width: parent.width
                        height: parent.height
                        source: root.pictures.length > 0
                            ? "file://" + root.pictures[(Math.max(0, nth) + win.index * 3) % root.pictures.length] : ""
                        fillMode: Image.PreserveAspectCrop
                        sourceSize.width: win.width
                        asynchronous: true
                        cache: false
                        opacity: front ? 1 : 0
                        z: front ? 1 : 0
                        Behavior on opacity {
                            NumberAnimation { duration: 3000; easing.type: Easing.InOutQuad }
                        }
                        // slow push-in from a changing side
                        scale: 1
                        transform: Translate {
                            id: drift
                        }
                        onFrontChanged: if (front) zoom.restart()
                        ParallelAnimation {
                            id: zoom
                            NumberAnimation { target: pic; property: "scale"; from: 1.04; to: 1.16; duration: 17000; easing.type: Easing.Linear }
                            NumberAnimation {
                                target: drift; property: "x"
                                from: (pic.nth % 2 ? -1 : 1) * 30; to: (pic.nth % 2 ? 1 : -1) * 30
                                duration: 17000
                            }
                        }
                        Component.onCompleted: if (front) zoom.restart()
                    }
                }

                // dimmed, darker toward the clock
                Rectangle {
                    anchors.fill: parent
                    z: 2
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.72) }
                        GradientStop { position: 0.6; color: Qt.rgba(0, 0, 0, 0.35) }
                        GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.25) }
                    }
                }

                SystemClock {
                    id: clock
                    precision: SystemClock.Minutes
                }

                Column {
                    z: 3
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    anchors.leftMargin: parent.width * 0.06
                    anchors.bottomMargin: parent.height * 0.1
                    spacing: 6

                    Text {
                        text: Qt.formatDateTime(clock.date, "HH:mm")
                        color: "white"
                        font.family: Theme.font
                        font.pixelSize: win.height * 0.14
                        font.weight: Font.Light
                    }
                    Text {
                        text: Qt.formatDateTime(clock.date, "dddd, d MMMM")
                        color: Qt.rgba(1, 1, 1, 0.75)
                        font.family: Theme.font
                        font.pixelSize: win.height * 0.028
                    }
                    Row {
                        visible: Media.playing && (Media.player?.trackTitle ?? "") !== ""
                        topPadding: win.height * 0.02
                        spacing: 10
                        Text {
                            text: Icons.music
                            color: Theme.accent
                            font.family: Theme.font
                            font.pixelSize: win.height * 0.02
                        }
                        Text {
                            text: (Media.player?.trackTitle ?? "") + ((Media.player?.trackArtist ?? "") ? "  ·  " + Media.player.trackArtist : "")
                            color: Qt.rgba(1, 1, 1, 0.7)
                            font.family: Theme.font
                            font.pixelSize: win.height * 0.02
                        }
                    }
                }
            }
        }
    }

    IpcHandler {
        target: "screensaver"
        function start(): void { root.show() }
        function stop(): void { root.hide() }
    }
}
