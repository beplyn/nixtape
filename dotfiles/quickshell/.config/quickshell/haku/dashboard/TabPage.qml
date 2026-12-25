import QtQuick
import QtQuick.Layouts
import qs.services

// A dashboard tab: fills the fixed page area beside the others, slides in when current,
// scrolls past the height.
Flickable {
    id: page

    property int index: 0
    property int current: 0
    default property alias content: inner.data

    width: parent ? parent.width : 0
    height: parent ? parent.height : 0
    x: (index - current) * (width + Theme.gapLg)
    opacity: index === current ? 1 : 0
    visible: opacity > 0
    Behavior on x {
        NumberAnimation { duration: Theme.slow; easing.type: Easing.OutCubic }
    }
    Behavior on opacity {
        NumberAnimation { duration: Theme.fast }
    }

    contentWidth: width
    contentHeight: inner.height
    interactive: contentHeight > height + 1
    boundsBehavior: Flickable.StopAtBounds
    clip: true

    ColumnLayout {
        id: inner
        width: page.width
        height: Math.max(implicitHeight, page.height)
        spacing: Theme.gapMd
    }
}
