import QtQuick
import QtQuick.Layouts
import qs.services
import qs.widgets

// Streaks one at a time: commits, LeetCode, Monkeytype. Each tab: the streak and a day
// grid (26 weeks by default). Opening replays the intro (counts up, grids fill).
ColumnLayout {
    id: root

    property bool open: false
    // grid history; the wide Focus tab shows a year
    property int weeks: 26
    spacing: Theme.gapSm
    Layout.fillWidth: true

    property int current: 0
    readonly property var names: ["Commits", "LeetCode", "Monkeytype"]

    // commits: local days, every repo (services/Commits.qml)
    readonly property int commitToday: Commits.counts[Qt.formatDate(new Date(), "yyyy-MM-dd")] || 0
    readonly property int commitStreak: {
        const counts = Commits.counts
        const now = new Date()
        let i = commitToday > 0 ? 0 : 1
        let n = 0
        while ((counts[Qt.formatDate(new Date(now.getFullYear(), now.getMonth(), now.getDate() - i), "yyyy-MM-dd")] || 0) > 0) {
            n++
            i++
        }
        return n
    }

    // leetcode: UTC days, like its calendar
    readonly property string utcToday: new Date().toISOString().slice(0, 10)
    readonly property int leetToday: Streaks.leetCounts[utcToday] || 0

    readonly property real monkeyRatio: open && Streaks.monkeyBest > 0
        ? Math.min(1, Streaks.monkeyStreak / Streaks.monkeyBest) : 0

    property real reveal: 0
    property real shownCommit: 0
    property real shownLeet: 0
    property real shownMonkey: 0

    ParallelAnimation {
        id: intro
        NumberAnimation { target: root; property: "reveal"; from: 0; to: 1; duration: 1100; easing.type: Easing.OutCubic }
        NumberAnimation { target: root; property: "shownCommit"; from: 0; to: root.commitStreak; duration: 900; easing.type: Easing.OutCubic }
        NumberAnimation { target: root; property: "shownLeet"; from: 0; to: Streaks.leetStreak; duration: 900; easing.type: Easing.OutCubic }
        NumberAnimation { target: root; property: "shownMonkey"; from: 0; to: Streaks.monkeyStreak; duration: 900; easing.type: Easing.OutCubic }
    }

    onOpenChanged: if (open) intro.restart()
    onCurrentChanged: intro.restart()

    // new numbers while open replay the intro
    Connections {
        target: Streaks
        function onLeetStreakChanged() { if (root.open) intro.restart() }
        function onMonkeyStreakChanged() { if (root.open) intro.restart() }
    }
    Connections {
        target: Commits
        function onCountsChanged() { if (root.open) intro.restart() }
    }

    component Label: Text {
        color: Theme.subtext
        font.family: Theme.font
        font.pointSize: Theme.popupFontSize - 1
    }

    // page: streak left, totals right, grid below
    component StreakPage: Surface {
        id: page

        property string label
        property color tint
        property real shown: 0
        property string streakLabel: "day streak"
        property string topRight: ""
        property string bottomRight: ""
        property string caption: ""
        // false: show the hint (username unset)
        property bool configured: true
        property string hint: ""
        property var counts: ({})
        property bool utc: false
        property bool binary: false
        property string since: ""
        property string unit: "days"

        padding: Theme.padMd
        spacing: Theme.gapMd

        Label {
            Layout.fillWidth: true
            visible: !page.configured
            text: page.hint
            wrapMode: Text.Wrap
        }

        RowLayout {
            Layout.fillWidth: true
            visible: page.configured
            spacing: Theme.gapMd

            ColumnLayout {
                spacing: 0

                Label {
                    text: page.label
                    font.letterSpacing: 2
                }
                Text {
                    text: Math.round(page.shown)
                    color: page.tint
                    font.family: Theme.font
                    font.features: Theme.numeric
                    font.pointSize: Theme.popupFontSize + 12
                    font.bold: true
                }
                Label { text: page.streakLabel }
            }

            Item { Layout.fillWidth: true }

            ColumnLayout {
                Layout.alignment: Qt.AlignRight
                spacing: Theme.gapXs

                Label {
                    Layout.alignment: Qt.AlignRight
                    text: page.topRight
                }
                Label {
                    Layout.alignment: Qt.AlignRight
                    text: page.bottomRight
                }
            }
        }

        DayGrid {
            id: dayGrid
            Layout.fillWidth: true
            weeks: root.weeks
            visible: page.configured
            counts: page.counts
            utc: page.utc
            binary: page.binary
            since: page.since
            unit: page.unit
            tint: page.tint
            reveal: root.reveal
        }

        RowLayout {
            Layout.fillWidth: true
            visible: page.configured
            spacing: Theme.gapMd

            Text {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: dayGrid.hovered ? dayGrid.describe(dayGrid.hovered) : page.caption
                color: dayGrid.hovered ? Theme.foreground : Theme.subtext
                font.family: Theme.font
                font.pointSize: Theme.micro
            }
            // the window's total; Monkeytype has no counts
            Label {
                text: page.binary
                    ? dayGrid.active + " of " + dayGrid.tracked + " days"
                    : dayGrid.total + " " + page.unit + " in " + dayGrid.weeks + " weeks"
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Theme.gapXs

        Repeater {
            model: root.names

            Rectangle {
                required property string modelData
                required property int index
                readonly property bool selected: index === root.current

                Layout.fillWidth: true
                implicitHeight: 30
                radius: Theme.innerRadius - 2
                color: selected ? Theme.alpha(Theme.accent, 0.18)
                    : tabArea.containsMouse ? Theme.hover : "transparent"

                Behavior on color {
                    ColorAnimation { duration: Theme.fast }
                }

                Text {
                    anchors.centerIn: parent
                    text: parent.modelData
                    color: parent.selected ? Theme.foreground : Theme.subtext
                    font.family: Theme.font
                    font.pointSize: Theme.popupFontSize - 1
                    font.bold: parent.selected
                }

                // sliding bar under the selected tab
                Rectangle {
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 2
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: parent.selected ? parent.width * 0.4 : 0
                    height: 2
                    radius: 1
                    color: Theme.accent

                    Behavior on width {
                        NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic }
                    }
                }

                MouseArea {
                    id: tabArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.current = index
                }
            }
        }
    }

    StackLayout {
        Layout.fillWidth: true
        currentIndex: root.current

        StreakPage {
            Layout.fillWidth: true
            label: "COMMITS"
            tint: Theme.accent
            shown: root.shownCommit
            topRight: root.commitToday + (root.commitToday === 1 ? " commit today" : " commits today")
            bottomRight: "all your repos"
            caption: "git commits by you, per day"
            counts: Commits.counts
            unit: "commits"
        }

        StreakPage {
            Layout.fillWidth: true
            label: "LEETCODE"
            tint: Theme.orange
            shown: root.shownLeet
            topRight: root.leetToday + (root.leetToday === 1 ? " submission today" : " submissions today")
            bottomRight: Streaks.leetActive + " active days this year"
            caption: "accepted and attempted submissions, per day"
            configured: Streaks.leetUser !== ""
            hint: "set accounts.leetcode in vars.toml"
            counts: Streaks.leetCounts
            utc: true
            unit: "submissions"
        }

        StreakPage {
            Layout.fillWidth: true
            label: "MONKEYTYPE"
            tint: Theme.yellow
            shown: root.shownMonkey
            topRight: "best " + Streaks.monkeyBest
            bottomRight: Streaks.monkeyStreak >= Streaks.monkeyBest && Streaks.monkeyBest > 0
                ? "at your best"
                : (Streaks.monkeyBest - Streaks.monkeyStreak) + " to your best"
            caption: "a day counts when the streak grew; kept from when this started"
            configured: Streaks.monkeyUser !== ""
            hint: "set accounts.typemonkey in vars.toml"
            counts: Streaks.monkeyActive
            binary: true
            since: Streaks.monkeySince
        }
    }
}
