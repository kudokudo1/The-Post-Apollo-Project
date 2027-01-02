import QtQuick
import QtQuick.Controls as Controls

// Affirmative, non-destructive confirmation only. The caller owns the
// action and guard exactly as with ModeButton; no new click handler.
ModeButton {
    id: button
    labelText: "OK"
    property string confirmationCaption: labelText
    idlePrimaryColor: Colors.white
    hoverPrimaryColor: Colors.orange
    selectedPrimaryColor: Colors.green
    customArtwork: true
    primaryGlowEnabled: false
    labelGlowEnabled: false
    Accessible.role: Accessible.Button
    Accessible.name: confirmationCaption
    Accessible.onPressAction: if (button.enabled && button.interactive) button.triggered()
    Controls.ToolTip.visible: hovered && !pressed && visible && enabled && interactive
    Controls.ToolTip.text: button.confirmationCaption
    Controls.ToolTip.delay: 500
    ConfirmationActionContent {
        anchors.fill: parent
        caption: button.labelText
        captionPixelSize: button.labelFontSize
        ink: button.primaryColor
        glowInk: button.hovered && !button.selected ? Colors.orange : Colors.omnitrix
        available: button.enabled && button.interactive
        glowEnabled: available && !button.pressed
        hovered: button.hovered
        selected: button.selected
        pressed: button.pressed
    }
}
