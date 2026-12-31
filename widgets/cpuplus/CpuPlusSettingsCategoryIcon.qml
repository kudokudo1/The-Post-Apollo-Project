import QtQuick
import QtQuick.Shapes
import "../../components"

// Settings glyphs use geometry, not font fallback or sampled texture effects.
// The fixed 24-unit artboard scales down on narrow buttons without changing
// the hit target or the category model.
Item {
    id: root
    property string category: ""
    property color ink: Colors.cyan
    readonly property var paths: ({
        LOCATION: "M12 22 L5 13 A8 8 0 1 1 19 13 Z M12 7 A3 3 0 1 0 12 13 A3 3 0 1 0 12 7",
        TIME: "M12 2 A10 10 0 1 0 12 22 A10 10 0 1 0 12 2 M12 5 V12 L17 15",
        CONNECTIONS: "M10 14 L14 10 M8 16 L6 18 A4 4 0 0 1 0 12 L6 6 A4 4 0 0 1 12 6 M16 8 L18 6 A4 4 0 0 1 24 12 L18 18 A4 4 0 0 1 12 18",
        KEYBOARD: "M2 5 H22 V19 H2 Z M5 9 H7 M9 9 H11 M13 9 H15 M17 9 H19 M5 12 H7 M9 12 H11 M13 12 H15 M17 12 H19 M7 16 H17",
        MOUSE: "M12 2 C6 2 5 6 5 10 V15 A7 7 0 0 0 19 15 V10 C19 6 18 2 12 2 Z M5 10 H19 M12 2 V10",
        ACCESSIBILITY: "M12 2 A2 2 0 1 0 12 6 A2 2 0 1 0 12 2 M4 8 L12 10 L20 8 M12 10 V15 M12 15 L7 22 M12 15 L17 22",
        LIGHTING: "M12 2 L14 9 L22 12 L14 14 L12 22 L10 14 L2 12 L10 9 Z",
        AUDIO: "M3 10 V13 H7 L13 18 V5 L7 10 Z M16 8 Q21 12 16 16 M19 5 Q27 12 19 19",
        SCREENS: "M2 4 H22 V17 H2 Z M12 17 V21 M7 21 H17",
        TABLET: "M3 4 H21 V20 H3 Z M7 8 H17 V16 H7 Z M4 10 V14"
    })
    implicitWidth: 24
    implicitHeight: 24

    Shape {
        anchors.centerIn: parent
        width: 24
        height: 24
        scale: Math.max(0, Math.min(1, (root.width - 4) / 24, (root.height - 4) / 24))
        ShapePath {
            strokeColor: root.ink
            strokeWidth: 1.7
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: root.paths[root.category] || root.paths.LIGHTING }
        }
    }
}
