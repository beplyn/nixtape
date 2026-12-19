pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import qs.services
import qs.widgets

// The tray, from its pill on the bar: one row per item. Click activates it, right
// click (or an item that is only a menu) opens its menu beside the row.
Panel {
    id: root

    name: "tray"
    align: Qt.AlignRight
    cardWidth: 280
    spacing: Theme.gapXs

    Heading {
        text: "Tray"
    }

    Repeater {
        model: SystemTray.items

        MouseArea {
            id: row
            required property SystemTrayItem modelData

            Layout.fillWidth: true
            implicitHeight: 34
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor

            onClicked: event => {
                if (event?.button === Qt.RightButton || modelData.onlyMenu) {
                    const p = row.mapToItem(null, row.width, 0)
                    modelData.display(root, p.x, p.y)
                } else {
                    modelData.activate()
                    Panels.close()
                }
            }

            Rectangle {
                anchors.fill: parent
                radius: Theme.innerRadius
                color: row.containsMouse ? Theme.hover : "transparent"
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Theme.padSm
                anchors.rightMargin: Theme.padSm
                spacing: Theme.gapSm

                IconImage {
                    implicitSize: 18
                    source: row.modelData.icon
                }
                Text {
                    Layout.fillWidth: true
                    text: row.modelData.tooltipTitle || row.modelData.title || row.modelData.id
                    color: Theme.foreground
                    font.family: Theme.font
                    font.pointSize: Theme.popupFontSize
                    elide: Text.ElideRight
                }
            }
        }
    }
}
