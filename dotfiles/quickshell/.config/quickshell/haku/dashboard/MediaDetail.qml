pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Mpris
import Quickshell.Widgets
import qs.services
import qs.widgets

// What's playing, in full: a page inside the dashboard (from the media card). The
// art large, the controls under it, and the synced lyrics scrolling beside it with
// the line being sung lit; a big spectrum under all of it.
Item {
    id: root

    readonly property var player: Media.player
    readonly property bool playing: Media.playing

    // lyrics follow to the quarter second, so the position is asked for often
    Timer {
        running: root.visible && root.playing
        interval: 250
        repeat: true
        onTriggered: root.player?.positionChanged()
    }

    // --- spectrum, faint, along the bottom ------------------------------------
    Row {
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        height: parent.height * 0.4
        opacity: 0.16
        spacing: 3
        Repeater {
            model: Media.spectrum.length
            Rectangle {
                required property int index
                anchors.bottom: parent.bottom
                width: (root.width - (Media.spectrum.length - 1) * 3) / Math.max(1, Media.spectrum.length)
                height: parent.height * (Media.spectrum[index] ?? 0) / 7
                radius: 3
                color: Theme.accent
                Behavior on height {
                    NumberAnimation { duration: Theme.quick }
                }
            }
        }
    }

    Text {
        anchors.centerIn: parent
        visible: root.player === null
        text: Icons.music + "  Nothing playing"
        color: Theme.muted
        font.family: Theme.font
        font.pointSize: Theme.popupFontSize + 2
    }

    RowLayout {
        anchors.fill: parent
        visible: root.player !== null
        spacing: Theme.gapXl

        // --- art, track, controls ------------------------------------------------
        ColumnLayout {
            Layout.preferredWidth: 380
            Layout.maximumWidth: 380
            Layout.fillHeight: true
            spacing: Theme.gapMd

            ClippingRectangle {
                Layout.preferredWidth: 380
                Layout.preferredHeight: 380
                radius: Theme.radius
                color: Theme.track
                Text {
                    anchors.centerIn: parent
                    text: Icons.music
                    color: Theme.muted
                    font.family: Theme.font
                    font.pointSize: 64
                }
                Image {
                    anchors.fill: parent
                    source: root.player?.trackArtUrl ?? ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize.width: 760
                }
            }

            Text {
                Layout.fillWidth: true
                text: root.player?.trackTitle || "Unknown track"
                elide: Text.ElideRight
                color: Theme.foreground
                font.family: Theme.font
                font.pointSize: Theme.popupFontSize + 5
                font.bold: true
            }
            Text {
                Layout.fillWidth: true
                text: [root.player?.trackArtist, root.player?.trackAlbum].filter(s => s).join(" · ") || (root.player?.identity ?? "")
                elide: Text.ElideRight
                color: Theme.subtext
                font.family: Theme.font
                font.pointSize: Theme.popupFontSize + 1
            }

            // progress; click to seek
            Item {
                Layout.fillWidth: true
                implicitHeight: 14
                visible: root.player?.lengthSupported ?? false
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: 6
                    radius: 3
                    color: Theme.track
                    Rectangle {
                        width: parent.width * Math.min(1, (root.player?.position ?? 0) / Math.max(1, root.player?.length ?? 1))
                        height: parent.height
                        radius: 3
                        color: Theme.accent
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    enabled: root.player?.canSeek ?? false
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    // where it's clicked is the point: no hint for it
                    property bool hint: false
                    onClicked: m => root.player.position = m.x / width * root.player.length
                }
            }
            RowLayout {
                Layout.fillWidth: true
                visible: root.player?.lengthSupported ?? false
                Text {
                    text: Media.time(root.player?.position ?? 0)
                    color: Theme.subtext
                    font.family: Theme.font
                    font.features: Theme.numeric
                    font.pointSize: Theme.popupFontSize - 1
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: Media.time(root.player?.length ?? 0)
                    color: Theme.subtext
                    font.family: Theme.font
                    font.features: Theme.numeric
                    font.pointSize: Theme.popupFontSize - 1
                }
            }

            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: Theme.gapMd
                IconButton {
                    size: 38
                    visible: root.player?.shuffleSupported ?? false
                    icon: Icons.shuffle
                    filled: root.player?.shuffle ?? false
                    onClicked: root.player.shuffle = !root.player.shuffle
                }
                IconButton {
                    size: 44
                    icon: Icons.previous
                    onClicked: root.player?.previous()
                }
                IconButton {
                    size: 56
                    icon: root.playing ? Icons.pause : Icons.play
                    filled: true
                    onClicked: root.player?.togglePlaying()
                }
                IconButton {
                    size: 44
                    icon: Icons.next
                    onClicked: root.player?.next()
                }
                IconButton {
                    size: 38
                    visible: root.player?.loopSupported ?? false
                    icon: root.player?.loopState === MprisLoopState.Track ? Icons.repeatOne : Icons.repeat
                    filled: (root.player?.loopState ?? MprisLoopState.None) !== MprisLoopState.None
                    onClicked: root.player.loopState = root.player.loopState === MprisLoopState.None ? MprisLoopState.Playlist
                        : root.player.loopState === MprisLoopState.Playlist ? MprisLoopState.Track : MprisLoopState.None
                }
            }
            Item { Layout.fillHeight: true }
        }

        // --- lyrics -------------------------------------------------------------
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            Text {
                anchors.centerIn: parent
                visible: !Lyrics.has
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: "No synced lyrics for this track"
                color: Theme.muted
                font.family: Theme.font
                font.pointSize: Theme.popupFontSize + 1
            }

            ListView {
                id: lyrics
                anchors.fill: parent
                visible: Lyrics.has
                clip: true
                model: Lyrics.lines
                spacing: Theme.gapSm
                interactive: false
                // the sung line stays a third of the way down
                preferredHighlightBegin: height * 0.33
                preferredHighlightEnd: height * 0.33 + 40
                highlightRangeMode: ListView.StrictlyEnforceRange
                highlightMoveDuration: 400
                currentIndex: Math.max(0, Lyrics.index)

                delegate: Text {
                    id: line
                    required property var modelData
                    required property int index
                    readonly property int away: Math.abs(index - Lyrics.index)
                    width: ListView.view.width
                    wrapMode: Text.WordWrap
                    text: modelData.text
                    color: away === 0 ? Theme.foreground : Theme.subtext
                    opacity: away === 0 ? 1 : Math.max(0.25, 0.75 - away * 0.12)
                    font.family: Theme.font
                    font.pointSize: away === 0 ? Theme.popupFontSize + 9 : Theme.popupFontSize + 4
                    font.bold: away === 0
                    Behavior on opacity {
                        NumberAnimation { duration: Theme.fast }
                    }
                    // a click on a line seeks to it
                    MouseArea {
                        anchors.fill: parent
                        enabled: root.player?.canSeek ?? false
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: root.player.position = line.modelData.time
                    }
                }
            }
        }
    }
}
