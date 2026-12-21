import QtQuick

// Common engraving treatment. Callers own the words and physical slot.
ShelfEngravedText {
    required property bool lit
    outerStrength: lit ? 0.74 : 0.38
    clip: !lit
    sharpDeepCut: true
}
