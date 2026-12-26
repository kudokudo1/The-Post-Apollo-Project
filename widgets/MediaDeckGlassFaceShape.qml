import QtQuick
import QtQuick.Shapes

// The chamfer belongs to the painted glass, not the screen's item or input.
// A shared polygon is used by the tint, reflections and emissive source.
Shape {
    id: face
    property real topCut: 0
    property real bottomCut: 0
    readonly property real clippedTop: Math.max(0, Math.min(topCut, width / 2, height / 2))
    readonly property real clippedBottom: Math.max(0, Math.min(bottomCut, width / 2, height / 2))
    property alias fillGradient: paint.fillGradient
    property alias fillColor: paint.fillColor
    ShapePath {
        id: paint
        strokeWidth: -1
        // Qt can omit a transparent gradient path when embedded in a
        // composed scene. A nontransparent base keeps the gradient visible;
        // explicit solid/transparent backing consumers still override it.
        fillColor: "white"
        startX: face.clippedTop; startY: 0
        PathLine { x: face.width - face.clippedTop; y: 0 }
        PathLine { x: face.width; y: face.clippedTop }
        PathLine { x: face.width; y: face.height - face.clippedBottom }
        PathLine { x: face.width - face.clippedBottom; y: face.height }
        PathLine { x: face.clippedBottom; y: face.height }
        PathLine { x: 0; y: face.height - face.clippedBottom }
        PathLine { x: 0; y: face.clippedTop }
        PathLine { x: face.clippedTop; y: 0 }
    }
}
