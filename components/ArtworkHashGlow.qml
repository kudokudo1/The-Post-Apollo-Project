import QtQuick

// The mixed-color HASH recipe from TimeHashText, sampling only the original
// colored glyph. A blurred RGB mask is NOT a second crisp foreground.
SafeGaussianBlur {
    id: glow
    property real stateOpacity: 1
    visible: sourceAttached && safeSource.visible && stateOpacity > 0
    radius: VisualLanguage.textHashRadius
    samples: VisualLanguage.textHashSamples
    opacity: VisualLanguage.textHashOpacity * Math.max(0, Math.min(1, stateOpacity))
    transparentBorder: true
    cached: false
}
