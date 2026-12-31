import QtQuick
import "../components"

// Cancellation remains owned by the actual editor/dialog. Use the shared
// ordinary red ActionButton face, hash/rim and non-destructive dismiss press;
// do not approximate that recipe with ModeButton colors or another shader.
ActionButton {
    id:cancel
    property bool cancelActive:true
    accentColor:cancelActive?Colors.red:Colors.cyan
    redDismissPress:cancelActive
    acceptedButtons:Qt.LeftButton
    label:"CANCEL"
    labelPixelSize:11
    contentPadding:2
    keyboardActivationSignal:"triggered"
}
