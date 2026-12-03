import QtQuick

// U+0F12 cross close control (working name). Presentation and input only: each owning
// widget handles its own close/cleanup on closeRequested.
//
// Built on the stock ActionButton red recipe: accentColor: Colors.red turns
// on redActionFace, and every other color/glow plane and every opacity stays
// as that recipe defines it. Two override groups only:
//  - hover glyph: red instead of the stock white, which washes out on the
//    yellow hover fill. keyboardSelected inherits it through ActionButton's
//    keyboardSelectedForegroundColor binding.
//  - press colors: the stock recipe presses magenta (its non-destructive
//    default); red-button rules press red with a black border and red glows.
//    This matches the look only; Close is NOT destructive.
//
// Contract copied from CloseButton (sizing, gaps, label metrics, input,
// signal). Its color/glow overrides are deliberately NOT copied.
ActionButton {
    id: crossCloseButton

    // 17:16 frame. Scaling width preserves the exact shape.
    implicitWidth: 34
    implicitHeight: 32
    width: implicitWidth
    height: width * 16 / 17

    // Placement guidelines belong to the parent, not the hit target.
    readonly property int recommendedLeftGap: 7
    readonly property int recommendedRightInset: 10
    readonly property int recommendedVerticalClearance: 12

    // ROLLBACK: this label is the ONLY place the close glyph is defined.
    // Every migrated close control uses this component with no per-caller
    // glyph override, so changing this one line to "\u00D7" reverts every
    // close button to the multiplication-sign glyph (the optical offset below
    // follows the glyph and drops to 0). Size and press colors stay; for the
    // full old CloseButton look, revert the migration commit instead.
    // U+0F12 TIBETAN MARK RGYA GRAM SHAD + U+FE0E VARIATION SELECTOR-15
    // (text style). Kept as escapes so no editor strips the selector.
    label: "\u0F12\uFE0E"
    labelPixelSize: Math.round(width * 20 / 34)
    contentPadding: 4
    // Optical centering: the label is centered on Jomolhari's line box, not
    // on the glyph's ink, which sits low. With the 20/34 glyph, -2px at 34px
    // puts the ink centre on the frame centre (offscreen measurement).
    // Tuned to the Jomolhari fallback only; see issue #3322.
    labelCenterOffsetY:
        label.charCodeAt(0) === 0x0F12 ? -Math.round(width * 2 / 34) : 0
    acceptedButtons: Qt.LeftButton
    Accessible.name: "Close"

    accentColor: Colors.red
    hoverForegroundColor: Colors.red

    // Red-button press. Glyph stays the stock black; opacities stay stock.
    pressedFillColor: Colors.red
    pressedBorderColor: Colors.black
    pressedContentGlowColor: Colors.red
    pressedSoftGlowColor: Colors.red
    pressedWideGlowColor: Colors.red

    // A close request is not authority to destroy records or kill processes.
    signal closeRequested()
    onLeftClicked: crossCloseButton.closeRequested()
}
