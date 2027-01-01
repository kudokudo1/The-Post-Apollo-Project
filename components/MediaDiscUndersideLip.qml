import QtQuick
import QtQuick.Shapes

// The thin exposed edge below a portable disc's planar face. It paints only
// the lower rim, never the face aperture, and has no input or deck shadow.
Shape {
    id: lip
    property real depth: Math.max(1.25, Math.min(3,width * .019))
    property color edgeColor: "#342938"
    property real radiusRatio: .487
    property real rimStrokeWidth: 0
    property color rimStrokeColor: "transparent"
    readonly property real radius: width * radiusRatio
    readonly property real rimLeft: width / 2 - radius
    readonly property real rimRight: width / 2 + radius
    ShapePath {
        strokeColor: lip.rimStrokeColor
        strokeWidth: lip.rimStrokeWidth
        fillColor: lip.edgeColor
        startX: lip.rimRight; startY: lip.height / 2 + lip.depth
        PathArc {
            x: lip.rimLeft; y: lip.height / 2 + lip.depth
            radiusX: lip.radius; radiusY: lip.radius
            direction: PathArc.Clockwise
        }
        PathLine { x: lip.rimLeft; y: lip.height / 2 }
        PathArc {
            x: lip.rimRight; y: lip.height / 2
            radiusX: lip.radius; radiusY: lip.radius
            direction: PathArc.Counterclockwise
        }
        PathLine { x: lip.rimRight; y: lip.height / 2 + lip.depth }
    }
}
