import QtQuick

// U+0F12 cross close control (working name). Presentation and input only: each owning
// widget handles its own close/cleanup on closeRequested.
//
// Built on the stock ActionButton red recipe: accentColor: Colors.red turns
// on redActionFace, and every color/glow plane stays as that recipe defines
// it. The one override is the hover glyph, red instead of the stock white,
// because white washes out on the yellow hover fill. keyboardSelected
// inherits it through ActionButton's keyboardSelectedForegroundColor binding.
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

    // U+0F12 TIBETAN MARK RGYA GRAM SHAD + U+FE0E VARIATION SELECTOR-15
    // (text style). Kept as escapes so no editor strips the selector.
    label: "\u0F12\uFE0E"
    labelPixelSize: Math.round(width * 22 / 34)
    contentPadding: 4
    acceptedButtons: Qt.LeftButton
    Accessible.name: "Close"

    accentColor: Colors.red
    hoverForegroundColor: Colors.red

    // A close request is not authority to destroy records or kill processes.
    signal closeRequested()
    onLeftClicked: crossCloseButton.closeRequested()
}
