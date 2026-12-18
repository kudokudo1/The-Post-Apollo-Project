import QtQuick
import QtQuick.Shapes

// The dark plastic cut, colored groove and lower reflection are painted
// separately. This has no input, layout, focus, or global theme behavior.
Shape {
    id: cut
    required property var material
    required property color ink
    property int lipWidth: 1
    property bool shallow: false
    property bool notchedOuterFacet: false
    property bool innerCornerFacets: false
    // Optional extra tier only at the ends of the existing diagonals.
    property bool deeperInnerCornerFacets: false
    readonly property real depth: Math.max(0, Math.min(shallow ? 2.5 : 5, (width-2)/2, (height-2)/2))
    readonly property real edge: 0.5
    readonly property real outerOverhang: -outer.x
    readonly property color seat: shallow
        ? Qt.alpha(material.recess, 0.56) : Qt.darker(material.recess, 2.35)
    readonly property color reflection: Qt.alpha(material.highlight, 0.44)

    // A separate housing reflection outside the colored cut, using the
    // screen pocket's housing palette and 0.44 reflection, not the rail ink.
    // Its two-pixel clearance stays within the existing search/button gap.
    Shape {
        id: outer
        objectName: "plasticInsetOuterFacet"
        x: -2; y: -2
        width: cut.width + 4; height: cut.height + 4
        z: 1  // Above the outside half of the dark groove stroke, never over the groove.
        readonly property color housingHighlight: Qt.colorEqual(cut.material.base, Colors.black)
            ? Colors.shelfPlastic.highlight : cut.material.highlight
        readonly property color highlight: Qt.alpha(housingHighlight, cut.notchedOuterFacet ? 0.58 : 0.44)
        // Stop the outer shoulder short at the corners, leaving a tiny
        // break without changing the inner engraving or control footprint.
        readonly property real notch: cut.notchedOuterFacet ? 2 : 0
        ShapePath {
            strokeWidth: -1
            startX: outer.notch; startY: 0
            fillGradient: LinearGradient {
                x1: 0; y1: 0; x2: 0; y2: 2
                GradientStop { position: 0; color: "transparent" }
                GradientStop { position: 1; color: outer.highlight }
            }
            PathLine { x: outer.width-outer.notch; y: 0 }
            PathLine { x: outer.width-2; y: 2 }
            PathLine { x: 2; y: 2 }
            PathLine { x: outer.notch; y: 0 }
        }
        ShapePath {
            strokeWidth: -1
            startX: outer.width; startY: outer.notch
            fillGradient: LinearGradient {
                x1: outer.width; y1: 0; x2: outer.width-2; y2: 0
                GradientStop { position: 0; color: "transparent" }
                GradientStop { position: 1; color: outer.highlight }
            }
            PathLine { x: outer.width; y: outer.height-outer.notch }
            PathLine { x: outer.width-2; y: outer.height-2 }
            PathLine { x: outer.width-2; y: 2 }
            PathLine { x: outer.width; y: outer.notch }
        }
        ShapePath {
            strokeWidth: -1
            startX: outer.width-outer.notch; startY: outer.height
            fillGradient: LinearGradient {
                x1: 0; y1: outer.height; x2: 0; y2: outer.height-2
                GradientStop { position: 0; color: "transparent" }
                GradientStop { position: 1; color: outer.highlight }
            }
            PathLine { x: outer.notch; y: outer.height }
            PathLine { x: 2; y: outer.height-2 }
            PathLine { x: outer.width-2; y: outer.height-2 }
            PathLine { x: outer.width-outer.notch; y: outer.height }
        }
        ShapePath {
            strokeWidth: -1
            startX: 0; startY: outer.height-outer.notch
            fillGradient: LinearGradient {
                x1: 0; y1: 0; x2: 2; y2: 0
                GradientStop { position: 0; color: "transparent" }
                GradientStop { position: 1; color: outer.highlight }
            }
            PathLine { x: 0; y: outer.notch }
            PathLine { x: 2; y: 2 }
            PathLine { x: 2; y: outer.height-2 }
            PathLine { x: 0; y: outer.height-outer.notch }
        }
    }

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

    // Per-corner reflections inside the miter, separate from the outside
    // shoulder and the colored lip. The optional extra step stays at the
    // four corners; it does not move the full-length cut or track floor.
    Loader {
        anchors.fill: parent
        active: cut.innerCornerFacets && cut.depth > 1.5
        z: 0.5
        sourceComponent: Shape {
            id: innerFacets
            objectName: "plasticInsetInnerCornerFacets"
            readonly property real start: 1.5
            readonly property real baseEnd: Math.floor(cut.depth - 0.5) + 0.5
            readonly property real end: cut.deeperInnerCornerFacets
                ? Math.max(baseEnd, Math.min(baseEnd + 1, (Math.min(width, height) - 1) / 2))
                : baseEnd
            readonly property color reflection: Qt.alpha(cut.material.highlight, 0.54)
            ShapePath {
                fillColor: "transparent"
                strokeColor: innerFacets.reflection
                strokeWidth: 0.75
                startX: innerFacets.start; startY: innerFacets.start
                PathLine { x: innerFacets.end; y: innerFacets.end }
            }
            ShapePath {
                fillColor: "transparent"
                strokeColor: innerFacets.reflection
                strokeWidth: 0.75
                startX: innerFacets.width - innerFacets.start; startY: innerFacets.start
                PathLine { x: innerFacets.width - innerFacets.end; y: innerFacets.end }
            }
            ShapePath {
                fillColor: "transparent"
                strokeColor: innerFacets.reflection
                strokeWidth: 0.75
                startX: innerFacets.start; startY: innerFacets.height - innerFacets.start
                PathLine { x: innerFacets.end; y: innerFacets.height - innerFacets.end }
            }
            ShapePath {
                fillColor: "transparent"
                strokeColor: innerFacets.reflection
                strokeWidth: 0.75
                startX: innerFacets.width - innerFacets.start; startY: innerFacets.height - innerFacets.start
                PathLine { x: innerFacets.width - innerFacets.end; y: innerFacets.height - innerFacets.end }
            }
        }
    }
}
