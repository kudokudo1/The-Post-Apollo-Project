import QtQuick

// Static widget lettering. Keep editable/selectable and body text on the
// original Text type. Short, visible captions may use the Clock's exact
// glow; large surfaces retain white punctuation without a sampled halo.
TimeHashText {
    id: caption
    property bool ownerGlowActive: true
    glowActive: ownerGlowActive && visible && text.length <= 160
        && width > 0 && height > 0 && width * height <= 24000
}
