import QtQuick
import QtQuick.Layouts
import qs.services

// Dashboard tile: soft rounded box, optional small-caps title.
Rectangle {
    id: root

    property string title: ""
    property string titleIcon: ""
    property int padding: Theme.padMd
    property alias spacing: column.spacing
    default property alias content: column.data

    implicitWidth: column.implicitWidth + padding * 2
    implicitHeight: column.implicitHeight + padding * 2
    radius: Theme.innerRadius + 4
    color: Theme.alpha(Theme.surface, 0.38)
    border.width: Theme.borderWidth
    border.color: Theme.alpha(Theme.surface, 0.6)

    ColumnLayout {
        id: column
        anchors.fill: parent
        anchors.margins: root.padding
        spacing: Theme.gapSm

        Text {
            visible: root.title !== ""
            text: (root.titleIcon !== "" ? root.titleIcon + "  " : "") + root.title.toUpperCase()
            color: Theme.muted
            font.family: Theme.font
            font.pointSize: Theme.popupFontSize - 2
            font.letterSpacing: 2
            font.bold: true
        }
    }
}
