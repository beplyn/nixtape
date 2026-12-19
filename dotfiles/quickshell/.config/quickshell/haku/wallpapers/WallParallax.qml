pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.services

// The wallpaper, drawn by the shell so it can move: a little larger than the
// screen, it slides as this monitor's workspaces go up and down (WallSwitch.shift),
// the way a far background drifts behind near things. A new picture fades in over
// the old. hyprpaper stays underneath for game mode and for when the shell is down.
Variants {
    model: Quickshell.screens

    PanelWindow {
        id: win

        required property ShellScreen modelData
        screen: modelData
        readonly property var monitor: Hyprland.monitorFor(modelData)

        visible: WallSwitch.parallax && WallSwitch.current !== ""
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        // not haku-*: nothing to blur behind a wallpaper
        WlrLayershell.namespace: "hakuwall"
        WlrLayershell.layer: WlrLayer.Background
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        mask: Region {}

        readonly property real shift: WallSwitch.shift(monitor)

        component Picture: Image {
            width: win.width * (1 + WallSwitch.zoom)
            height: win.height * (1 + WallSwitch.zoom)
            x: -WallSwitch.zoom * win.width / 2
            y: -WallSwitch.zoom * win.height * win.shift
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: false
            sourceSize: Qt.size(width, height)
            Behavior on y {
                NumberAnimation { duration: 700; easing.type: Easing.OutCubic }
            }
        }

        // the picture before, under the new one while it fades in
        Picture {
            id: under
        }
        Picture {
            id: top
            source: WallSwitch.current === "" ? "" : "file://" + WallSwitch.current
            opacity: 0
            onStatusChanged: if (status === Image.Ready) fadeIn.restart()
            NumberAnimation {
                id: fadeIn
                target: top
                property: "opacity"
                from: under.source == "" ? 1 : 0
                to: 1
                duration: Theme.slow
                onFinished: under.source = top.source
            }
        }
    }
}
