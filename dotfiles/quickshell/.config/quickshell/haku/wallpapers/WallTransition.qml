pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.services

// The wallpaper change itself (WallSwitch): on each monitor the new picture comes
// in over the old one as a slanted wipe, left to right, the lean of the picker's
// strips, with an accent line on its leading edge and the picture settling from a
// slight zoom. It sits under the windows and takes no input.
Variants {
    model: Quickshell.screens

    PanelWindow {
        id: win

        required property ShellScreen modelData
        screen: modelData

        visible: WallSwitch.active
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.namespace: "haku-wallswitch"
        WlrLayershell.layer: WlrLayer.Bottom
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        mask: Region {}

        // where the picture ends up: as WallParallax draws it (larger, slid to this
        // monitor's workspace), or as hyprpaper does (the screen) in game mode
        readonly property var monitor: Hyprland.monitorFor(modelData)
        readonly property real zoom: WallSwitch.parallax ? WallSwitch.zoom : 0
        readonly property real shift: WallSwitch.parallax ? WallSwitch.shift(monitor) : 0.5
        readonly property rect place: Qt.rect(-zoom * width / 2, -zoom * height * shift,
                                              width * (1 + zoom), height * (1 + zoom))

        readonly property real lean: 0.2
        readonly property real slant: lean * height
        property real progress: 0
        property bool started: false

        onVisibleChanged: {
            if (visible) return
            progress = 0
            started = false
        }

        function start() {
            if (started || !WallSwitch.active) return
            started = true
            wipeAnim.restart()
        }

        // after the picker has faded, so the wipe is seen
        Timer {
            id: delay
            interval: 220
            onTriggered: if (pic.status === Image.Ready) win.start()
        }
        Connections {
            target: WallSwitch
            function onActiveChanged() { if (WallSwitch.active) delay.restart() }
        }

        NumberAnimation {
            id: wipeAnim
            target: win
            property: "progress"
            from: 0
            to: 1
            duration: 1100
            easing.type: Easing.InOutCubic
            onFinished: WallSwitch.screenDone()
        }

        // the other way in: the picture burns through noise, the edge glowing
        ShaderEffect {
            x: win.place.x
            y: win.place.y
            width: win.place.width
            height: win.place.height
            visible: WallSwitch.style === "dissolve"
            property real progress: win.progress
            property color edge: Theme.accent
            property size size: Qt.size(width, height)
            property var source: pic
            scale: 1.04 - 0.04 * win.progress
            fragmentShader: WallSwitch.shadersReady ? "file://" + WallSwitch.shaderDir + "/dissolve.frag.qsb" : ""
        }

        // the new picture's share of the screen: a parallelogram running across
        Item {
            id: wipe
            visible: WallSwitch.style === "wipe"
            width: win.width + win.slant
            height: win.height
            // from just off the left to just covering: the top corner leads, the bottom one trails
            x: -width - win.slant / 2 + win.progress * width
            clip: true
            transform: Matrix4x4 {
                matrix: Qt.matrix4x4(1, -win.lean, 0, win.lean * wipe.height / 2,
                                     0, 1, 0, 0,
                                     0, 0, 1, 0,
                                     0, 0, 0, 1)
            }

            // upright again, and held still on the screen while the window moves over it
            Item {
                x: -wipe.x
                width: win.width
                height: win.height
                transform: Matrix4x4 {
                    matrix: Qt.matrix4x4(1, win.lean, 0, -win.lean * wipe.height / 2,
                                         0, 1, 0, 0,
                                         0, 0, 1, 0,
                                         0, 0, 0, 1)
                }

                Image {
                    id: pic
                    x: win.place.x
                    y: win.place.y
                    width: win.place.width
                    height: win.place.height
                    source: WallSwitch.source === "" ? "" : "file://" + WallSwitch.source
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: false
                    sourceSize: Qt.size(width, height)
                    scale: 1.06 - 0.06 * win.progress
                    onStatusChanged: {
                        if (status === Image.Ready && !delay.running) win.start()
                        else if (status === Image.Error) WallSwitch.screenDone()
                    }
                }
            }

            // the leading edge: a soft shade, then the accent line
            Rectangle {
                anchors.right: parent.right
                anchors.rightMargin: 3
                width: 90
                height: parent.height
                opacity: 1 - win.progress * win.progress
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: "transparent" }
                    GradientStop { position: 1; color: Theme.alpha(Theme.background, 0.45) }
                }
            }
            Rectangle {
                anchors.right: parent.right
                width: 3
                height: parent.height
                color: Theme.accent
                opacity: 1 - win.progress * win.progress
            }
        }
    }
}
