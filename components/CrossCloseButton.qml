import QtQuick
import "DaggerGlyph.js" as DaggerGlyph

// U+0F12 cross close control (working name). Presentation and input only: each owning
// widget handles its own close/cleanup on closeRequested.
//
// Built on the stock ActionButton red recipe: accentColor: Colors.red turns
// on redActionFace, and every other color/glow plane and every opacity stays
// as that recipe defines it. Two override groups only:
//  - hover glyph: red instead of the stock white, which washes out on the
//    yellow hover fill. keyboardSelected inherits it through ActionButton's
//    keyboardSelectedForegroundColor binding.
//  - press colors: a non-destructive magenta press, black glyph, and
//    separate red glow. Close is NOT destructive.
//
// Contract copied from CloseButton (sizing, gaps, label metrics, input,
// signal). Its color/glow overrides are deliberately NOT copied.
ActionButton {
    id: crossCloseButton
    documentSelectionRole:"exclude"

    // 17:16 frame. Scaling width preserves the exact shape.
    implicitWidth: 34
    implicitHeight: 32
    width: implicitWidth
    height: width * 16 / 17

    // Placement guidelines belong to the parent, not the hit target.
    readonly property int recommendedLeftGap: 7
    readonly property int recommendedRightInset: 10
    readonly property int recommendedVerticalClearance: 12

    // ROLLBACK: DaggerGlyph.js is the ONLY place the close glyph is defined.
    // Every migrated close control uses this component with no per-caller
    // glyph override, so changing the shared glyph to "\u00D7" reverts every
    // close button to the multiplication-sign glyph (the optical offset below
    // follows the glyph and drops to 0). Size and press colors stay; for the
    // full old CloseButton look, revert the migration commit instead.
    // U+0F12 TIBETAN MARK RGYA GRAM SHAD + U+FE0E VARIATION SELECTOR-15
    // (text style). Kept as escapes so no editor strips the selector.
    label: DaggerGlyph.cross
    labelPixelSize: Math.round(width * 20 / 34)
    contentPadding: 4
    // Optical centering: the label is centered on its line box, not on the
    // glyph's ink. The Jomolhari fallback's ink sits low and its rasterized
    // height steps unevenly with pixel size, so neither one scale factor
    // nor TextMetrics (it measures GohuFont, which lacks U+0F12) centres it.
    // Offsets below were measured offscreen per label pixel size at every
    // caller width (24-30, 34, 26x26): ink centre within 0.5px, at least
    // 1px clear of the border. Other sizes fall back to the 34px scale.
    // Applies only while the label is the cross glyph (one-line rollback).
    // Tuned to the Jomolhari fallback only; see issue #3322.
    readonly property var crossInkOffsetByPixelSize:
        ({ 14: -1, 15: -1, 16: -3, 17: -3, 18: -2, 20: -2 })
    labelCenterOffsetY: label.charCodeAt(0) !== 0x0F12 ? 0
        : crossInkOffsetByPixelSize[labelPixelSize] !== undefined
          ? crossInkOffsetByPixelSize[labelPixelSize]
          : -Math.round(width * 2 / 34)
    acceptedButtons: Qt.LeftButton
    Accessible.name: "Close"

    // Managed headers can use a regular ActionButton palette orbit with
    // red as the semantic accent, without the legacy red-face press recipe.
    property bool useStandardActionFace: false
    accentColor: Colors.red
    redDismissPress: true
    redActionFace: !useStandardActionFace && !normalFace && Qt.colorEqual(accentColor, Colors.red)
    idleForegroundColor: useStandardActionFace || redActionFace ? Colors.white : accentColor
    hoverForegroundColor: Colors.red
    keyboardSelectedForegroundColor: useStandardActionFace ? Colors.white : hoverForegroundColor
    pressedForegroundColor: Colors.black
    selectedForegroundColor: useStandardActionFace ? Colors.white : redActionFace ? Colors.red : Colors.magenta

    // The sampled artwork is the cross itself. Keep its red light on the
    // glyph; only keyboard focus retains the normal outer focus indicator.
    perimeterGlowEnabled: false
    softGlowEnabled: false
    wideGlowEnabled: false
    contentGlowBehindInk: true
    contentGlowRadius: VisualLanguage.textHashRadius
    contentGlowSamples: VisualLanguage.textHashSamples
    contentGlowIdleOpacity: VisualLanguage.textHashOpacity
    contentGlowHoverOpacity: VisualLanguage.textHashOpacity
    idleContentGlowColor: Colors.red
    hoverContentGlowColor: Colors.red
    selectedContentGlowColor: Colors.red
    keyboardSelectedContentGlowColor: Colors.red

    pressedFillColor: Colors.magenta
    pressedBorderColor: useStandardActionFace ? Colors.magenta : Colors.black
    pressedContentGlowColor: Colors.red
    pressedSoftGlowColor: Colors.red
    pressedWideGlowColor: Colors.red

    moldedSeamPalette: "close"
    moldedSeamStrength: crossCloseButton.available ? (crossCloseButton.hovered || crossCloseButton.pressed ? 1.5 : 1) : .35
    PrismBorderGlow {
        visible: !crossCloseButton.moldedSeamIllumination
        parent: crossCloseButton
        anchors.fill: parent
        objectName: "closePrismRim"
        solidMode: true; solidColor: Colors.red; compact: true
        strength: crossCloseButton.moldedSeamStrength
        z: 2
    }

    // A close request is not authority to destroy records or kill processes.
    signal closeRequested()
    onLeftClicked: crossCloseButton.closeRequested()
}
