import QtQuick
import "../components"

// Sidecar interaction lighting, independent of any semantic/status color.
// The thumbstick's cyan rest is only an accent, not a cap-face repaint.
QtObject {
    property bool available: false
    property bool hovered: false
    property bool held: false
    property color hoverInk: Colors.yellow
    readonly property bool engaged: available && (hovered || held)
    readonly property color ink: !available ? "transparent"
        : held ? Colors.magenta : hovered ? hoverInk : Colors.cyan
    readonly property real washOpacity: !available ? 0 : engaged ? .26 : .18
    function rim(neutral, idleStrength = .28) {
        return !available ? neutral : engaged ? ink : Qt.tint(neutral, Qt.alpha(ink, idleStrength));
    }
}
