import QtQuick
import QtQuick.Layouts
import qs.services
import qs.widgets

// Every process, sorted by CPU, memory or name either way; end or kill from its row.
ColumnLayout {
    id: root

    spacing: Theme.gapMd
    Layout.fillWidth: true

    property string sortKey: "cpu"
    property bool descending: true
    // end or kill waits a few seconds for a second press
    property int armedPid: -1
    property string armedSig: ""

    readonly property var sorted: {
        const dir = descending ? -1 : 1
        const list = Procs.rows.slice()
        list.sort((a, b) => {
            if (sortKey === "name") return dir * a.name.localeCompare(b.name)
            const k = sortKey === "mem" ? "rss" : "cpu"
            return dir * (a[k] - b[k])
        })
        return list
    }

    function pick(key) {
        if (sortKey === key) descending = !descending
        else {
            sortKey = key
            descending = key !== "name"
        }
    }

    function press(pid, sig) {
        if (armedPid === pid && armedSig === sig) {
            Procs.signal(pid, sig)
            disarm()
        } else {
            armedPid = pid
            armedSig = sig
            disarmTimer.restart()
        }
    }

    function disarm() {
        armedPid = -1
        armedSig = ""
        disarmTimer.stop()
    }

    Timer {
        id: disarmTimer
        interval: 3000
        onTriggered: root.disarm()
    }

    // sorts by its key, shows the direction when active
    component SortHead: Text {
        property string key: ""
        property string label: ""
        color: root.sortKey === key ? Theme.foreground : Theme.muted
        text: (root.sortKey === key ? (root.descending ? "▼ " : "▲ ") : "") + label
        font.family: Theme.font
        font.pointSize: Theme.popupFontSize - 2
        font.letterSpacing: 1
        font.bold: root.sortKey === key

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.pick(parent.key)
        }
    }

    // end (TERM) or kill (KILL): first press arms, second sends
    component Act: Rectangle {
        property int pid: -1
        property string sig: "TERM"
        property string label: ""
        readonly property bool armed: root.armedPid === pid && root.armedSig === sig

        visible: pid > 2
        implicitWidth: 62
        implicitHeight: 22
        radius: Theme.innerRadius - 4
        color: armed ? Theme.alpha(Theme.red, 0.35)
            : actArea.containsMouse ? Theme.hover : "transparent"
        border.width: Theme.borderWidth
        border.color: armed || sig === "KILL" ? Theme.red : Theme.surface

        Text {
            anchors.centerIn: parent
            text: parent.armed ? "sure?" : parent.label
            color: parent.armed || parent.sig === "KILL" ? Theme.red : Theme.foreground
            font.family: Theme.font
            font.pointSize: Theme.popupFontSize - 2
        }

        MouseArea {
            id: actArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.press(parent.pid, parent.sig)
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Theme.gapMd

        Text {
            text: "load " + Stats.load
            color: Theme.subtext
            font.family: Theme.font
            font.features: Theme.numeric
            font.pointSize: Theme.popupFontSize
        }
        Item { Layout.fillWidth: true }
        Text {
            text: Procs.rows.length + " processes"
            color: Theme.subtext
            font.family: Theme.font
            font.pointSize: Theme.popupFontSize
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Theme.gapSm

        SortHead {
            Layout.fillWidth: true
            key: "name"
            label: "NAME"
        }
        Text {
            Layout.preferredWidth: 64
            horizontalAlignment: Text.AlignRight
            text: "PID"
            color: Theme.muted
            font.family: Theme.font
            font.pointSize: Theme.popupFontSize - 2
            font.letterSpacing: 1
        }
        Text {
            Layout.preferredWidth: 84
            text: "USER"
            color: Theme.muted
            font.family: Theme.font
            font.pointSize: Theme.popupFontSize - 2
            font.letterSpacing: 1
        }
        SortHead {
            Layout.preferredWidth: 70
            horizontalAlignment: Text.AlignRight
            key: "cpu"
            label: "CPU"
        }
        SortHead {
            Layout.preferredWidth: 84
            horizontalAlignment: Text.AlignRight
            key: "mem"
            label: "MEM"
        }
        Item { Layout.preferredWidth: 130 }
    }

    ListView {
        id: list
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.minimumHeight: 200
        clip: true
        model: root.sorted

        delegate: Rectangle {
            required property var modelData

            width: list.width
            height: 26
            color: rowArea.containsMouse ? Theme.hover : "transparent"

            MouseArea {
                id: rowArea
                anchors.fill: parent
                hoverEnabled: true
            }

            RowLayout {
                anchors.fill: parent
                spacing: Theme.gapSm

                Text {
                    Layout.fillWidth: true
                    text: modelData.name
                    elide: Text.ElideRight
                    color: Theme.foreground
                    font.family: Theme.font
                    font.pointSize: Theme.popupFontSize - 1
                }
                Text {
                    Layout.preferredWidth: 64
                    horizontalAlignment: Text.AlignRight
                    text: modelData.pid
                    color: Theme.subtext
                    font.family: Theme.font
                    font.features: Theme.numeric
                    font.pointSize: Theme.popupFontSize - 1
                }
                Text {
                    Layout.preferredWidth: 84
                    text: modelData.user
                    elide: Text.ElideRight
                    color: Theme.subtext
                    font.family: Theme.font
                    font.pointSize: Theme.popupFontSize - 1
                }
                Text {
                    Layout.preferredWidth: 70
                    horizontalAlignment: Text.AlignRight
                    text: modelData.cpu.toFixed(1) + "%"
                    color: modelData.cpu >= 50 ? Theme.red : Theme.foreground
                    font.family: Theme.font
                    font.features: Theme.numeric
                    font.pointSize: Theme.popupFontSize - 1
                }
                Text {
                    Layout.preferredWidth: 84
                    horizontalAlignment: Text.AlignRight
                    text: modelData.rss >= 1024 ? (modelData.rss / 1024).toFixed(1) + " GiB" : Math.round(modelData.rss) + " MiB"
                    color: Theme.foreground
                    font.family: Theme.font
                    font.features: Theme.numeric
                    font.pointSize: Theme.popupFontSize - 1
                }
                RowLayout {
                    Layout.preferredWidth: 130
                    spacing: Theme.gapXs

                    Act {
                        pid: modelData.pid
                        sig: "TERM"
                        label: "end"
                    }
                    Act {
                        pid: modelData.pid
                        sig: "KILL"
                        label: "kill"
                    }
                }
            }
        }
    }
}
