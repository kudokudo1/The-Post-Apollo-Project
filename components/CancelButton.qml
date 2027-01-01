import QtQuick
import QtQuick.Controls as Controls

// A universal non-destructive abort action. The caller retains its actual
// transaction and lifecycle; the Hi-Fi transport's exact Stop artwork is
// sampled without creating a media transport or inventing a new glyph.
ActionButton {
    id: button
    property bool cancelActive: true
    accentColor: cancelActive ? Colors.red : Colors.cyan
    redDismissPress: cancelActive
    acceptedButtons: Qt.LeftButton
    label: "CANCEL"
    labelPixelSize: 11
    contentPadding: 2
    keyboardActivationSignal: "triggered"
    showLabel: !cancelActive
    Accessible.name: label.toUpperCase() === "X" ? "Cancel" : label
    Controls.ToolTip.visible: cancelActive && hovered && visible
    Controls.ToolTip.text: Accessible.name
    Controls.ToolTip.delay: 500

    readonly property bool captioned: cancelActive && artwork.captioned
    // The generic DropShadow includes its crisp source. Never feed a
    // visible Cancel glyph into that cross-layer sampler. The local
    // blur-only artwork hash below follows every geometry change.
    contentGlowSource: cancelActive ? null : labelItem
    contentGlowBehindInk: true
    contentGlowRadius: VisualLanguage.textHashRadius
    contentGlowSamples: VisualLanguage.textHashSamples
    contentGlowIdleOpacity: VisualLanguage.textHashOpacity
    contentGlowHoverOpacity: VisualLanguage.textHashOpacity
    wideGlowEnabled: false
    CancelActionContent {
        id: artwork
        anchors.fill:parent
        visible:button.cancelActive
        caption:button.label
        captionPixelSize:button.labelPixelSize
        ink:button.foregroundColor
        glowEnabled:button.available && button.contentGlowEnabled && !button.pressed
    }
}
