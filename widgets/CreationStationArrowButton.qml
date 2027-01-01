import QtQuick
import "../components"

// Creation Station's directional edit/navigation controls share the Palette's
// approved dark face. Keep ResizeButton's actual glyph, optical alignment,
// input/keyboard contract and caller-owned accent; sample only the perimeter
// and keep the small glyph halo under its crisp ink, never over the face.
ResizeButton {
    washSafePerimeter: true
    wideGlowEnabled: false
    contentGlowBehindInk: true
    contentGlowRadius: 3
}
