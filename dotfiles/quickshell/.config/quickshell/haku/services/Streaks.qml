pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// LeetCode and Monkeytype streaks, every 30 minutes. Monkeytype only gives today's, so
// readings are kept per day under ~/.local/state. Usernames from vars.toml (docs/vars.md);
// empty ones aren't fetched.
Singleton {
    id: root

    readonly property string leetUser: Theme.accounts.leetcode
    readonly property string monkeyUser: Theme.accounts.typemonkey
    readonly property string historyFile: Quickshell.env("HOME") + "/.local/state/haku/monkeytype-streaks.json"

    // LeetCode: streak, active days this year, "yyyy-MM-dd" (UTC) -> submissions
    property int leetStreak: 0
    property int leetActive: 0
    property var leetCounts: ({})
    property bool leetLoaded: false

    // Monkeytype: current and best streak
    property int monkeyStreak: 0
    property int monkeyBest: 0
    property bool monkeyLoaded: false
    // "yyyy-MM-dd" (local) -> streak that day
    property var monkeyHistory: ({})
    // read history before writing, so a write can't drop it
    property bool historyLoaded: false

    // days the streak grew: a test was finished
    readonly property var monkeyActive: {
        const out = {}
        for (const k in monkeyHistory) {
            const prev = dayShift(k, -1)
            if (prev in monkeyHistory && monkeyHistory[k] > monkeyHistory[prev]) out[k] = 1
        }
        return out
    }
    // first knowable day: the one after the earliest reading
    readonly property string monkeySince: {
        const keys = Object.keys(monkeyHistory).sort()
        return keys.length ? dayShift(keys[0], 1) : ""
    }

    function dayShift(key, n) {
        const [y, m, d] = key.split("-").map(Number)
        return Qt.formatDate(new Date(y, m - 1, d + n), "yyyy-MM-dd")
    }

    function refresh() {
        if (!historyLoaded) return
        if (leetUser !== "" && !leet.running) leet.running = true
        if (monkeyUser !== "" && !monkey.running) monkey.running = true
    }

    function record(streak) {
        const days = Object.assign({}, monkeyHistory)
        days[Qt.formatDate(new Date(), "yyyy-MM-dd")] = streak
        monkeyHistory = days
        saver.payload = JSON.stringify({ user: monkeyUser, days: days })
        saver.running = true
    }

    Component.onCompleted: loader.running = true

    Timer {
        interval: 1800000
        running: true
        repeat: true
        onTriggered: root.refresh()
    }

    // ~/.local/state/haku/monkeytype-streaks.json; "" if none yet
    Process {
        id: loader
        command: ["sh", "-c", "cat \"$1\" 2>/dev/null || true", "sh", root.historyFile]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const saved = JSON.parse(text)
                    if (saved.user === root.monkeyUser) root.monkeyHistory = saved.days
                } catch (e) {}
                root.historyLoaded = true
                root.refresh()
            }
        }
    }

    Process {
        id: saver
        property string payload: ""
        command: ["sh", "-c", "mkdir -p \"$(dirname \"$1\")\" && printf '%s' \"$2\" > \"$1\"", "sh", root.historyFile, payload]
    }

    // LeetCode's public GraphQL: last year's calendar and their streak
    Process {
        id: leet
        command: [Theme.bin.curl, "-s", "-m", "20", "-X", "POST", "https://leetcode.com/graphql",
            "-H", "Content-Type: application/json",
            "-d", JSON.stringify({
                query: "query userProfileCalendar($username: String!) { matchedUser(username: $username) { userCalendar { streak totalActiveDays submissionCalendar } } }",
                variables: { username: root.leetUser }
            })]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const cal = JSON.parse(text).data.matchedUser.userCalendar
                    // unix midnights (UTC) -> their UTC day
                    const counts = {}
                    for (const [ts, n] of Object.entries(JSON.parse(cal.submissionCalendar))) {
                        const k = new Date(Number(ts) * 1000).toISOString().slice(0, 10)
                        counts[k] = (counts[k] || 0) + n
                    }
                    root.leetCounts = counts
                    root.leetStreak = cal.streak
                    root.leetActive = cal.totalActiveDays
                    root.leetLoaded = true
                } catch (e) {
                    root.leetLoaded = false
                }
            }
        }
    }

    // public profile: "streak" and "maxStreak" are plain numbers
    Process {
        id: monkey
        command: [Theme.bin.curl, "-s", "-m", "20",
            "https://api.monkeytype.com/users/" + encodeURIComponent(root.monkeyUser) + "/profile?isUid=false"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(text).data
                    root.monkeyStreak = d.streak
                    root.monkeyBest = d.maxStreak
                    root.monkeyLoaded = true
                    root.record(d.streak)
                } catch (e) {
                    root.monkeyLoaded = false
                }
            }
        }
    }
}
