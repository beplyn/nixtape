import QtQuick
import QtQuick.Shapes

// Concave corner: a square minus a quarter circle, so one surface flows into another
// (drawer into bar, bar into screen edge). Fills toward the top right; `mirror` flips
// it to the top left.
Shape {
    id: root

    property real size: 12
    property color color: "black"
    property bool mirror: false

    width: size
    height: size
    preferredRendererType: Shape.CurveRenderer
    transform: Scale {
        origin.x: root.width / 2
        xScale: root.mirror ? -1 : 1
    }

    ShapePath {
        fillColor: root.color
        strokeWidth: -1
        startX: 0
        startY: 0
        PathLine { x: root.size; y: 0 }
        PathLine { x: root.size; y: root.size }
        PathArc {
            x: 0
            y: 0
            radiusX: root.size
            radiusY: root.size
        }
    }
}
