import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.services

// Hotkey overlay: titled binds from hyprland/binds.nix by section. Tabs: binds to learn,
// then the basic ones. Tab or arrows switch; any other key or click closes.
PanelWindow {
    id: root

    readonly property bool open: Panels.current === "hotkeys"
    readonly property var tabs: ["Hotkeys", "Basics"]
    // 0 to learn, 1 basic
    property int page: 0
    onOpenChanged: if (open) page = 0

    // keysyms as binds.nix names them
    readonly property var names: ({
        KP_Add: "Keypad +",
        KP_Subtract: "Keypad -",
        XF86AudioRaiseVolume: "Volume Up",
        XF86AudioLowerVolume: "Volume Down",
        XF86AudioMute: "Mute",
        XF86AudioMicMute: "Mic Mute",
        XF86MonBrightnessUp: "Brightness Up",
        XF86MonBrightnessDown: "Brightness Down",
        space: "Space",
        Return: "Enter",
        bracketleft: "[",
        bracketright: "]",
        minus: "-",
        equal: "=",
        slash: "/",
        grave: "`",
        comma: ",",
        period: "."
    })

    function keys(combo) {
        return combo.split("+").map(k => names[k] ?? (k.length === 1 ? k.toUpperCase() : k))
    }

    // current tab's binds by section, empty ones dropped
    readonly property var pageSections: Theme.hotkeys
        .map(s => ({ name: s.name, binds: s.binds.filter(b => (b.basic === true) === (root.page === 1)) }))
        .filter(s => s.binds.length > 0)

    // sections into the shortest column, then grid cells; long lists get 3 columns
    readonly property var columns: {
        const sections = root.pageSections
        const total = sections.reduce((n, s) => n + s.binds.length + 1, 0)
        const cols = total > 45 ? [[], [], []] : [[], []]
        const rows = cols.map(() => 0)
        for (const s of sections) {
            const c = rows.indexOf(Math.min(...rows))
            rows[c] += s.binds.length + 1
            cols[c].push({ kind: "header", text: s.name })
            for (const b of s.binds) {
                cols[c].push({ kind: "keys", keys: keys(b.key) })
                cols[c].push({ kind: "title", text: b.title })
            }
        }
        return cols.filter(c => c.length > 0)
    }

    screen: Panels.screen
    visible: open || backdrop.opacity > 0
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusiveZone: -1
    color: "transparent"

    WlrLayershell.namespace: "haku-hotkeys"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    mask: Region {
        item: root.open ? backdrop : null
    }
    BackgroundEffect.blurRegion: Region {
        item: root.open ? backdrop : null
    }

    Rectangle {
        id: backdrop
        anchors.fill: parent
        color: Theme.alpha(Theme.background, 0.55)
        opacity: root.open ? 1 : 0

        Behavior on opacity {
            NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic }
        }

        // lone modifiers stay, so Mod+/ can toggle it shut
        focus: root.open
        Keys.onPressed: e => {
            if ([Qt.Key_Super_L, Qt.Key_Super_R, Qt.Key_Meta, Qt.Key_Shift, Qt.Key_Control, Qt.Key_Alt].includes(e.key)) return
            e.accepted = true
            if (e.key === Qt.Key_Tab || e.key === Qt.Key_Right) root.page = (root.page + 1) % root.tabs.length
            else if (e.key === Qt.Key_Backtab || e.key === Qt.Key_Left) root.page = (root.page + root.tabs.length - 1) % root.tabs.length
            else Panels.close()
        }

        MouseArea {
            anchors.fill: parent
            onClicked: Panels.close()
        }

        Rectangle {
            id: card
            anchors.centerIn: parent
            width: content.implicitWidth + Theme.pad * 4
            height: content.implicitHeight + Theme.pad * 4
            radius: Theme.radius
            color: Theme.cardColor
            border.color: Theme.cardBorder
            border.width: Theme.borderWidth

            opacity: root.open ? 1 : 0
            scale: root.open ? 1 : 0.94
            Behavior on opacity {
                NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic }
            }
            Behavior on scale {
                NumberAnimation { duration: Theme.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easing }
            }

            ColumnLayout {
                id: content
                anchors.centerIn: parent
                spacing: Theme.padLg

                Text {
                    text: "Hotkeys"
                    color: Theme.foreground
                    font.family: Theme.font
                    font.pointSize: Theme.popupFontSize + 6
                    font.bold: true
                }

                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: Theme.gapXs

                    Repeater {
                        model: root.tabs

                        Rectangle {
                            id: tab
                            required property string modelData
                            required property int index
                            readonly property bool selected: root.page === index

                            implicitWidth: tabLabel.implicitWidth + Theme.pad * 2
                            implicitHeight: tabLabel.implicitHeight + Theme.padXs * 2
                            radius: Theme.innerRadius
                            color: selected ? Theme.alpha(Theme.accent, 0.18) : "transparent"

                            Text {
                                id: tabLabel
                                anchors.centerIn: parent
                                text: tab.modelData
                                color: tab.selected ? Theme.accent : Theme.subtext
                                font.family: Theme.font
                                font.pointSize: Theme.popupFontSize - 1
                                font.bold: tab.selected
                            }

                            MouseArea {
                                anchors.fill: parent
                                onClicked: root.page = tab.index
                            }
                        }
                    }
                }

                RowLayout {
                    spacing: Theme.gapXxl

                    Repeater {
                        model: root.columns

                        GridLayout {
                            id: column
                            required property var modelData
                            Layout.alignment: Qt.AlignTop
                            columns: 2
                            columnSpacing: Theme.gapLg
                            rowSpacing: Theme.padXs

                            Repeater {
                                model: column.modelData

                                Loader {
                                    id: cell
                                    required property var modelData
                                    required property int index
                                    readonly property bool header: modelData.kind === "header"

                                    Layout.columnSpan: header ? 2 : 1
                                    Layout.alignment: modelData.kind === "keys" ? Qt.AlignRight | Qt.AlignVCenter : Qt.AlignLeft | Qt.AlignVCenter
                                    Layout.topMargin: header && index > 0 ? 12 : 0
                                    sourceComponent: header ? headerCell : modelData.kind === "keys" ? keysCell : titleCell

                                    Component {
                                        id: headerCell
                                        Text {
                                            text: cell.modelData.text
                                            color: Theme.accent
                                            font.family: Theme.font
                                            font.pointSize: Theme.popupFontSize - 1
                                            font.bold: true
                                        }
                                    }

                                    Component {
                                        id: titleCell
                                        Text {
                                            text: cell.modelData.text
                                            color: Theme.foreground
                                            font.family: Theme.font
                                            font.pointSize: Theme.popupFontSize
                                        }
                                    }

                                    Component {
                                        id: keysCell
                                        Row {
                                            spacing: Theme.gapXs

                                            Repeater {
                                                model: cell.modelData.keys

                                                Rectangle {
                                                    required property string modelData
                                                    implicitWidth: Math.max(cap.implicitWidth + 12, implicitHeight)
                                                    implicitHeight: cap.implicitHeight + 6
                                                    radius: Theme.innerRadius
                                                    color: Theme.well
                                                    border.color: Theme.cardBorder
                                                    border.width: Theme.borderWidth

                                                    Text {
                                                        id: cap
                                                        anchors.centerIn: parent
                                                        text: parent.modelData
                                                        color: Theme.subtext
                                                        font.family: Theme.font
                                                        font.pointSize: Theme.popupFontSize - 2
                                                        font.bold: true
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: "Tab switches page, any other key closes"
                    color: Theme.subtext
                    font.family: Theme.font
                    font.pointSize: Theme.popupFontSize - 1
                }
            }
        }
    }
}
