pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.widgets

// Weather now, next hours and days, and today's sun arc (from the night light's
// sunrise and sunset). Click for the full forecast.
Pane {
    id: root

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }
    readonly property date now: clock.date
    readonly property bool up: now >= NightLight.sunriseAt && now < NightLight.sunsetAt
    readonly property real frac: up ? (now - NightLight.sunriseAt) / (NightLight.sunsetAt - NightLight.sunriseAt) : 0
    onFracChanged: arc.requestPaint()

    function span(ms) {
        const mins = Math.max(0, Math.floor(ms / 60000))
        const h = Math.floor(mins / 60), m = mins % 60
        return h > 0 ? h + "h " + m + "m" : m + "m"
    }

    MouseArea {
        parent: root
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: Panels.openDetail("weather")
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Theme.padSm
        Text {
            text: Weather.icon
            color: Theme.accent
            font.family: Theme.font
            font.pointSize: 26
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            Text {
                text: Weather.temp
                color: Theme.foreground
                font.family: Theme.font
                font.features: Theme.numeric
                font.pointSize: Theme.popupFontSize + 10
                font.bold: true
            }
            Text {
                Layout.fillWidth: true
                text: Weather.now ? Weather.describe(Weather.now.code) + " · feels " + Math.round(Weather.now.feels) + "°" : "Fetching…"
                color: Theme.subtext
                elide: Text.ElideRight
                font.family: Theme.font
                font.pointSize: Theme.popupFontSize - 1
            }
        }
        ColumnLayout {
            visible: Weather.days.length > 0
            spacing: 0
            Text {
                Layout.alignment: Qt.AlignRight
                text: Math.round(Weather.days[0]?.max ?? 0) + "°"
                color: Theme.foreground
                font.family: Theme.font
                font.pointSize: Theme.popupFontSize
            }
            Text {
                Layout.alignment: Qt.AlignRight
                text: Math.round(Weather.days[0]?.min ?? 0) + "°"
                color: Theme.subtext
                font.family: Theme.font
                font.pointSize: Theme.popupFontSize
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 0
        Repeater {
            model: Weather.hours.filter((h, i) => i > 0 && i % 3 === 0).slice(0, 5)
            ColumnLayout {
                id: hour
                required property var modelData
                Layout.fillWidth: true
                // layouts are no wider than their texts unless told
                Layout.maximumWidth: 9999
                spacing: 2
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: hour.modelData.time.slice(11, 13)
                    color: Theme.muted
                    font.family: Theme.font
                    font.pointSize: Theme.popupFontSize - 2
                }
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: Icons.weather(hour.modelData.code, hour.modelData.day)
                    color: Theme.accent
                    font.family: Theme.font
                    font.pointSize: Theme.iconSm
                }
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: Math.round(hour.modelData.temp) + "°"
                    color: Theme.foreground
                    font.family: Theme.font
                    font.pointSize: Theme.popupFontSize - 1
                }
            }
        }
    }

    readonly property real lo: Math.min(...Weather.days.map(d => d.min))
    readonly property real hi: Math.max(...Weather.days.map(d => d.max))
    Repeater {
        model: Weather.days.slice(1, 6)
        RowLayout {
            id: dayRow
            required property var modelData
            Layout.fillWidth: true
            spacing: Theme.gapSm
            Text {
                Layout.preferredWidth: 34
                text: Qt.formatDate(new Date(dayRow.modelData.date + "T12:00"), "ddd")
                color: Theme.subtext
                font.family: Theme.font
                font.pointSize: Theme.popupFontSize - 1
            }
            Text {
                Layout.preferredWidth: 20
                text: Icons.weather(dayRow.modelData.code, true)
                color: Theme.accent
                font.family: Theme.font
                font.pointSize: Theme.iconSm - 1
            }
            Text {
                Layout.preferredWidth: 26
                horizontalAlignment: Text.AlignRight
                text: Math.round(dayRow.modelData.min) + "°"
                color: Theme.subtext
                font.family: Theme.font
                font.features: Theme.numeric
                font.pointSize: Theme.popupFontSize - 1
            }
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 5
                radius: 3
                color: Theme.track
                Rectangle {
                    readonly property real span: Math.max(1, root.hi - root.lo)
                    x: parent.width * (dayRow.modelData.min - root.lo) / span
                    width: Math.max(5, parent.width * (dayRow.modelData.max - dayRow.modelData.min) / span)
                    height: parent.height
                    radius: 3
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: Theme.blue }
                        GradientStop { position: 1; color: Theme.orange }
                    }
                }
            }
            Text {
                Layout.preferredWidth: 26
                text: Math.round(dayRow.modelData.max) + "°"
                color: Theme.foreground
                font.family: Theme.font
                font.features: Theme.numeric
                font.pointSize: Theme.popupFontSize - 1
            }
            Text {
                Layout.preferredWidth: 34
                horizontalAlignment: Text.AlignRight
                text: dayRow.modelData.rain > 0 ? dayRow.modelData.rain + "%" : ""
                color: Theme.blue
                font.family: Theme.font
                font.pointSize: Theme.popupFontSize - 2
            }
        }
    }

    Canvas {
        id: arc
        Layout.fillWidth: true
        // the arc takes the height left, up to a point
        Layout.fillHeight: true
        Layout.maximumHeight: 110
        Layout.minimumHeight: 50
        Layout.topMargin: Theme.gapXs
        onHeightChanged: requestPaint()
        onWidthChanged: requestPaint()
        onPaint: {
            const ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            const hy = height - 6, cx = width / 2, r = Math.min(width / 2 - 10, height - 12)
            ctx.lineWidth = 2
            ctx.strokeStyle = Theme.alpha(Theme.surface, 0.9)
            ctx.beginPath(); ctx.moveTo(4, hy); ctx.lineTo(width - 4, hy); ctx.stroke()
            ctx.strokeStyle = Theme.muted
            ctx.beginPath(); ctx.ellipse(cx - width / 2 + 10, hy - r, width - 20, r * 2); ctx.stroke()
            ctx.clearRect(0, hy + 1, width, height)
            if (!root.up) return
            const a = Math.PI + Math.PI * root.frac
            const rx = width / 2 - 10
            const sx = cx + rx * Math.cos(a), sy = hy + r * Math.sin(a)
            ctx.fillStyle = Theme.yellow
            ctx.beginPath(); ctx.arc(sx, sy, 6, 0, 2 * Math.PI); ctx.fill()
        }
    }
    RowLayout {
        Layout.fillWidth: true
        Text {
            Layout.fillWidth: true
            text: Icons.sunrise + " " + Qt.formatTime(NightLight.sunriseAt, "HH:mm")
            color: Theme.subtext
            font.family: Theme.font
            font.pointSize: Theme.popupFontSize - 1
        }
        Text {
            text: root.up ? "sunset in " + root.span(NightLight.sunsetAt - root.now)
                : "sunrise in " + root.span((root.now < NightLight.sunriseAt ? NightLight.sunriseAt : new Date(NightLight.sunriseAt.getTime() + 86400000)) - root.now)
            color: Theme.yellow
            font.family: Theme.font
            font.pointSize: Theme.popupFontSize - 1
        }
        Text {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignRight
            text: Qt.formatTime(NightLight.sunsetAt, "HH:mm") + " " + Icons.sunset
            color: Theme.subtext
            font.family: Theme.font
            font.pointSize: Theme.popupFontSize - 1
        }
    }
}
