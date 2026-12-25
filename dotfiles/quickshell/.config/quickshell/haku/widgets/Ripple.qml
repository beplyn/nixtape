import QtQuick
import Quickshell.Widgets
import qs.services

// A ring of light from the press point, clipped to the button. Fill the button and call
// burst(x, y) on press (no point: the middle, as hinted clicks have none).
ClippingRectangle {
    id: root

    property color tint: Theme.accent

    anchors.fill: parent
    color: "transparent"

    function burst(x, y) {
        const cx = x ?? width / 2
        const cy = y ?? height / 2
        // far enough to reach the farthest corner
        const reach = Math.hypot(Math.max(cx, width - cx), Math.max(cy, height - cy))
        wave.createObject(root, { cx: cx, cy: cy, reach: reach })
    }

    Component {
        id: wave
        Rectangle {
            id: w
            property real cx
            property real cy
            property real reach
            property real t: 0
            x: cx - width / 2
            y: cy - height / 2
            width: reach * 2 * t
            height: width
            radius: width / 2
            color: Theme.alpha(root.tint, 0.22 * (1 - t))
            NumberAnimation on t {
                from: 0
                to: 1
                duration: Theme.slow
                easing.type: Easing.OutCubic
                onFinished: w.destroy()
            }
        }
    }
}
