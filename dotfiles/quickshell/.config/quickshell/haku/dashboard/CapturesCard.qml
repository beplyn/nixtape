pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Widgets
import qs.services

// Home, middle: the latest screenshots as thumbnails and the latest recordings.
// Click opens one; right click copies a screenshot back to the clipboard.
Pane {
    id: root

    title: "Captures"
    titleIcon: Icons.image

    readonly property string home: Quickshell.env("HOME")

    FolderListModel {
        id: shots
        folder: "file://" + root.home + "/Pictures/Screenshots"
        nameFilters: ["*.png", "*.jpg", "*.jpeg", "*.webp"]
        sortField: FolderListModel.Time
        showDirs: false
    }
    FolderListModel {
        id: clips
        folder: "file://" + root.home + "/Videos/Recordings"
        nameFilters: ["*.mp4", "*.mkv", "*.webm"]
        sortField: FolderListModel.Time
        showDirs: false
    }

    function open(path) {
        Panels.close()
        Launcher.spawn([Theme.bin.xdgOpen, path])
    }

    function ago(date) {
        const m = Math.floor((Date.now() - date) / 60000)
        if (m < 1) return "just now"
        if (m < 60) return m + "m ago"
        const h = Math.floor(m / 60)
        if (h < 24) return h + "h ago"
        return Math.floor(h / 24) + "d ago"
    }

    // the last four screenshots
    RowLayout {
        Layout.fillWidth: true
        spacing: Theme.gapSm
        visible: shots.count > 0

        Repeater {
            model: Math.min(4, shots.count)

            ClippingRectangle {
                id: shot
                required property int index
                readonly property string path: shots.get(index, "filePath") ?? ""
                Layout.fillWidth: true
                Layout.maximumWidth: 9999
                Layout.preferredHeight: 76
                radius: Theme.innerRadius
                color: Theme.track

                Image {
                    anchors.fill: parent
                    source: shot.path !== "" ? "file://" + shot.path : ""
                    sourceSize: Qt.size(320, 180)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    opacity: shotArea.containsMouse ? 1 : 0.85
                }
                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: 18
                    color: Theme.alpha(Theme.background, 0.7)
                    Text {
                        anchors.centerIn: parent
                        text: root.ago(shots.get(shot.index, "fileModified"))
                        color: Theme.subtext
                        font.family: Theme.font
                        font.pointSize: Theme.popupFontSize - 3
                    }
                }
                MouseArea {
                    id: shotArea
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: event => {
                        if (event?.button === Qt.RightButton) {
                            Quickshell.execDetached(["sh", "-c", Theme.bin.wlCopy + " < \"$1\"", "sh", shot.path])
                            Quickshell.execDetached([Theme.bin.notifySend, "-a", "Captures", "Screenshot copied", shots.get(shot.index, "fileName")])
                        } else root.open(shot.path)
                    }
                }
            }
        }
    }

    // the last two recordings
    Repeater {
        model: Math.min(2, clips.count)

        Rectangle {
            id: clip
            required property int index
            Layout.fillWidth: true
            implicitHeight: 30
            radius: Theme.innerRadius
            color: clipArea.containsMouse ? Theme.hover : "transparent"

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Theme.gapXs
                anchors.rightMargin: Theme.gapXs
                spacing: Theme.gapSm
                Text {
                    text: Icons.record
                    color: Theme.red
                    font.family: Theme.font
                    font.pointSize: Theme.iconSm
                }
                Text {
                    Layout.fillWidth: true
                    text: clips.get(clip.index, "fileName")
                    color: Theme.foreground
                    elide: Text.ElideMiddle
                    font.family: Theme.font
                    font.pointSize: Theme.popupFontSize - 1
                }
                Text {
                    text: root.ago(clips.get(clip.index, "fileModified"))
                    color: Theme.subtext
                    font.family: Theme.font
                    font.pointSize: Theme.popupFontSize - 2
                }
            }
            MouseArea {
                id: clipArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.open(clips.get(clip.index, "filePath"))
            }
        }
    }

    Text {
        visible: shots.count === 0 && clips.count === 0
        text: "No screenshots or recordings yet"
        color: Theme.muted
        font.family: Theme.font
        font.pointSize: Theme.popupFontSize
    }
}
