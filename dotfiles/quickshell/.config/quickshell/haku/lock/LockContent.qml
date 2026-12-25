pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.services

// A lock surface: blurred wallpaper, time, you, password pill, status line. Keys go to
// the given Lock.
Item {
    id: root

    required property var lock
    property var screen: null
    property bool preview: false

    readonly property string home: Quickshell.env("HOME")
    readonly property string cache: Quickshell.env("XDG_CACHE_HOME") || home + "/.cache"

    // wallpaper settles from a slight zoom, the rest fades up
    property real shown: 0
    Component.onCompleted: shown = 1
    Behavior on shown {
        NumberAnimation { duration: Theme.slow * 1.5; easing.type: Easing.OutCubic }
    }

    focus: true
    Keys.onPressed: event => {
        const k = event.key
        if (k === Qt.Key_Return || k === Qt.Key_Enter) root.lock.submit()
        else if (k === Qt.Key_Backspace) root.lock.erase(event.modifiers & Qt.ControlModifier)
        else if (k === Qt.Key_U && event.modifiers & Qt.ControlModifier) root.lock.erase(true)
        else if (k === Qt.Key_Escape) {
            if (root.preview) root.lock.preview = false
            else root.lock.erase(true)
        } else if (event.text !== "" && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))
                   && event.text.charCodeAt(0) >= 32) root.lock.type(event.text)
        event.accepted = true
    }

    SystemClock {
        id: clock
        precision: SystemClock.Seconds
    }

    Image {
        id: wall
        anchors.fill: parent
        source: "file://" + root.cache + "/wallpapers/current.jpg"
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
        visible: false
        sourceSize: Qt.size(root.width / 2, root.height / 2)
    }
    MultiEffect {
        anchors.fill: parent
        source: wall
        blurEnabled: true
        blur: 1
        blurMax: 48
        brightness: -0.12
        saturation: 0.1
        // stays zoomed: the blur darkens samples past the edges
        autoPaddingEnabled: false
        scale: 1.12 - 0.06 * root.shown
    }
    Rectangle {
        anchors.fill: parent
        color: Theme.alpha(Theme.background, 0.35)
    }

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.height * 0.16 + 20 * (1 - root.shown)
        opacity: root.shown
        spacing: 0

        Text {
            Layout.alignment: Qt.AlignHCenter
            text: Qt.formatDateTime(clock.date, "HH:mm")
            color: Theme.foreground
            font.family: Theme.font
            font.features: Theme.numeric
            font.pointSize: 96
            font.bold: true
        }
        Text {
            Layout.alignment: Qt.AlignHCenter
            text: Qt.formatDateTime(clock.date, "dddd, d MMMM")
            color: Theme.accent
            font.family: Theme.font
            font.pointSize: Theme.popupFontSize + 8
        }
    }

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.height * 0.52 + 20 * (1 - root.shown)
        opacity: root.shown
        spacing: Theme.gapMd

        ClippingRectangle {
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: 104
            implicitHeight: 104
            radius: height / 2
            color: Theme.surface
            border.width: 2
            border.color: Theme.accent
            Text {
                anchors.centerIn: parent
                visible: pfp.status !== Image.Ready
                text: Icons.logo
                color: Theme.foreground
                font.family: Theme.font
                font.pointSize: Theme.iconXl
            }
            Image {
                id: pfp
                anchors.fill: parent
                anchors.margins: 2
                source: "file://" + root.cache + "/pfp.png"
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: false
            }
        }

        Text {
            Layout.alignment: Qt.AlignHCenter
            text: Quickshell.env("USER")
            color: Theme.foreground
            font.family: Theme.font
            font.pointSize: Theme.popupFontSize + 4
            font.bold: true
        }

        // a dot per character; shakes on a wrong password
        Rectangle {
            id: field
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: 340
            implicitHeight: 50
            radius: height / 2
            color: Theme.barColor
            border.width: Theme.borderWidth
            border.color: root.lock.status === "wrong" || root.lock.status === "error" ? Theme.red
                : root.lock.status === "checking" ? Theme.yellow : Theme.alpha(Theme.accent, 0.6)
            Behavior on border.color {
                ColorAnimation { duration: Theme.fast }
            }

            property real shake: 0
            transform: Translate { x: field.shake }
            SequentialAnimation {
                id: shakeAnim
                loops: 1
                NumberAnimation { target: field; property: "shake"; to: -12; duration: 50 }
                NumberAnimation { target: field; property: "shake"; to: 10; duration: 70 }
                NumberAnimation { target: field; property: "shake"; to: -6; duration: 60 }
                NumberAnimation { target: field; property: "shake"; to: 3; duration: 50 }
                NumberAnimation { target: field; property: "shake"; to: 0; duration: 40 }
            }
            Connections {
                target: root.lock
                function onStatusChanged() { if (root.lock.status === "wrong") shakeAnim.restart() }
            }

            Text {
                anchors.centerIn: parent
                visible: root.lock.buffer === ""
                text: root.lock.status === "checking" ? "Checking…" : root.preview ? "Password · Esc leaves the preview" : "Password"
                color: Theme.muted
                font.family: Theme.font
                font.pointSize: Theme.popupFontSize
            }
            Row {
                anchors.centerIn: parent
                spacing: 8
                Repeater {
                    model: Math.min(root.lock.buffer.length, 22)
                    Rectangle {
                        required property int index
                        width: 10
                        height: 10
                        radius: 5
                        color: root.lock.status === "checking" ? Theme.yellow : Theme.foreground
                        scale: 0
                        Component.onCompleted: scale = 1
                        Behavior on scale {
                            NumberAnimation { duration: Theme.quick; easing.type: Easing.OutBack }
                        }
                    }
                }
            }
        }

        Text {
            Layout.alignment: Qt.AlignHCenter
            text: root.lock.statusText
            color: Theme.red
            font.family: Theme.font
            font.pointSize: Theme.popupFontSize
            opacity: text === "" ? 0 : 1
            Behavior on opacity {
                NumberAnimation { duration: Theme.fast }
            }
        }
    }

    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 48
        opacity: root.shown
        width: statusRow.implicitWidth + Theme.padLg * 2
        height: 40
        radius: height / 2
        color: Theme.barColor
        visible: statusRow.children.some(c => c.visible)

        RowLayout {
            id: statusRow
            anchors.centerIn: parent
            spacing: Theme.padLg

            Text {
                visible: Weather.ready
                text: Weather.icon + "  " + Weather.temp + "  " + (Weather.now ? Weather.describe(Weather.now.code) : "")
                color: Theme.foreground
                font.family: Theme.font
                font.pointSize: Theme.popupFontSize
            }
            Text {
                visible: Battery.present
                text: (Battery.charging ? Icons.batteryCharging : Icons.batteryHealth) + "  " + Math.round(Battery.percent) + "%"
                color: Battery.percent <= 15 && !Battery.charging ? Theme.red : Theme.foreground
                font.family: Theme.font
                font.pointSize: Theme.popupFontSize
            }
            Text {
                visible: Media.player !== null && (Media.player?.trackTitle ?? "") !== ""
                Layout.maximumWidth: 360
                text: (Media.playing ? Icons.music : Icons.pause) + "  " + (Media.player?.trackTitle ?? "")
                color: Theme.subtext
                elide: Text.ElideRight
                font.family: Theme.font
                font.pointSize: Theme.popupFontSize
            }
            Text {
                visible: Notifs.count > 0
                text: Icons.bell + "  " + Notifs.count
                color: Theme.subtext
                font.family: Theme.font
                font.pointSize: Theme.popupFontSize
            }
        }
    }
}
