pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services

// Weather page (from the card, or "Weather" in the launcher): now, next hours, next days.
ColumnLayout {
    id: root

    spacing: Theme.gapMd

    readonly property var now: Weather.now
    // the week's range, for the day bars
    readonly property real lo: Math.min(...Weather.days.map(d => d.min))
    readonly property real hi: Math.max(...Weather.days.map(d => d.max))

    function hourOf(iso) {
        return iso.slice(11, 13)
    }
    function dayOf(iso, i) {
        if (i === 0) return "Today"
        return Qt.formatDate(new Date(iso + "T12:00"), "ddd")
    }

    Text {
        visible: !Weather.ready
        text: "Fetching the weather…"
        color: Theme.muted
        font.family: Theme.font
        font.pointSize: Theme.popupFontSize
    }

    RowLayout {
        visible: Weather.ready
        Layout.fillWidth: true
        spacing: Theme.padMd

        Text {
            text: Weather.icon
            color: Theme.accent
            font.family: Theme.font
            font.pointSize: 34
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            Text {
                text: Weather.temp
                color: Theme.foreground
                font.family: Theme.font
                font.features: Theme.numeric
                font.pointSize: Theme.popupFontSize + 14
                font.bold: true
            }
            Text {
                text: root.now ? Weather.describe(root.now.code) + " · feels " + Math.round(root.now.feels) + "°" : ""
                color: Theme.subtext
                font.family: Theme.font
                font.pointSize: Theme.popupFontSize
            }
        }
        ColumnLayout {
            spacing: 2
            Text {
                Layout.alignment: Qt.AlignRight
                text: Icons.wind + "  " + Math.round(root.now?.wind ?? 0) + " km/h"
                color: Theme.subtext
                font.family: Theme.font
                font.pointSize: Theme.popupFontSize - 1
            }
            Text {
                Layout.alignment: Qt.AlignRight
                text: Icons.humidity + "  " + Math.round(root.now?.humidity ?? 0) + "%"
                color: Theme.subtext
                font.family: Theme.font
                font.pointSize: Theme.popupFontSize - 1
            }
            Text {
                Layout.alignment: Qt.AlignRight
                visible: Weather.days.length > 0
                text: Icons.sunrise + " " + (Weather.days[0]?.sunrise.slice(11) ?? "") + "  " + Icons.sunset + " " + (Weather.days[0]?.sunset.slice(11) ?? "")
                color: Theme.subtext
                font.family: Theme.font
                font.pointSize: Theme.popupFontSize - 1
            }
        }
    }

    Rectangle {
        visible: Weather.ready
        Layout.fillWidth: true
        implicitHeight: hoursRow.implicitHeight + Theme.padSm * 2
        radius: Theme.innerRadius
        color: Theme.alpha(Theme.surface, 0.35)

        RowLayout {
            id: hoursRow
            anchors.fill: parent
            anchors.margins: Theme.padSm
            spacing: 0
            Repeater {
                model: Weather.hours.filter((h, i) => i % 2 === 0).slice(0, 12)
                ColumnLayout {
                    required property var modelData
                    required property int index
                    Layout.fillWidth: true
                    // layouts are no wider than their texts unless told
                    Layout.maximumWidth: 9999
                    spacing: 3
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: parent.index === 0 ? "now" : root.hourOf(parent.modelData.time)
                        color: Theme.subtext
                        font.family: Theme.font
                        font.pointSize: Theme.popupFontSize - 2
                    }
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: Icons.weather(parent.modelData.code, parent.modelData.day)
                        color: Theme.accent
                        font.family: Theme.font
                        font.pointSize: Theme.iconMd
                    }
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: Math.round(parent.modelData.temp) + "°"
                        color: Theme.foreground
                        font.family: Theme.font
                        font.features: Theme.numeric
                        font.pointSize: Theme.popupFontSize - 1
                    }
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: parent.modelData.rain > 0 ? parent.modelData.rain + "%" : " "
                        color: Theme.blue
                        font.family: Theme.font
                        font.pointSize: Theme.popupFontSize - 3
                    }
                }
            }
        }
    }

    RowLayout {
        visible: Weather.ready
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: Theme.gapSm

        Repeater {
            model: Weather.days

            Rectangle {
                id: day
                required property var modelData
                required property int index
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                radius: Theme.innerRadius + 2
                color: day.index === 0 ? Theme.alpha(Theme.accent, 0.12) : Theme.alpha(Theme.surface, 0.35)
                border.width: day.index === 0 ? Theme.borderWidth : 0
                border.color: Theme.alpha(Theme.accent, 0.4)

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: Theme.padMd
                    spacing: Theme.gapSm

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: root.dayOf(day.modelData.date, day.index)
                        color: day.index === 0 ? Theme.foreground : Theme.subtext
                        font.family: Theme.font
                        font.pointSize: Theme.popupFontSize
                        font.bold: day.index === 0
                    }
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: Icons.weather(day.modelData.code, true)
                        color: Theme.accent
                        font.family: Theme.font
                        font.pointSize: Theme.iconLg
                    }
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: Weather.describe(day.modelData.code)
                        color: Theme.muted
                        elide: Text.ElideRight
                        Layout.maximumWidth: parent.width
                        font.family: Theme.font
                        font.pointSize: Theme.popupFontSize - 2
                    }
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: Math.round(day.modelData.max) + "°"
                        color: Theme.foreground
                        font.family: Theme.font
                        font.features: Theme.numeric
                        font.pointSize: Theme.popupFontSize + 4
                        font.bold: true
                    }
                    // the day's range within the week's, warm on top
                    Rectangle {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.fillHeight: true
                        implicitWidth: 8
                        radius: 4
                        color: Theme.track
                        Rectangle {
                            readonly property real span: Math.max(1, root.hi - root.lo)
                            width: parent.width
                            radius: 4
                            y: parent.height * (root.hi - day.modelData.max) / span
                            height: Math.max(8, parent.height * (day.modelData.max - day.modelData.min) / span)
                            gradient: Gradient {
                                GradientStop { position: 0; color: Theme.orange }
                                GradientStop { position: 1; color: Theme.blue }
                            }
                        }
                    }
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: Math.round(day.modelData.min) + "°"
                        color: Theme.subtext
                        font.family: Theme.font
                        font.features: Theme.numeric
                        font.pointSize: Theme.popupFontSize
                    }
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: day.modelData.rain > 0 ? Icons.umbrella + " " + day.modelData.rain + "%" : " "
                        color: Theme.blue
                        font.family: Theme.font
                        font.pointSize: Theme.popupFontSize - 1
                    }
                }
            }
        }
    }

    Text {
        visible: Weather.ready
        text: "open-meteo · " + (Weather.updated > 0 ? "updated " + Qt.formatTime(new Date(Weather.updated), "HH:mm") : "cached")
        color: Theme.muted
        font.family: Theme.font
        font.pointSize: Theme.popupFontSize - 2
    }
}
