import QtQuick
import Qt5Compat.GraphicalEffects

// The mixed-color HASH recipe from TimeHashText, sampling only the original
// colored glyph. A blurred RGB mask is NOT a second crisp foreground.
GaussianBlur {
    id: glow
    property Item safeSource: null
    property bool requestedVisible: true
    property real stateOpacity: 1
    readonly property bool sourceAttached: requestedVisible && safeSource !== null
        && safeSource.Window.window !== null && safeSource.visible
    source: sourceAttached ? safeSource : null
    visible: sourceAttached && stateOpacity > 0
    radius: VisualLanguage.textHashRadius
    samples: VisualLanguage.textHashSamples
    opacity: VisualLanguage.textHashOpacity * Math.max(0, Math.min(1, stateOpacity))
    transparentBorder: true
    cached: false
}
