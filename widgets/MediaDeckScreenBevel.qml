import QtQuick
import QtQuick.Shapes

// The PX-5 screen pocket's existing directional, recessed wall paint.
// Reused at the keyboard screen's existing aperture; no input or geometry.
Shape {
    id: bevel
    required property var housingPalette
    property bool balancedSidewalls: false
    property var sceneLight: null
    property real inner: 5
    property real bottomInner: inner
    readonly property color shadow: Qt.darker(housingPalette.recess, 2.35)
    readonly property color plasticHighlight: housingPalette.highlight
    readonly property color reflection: Qt.rgba(plasticHighlight.r,
        plasticHighlight.g, plasticHighlight.b, 0.44)
    readonly property color sideReflection: Qt.alpha(reflection, 0.135)
    // The inset lighting lives on the wall polygons, not on the glass.
    ShapePath {
        strokeWidth: -1
        startX: 0; startY: 0
        fillGradient: LinearGradient {
            x1: 0; x2: 0; y1: 0; y2: bevel.inner
            GradientStop { position: 0; color: bevel.shadow }
            GradientStop { position: 0.14; color: bevel.shadow }
            GradientStop { position: 1; color: "transparent" }
        }
        PathLine { x: bevel.width; y: 0 }
        PathLine { x: bevel.width - bevel.inner; y: bevel.inner }
        PathLine { x: bevel.inner; y: bevel.inner }
    }
    ShapePath {
        strokeWidth: -1
        startX: 0; startY: 0
        fillGradient: LinearGradient {
            x1: 0; x2: bevel.inner; y1: 0; y2: 0
            GradientStop { position: 0; color: bevel.balancedSidewalls ? bevel.sideReflection : bevel.shadow }
            GradientStop { position: bevel.balancedSidewalls ? 0.13 : 0.12; color: bevel.shadow }
            GradientStop { position: 1; color: "transparent" }
        }
        PathLine { x: bevel.inner; y: bevel.inner }
        PathLine { x: bevel.inner; y: bevel.height - bevel.bottomInner }
        PathLine { x: 0; y: bevel.height }
    }
    ShapePath {
        strokeWidth: -1
        startX: bevel.width; startY: 0
        fillGradient: LinearGradient {
            x1: bevel.width; x2: bevel.width - bevel.inner; y1: 0; y2: 0
            GradientStop { position: 0; color: bevel.balancedSidewalls ? bevel.sideReflection : Qt.alpha(bevel.reflection, 0.27) }
            GradientStop { position: 0.13; color: bevel.shadow }
            GradientStop { position: 1; color: "transparent" }
        }
        PathLine { x: bevel.width; y: bevel.height }
        PathLine { x: bevel.width - bevel.inner; y: bevel.height - bevel.bottomInner }
        PathLine { x: bevel.width - bevel.inner; y: bevel.inner }
    }
    ShapePath {
        strokeWidth: -1
        startX: 0; startY: bevel.height
        fillGradient: LinearGradient {
            x1: 0; x2: 0; y1: bevel.height; y2: bevel.height - bevel.bottomInner
            GradientStop { position: 0; color: bevel.sceneLight
                ? Qt.tint(bevel.reflection, Qt.alpha(bevel.sceneLight.ink, 0.27)) : bevel.reflection }
            GradientStop { position: 0.13; color: bevel.shadow }
            GradientStop { position: 1; color: "transparent" }
        }
        PathLine { x: bevel.inner; y: bevel.height - bevel.bottomInner }
        PathLine { x: bevel.width - bevel.inner; y: bevel.height - bevel.bottomInner }
        PathLine { x: bevel.width; y: bevel.height }
    }
}
