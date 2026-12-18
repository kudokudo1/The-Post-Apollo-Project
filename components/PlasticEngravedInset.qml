import QtQuick
import QtQuick.Shapes

// The dark plastic cut, colored groove and lower reflection are painted
// separately. This has no input, layout, focus, or global theme behavior.
Shape {
    id: cut
    required property var material
    required property color ink
    property int lipWidth: 1
    readonly property real depth: Math.max(0, Math.min(5, (width-2)/2, (height-2)/2))
    readonly property real edge: 0.5
    readonly property color seat: Qt.darker(material.recess, 2.35)
    readonly property color reflection: Qt.alpha(material.highlight, 0.44)

    ShapePath {
        strokeWidth: -1
        startX: cut.edge; startY: cut.edge
        fillGradient: LinearGradient {
            x1: cut.edge; y1: cut.edge; x2: cut.edge; y2: cut.depth
            GradientStop { position: 0; color: cut.seat }
            GradientStop { position: 0.35; color: cut.seat }
            GradientStop { position: 1; color: Qt.alpha(cut.seat, 0.22) }
        }
        PathLine { x: cut.width-cut.edge; y: cut.edge }
        PathLine { x: cut.width-cut.depth; y: cut.depth }
        PathLine { x: cut.depth; y: cut.depth }
        PathLine { x: cut.edge; y: cut.edge }
    }
    ShapePath {
        strokeWidth: -1
        startX: cut.edge; startY: cut.edge
        fillGradient: LinearGradient {
            x1: cut.edge; y1: cut.edge; x2: cut.depth; y2: cut.edge
            GradientStop { position: 0; color: cut.seat }
            GradientStop { position: 0.35; color: cut.seat }
            GradientStop { position: 1; color: Qt.alpha(cut.seat, 0.22) }
        }
        PathLine { x: cut.edge; y: cut.height-cut.edge }
        PathLine { x: cut.depth; y: cut.height-cut.depth }
        PathLine { x: cut.depth; y: cut.depth }
        PathLine { x: cut.edge; y: cut.edge }
    }
    ShapePath {
        strokeWidth: -1
        startX: cut.edge; startY: cut.height-cut.edge
        fillGradient: LinearGradient {
            x1: cut.edge; y1: cut.height-cut.edge; x2: cut.edge; y2: cut.height-cut.depth
            GradientStop { position: 0; color: cut.reflection }
            GradientStop { position: 0.35; color: cut.seat }
            GradientStop { position: 1; color: Qt.alpha(cut.seat, 0.22) }
        }
        PathLine { x: cut.width-cut.edge; y: cut.height-cut.edge }
        PathLine { x: cut.width-cut.depth; y: cut.height-cut.depth }
        PathLine { x: cut.depth; y: cut.height-cut.depth }
        PathLine { x: cut.edge; y: cut.height-cut.edge }
    }
    ShapePath {
        strokeWidth: -1
        startX: cut.width-cut.edge; startY: cut.edge
        fillGradient: LinearGradient {
            x1: cut.width-cut.edge; y1: cut.edge; x2: cut.width-cut.depth; y2: cut.edge
            GradientStop { position: 0; color: Qt.alpha(cut.reflection, 0.52) }
            GradientStop { position: 0.35; color: cut.seat }
            GradientStop { position: 1; color: Qt.alpha(cut.seat, 0.22) }
        }
        PathLine { x: cut.width-cut.edge; y: cut.height-cut.edge }
        PathLine { x: cut.width-cut.depth; y: cut.height-cut.depth }
        PathLine { x: cut.width-cut.depth; y: cut.depth }
        PathLine { x: cut.width-cut.edge; y: cut.edge }
    }
    // A thin colored engraving sits in the dark mouth of the cut. Use
    // directional strength rather than a bright, uniform border.
    ShapePath {
        strokeWidth: cut.lipWidth + 1
        strokeColor: cut.seat
        fillColor: "transparent"
        joinStyle: ShapePath.MiterJoin
        startX: cut.edge; startY: cut.height-cut.edge
        PathLine { x: cut.edge; y: cut.edge }
        PathLine { x: cut.width-cut.edge; y: cut.edge }
        PathLine { x: cut.width-cut.edge; y: cut.height-cut.edge }
        PathLine { x: cut.edge; y: cut.height-cut.edge }
    }
    ShapePath {
        strokeWidth: cut.lipWidth
        strokeColor: Qt.tint(cut.material.recess, Qt.alpha(cut.ink, 0.61))
        fillColor: "transparent"
        joinStyle: ShapePath.MiterJoin
        startX: cut.edge; startY: cut.height-1
        PathLine { x: cut.edge; y: cut.edge }
        PathLine { x: cut.width-cut.edge; y: cut.edge }
        PathLine { x: cut.width-cut.edge; y: 1 }
    }
    ShapePath {
        strokeWidth: cut.lipWidth
        strokeColor: Qt.tint(cut.material.recess, Qt.alpha(cut.ink, 0.83))
        fillColor: "transparent"
        joinStyle: ShapePath.MiterJoin
        startX: cut.edge; startY: cut.height-1
        PathLine { x: cut.edge; y: cut.height-cut.edge }
        PathLine { x: cut.width-cut.edge; y: cut.height-cut.edge }
        PathLine { x: cut.width-cut.edge; y: 1 }
    }
}
