import QtQuick
import "../components"

// Recoverable NetworkManager quarantine, distinct from permanent Burn.
// No secret material enters this presentation; it routes exact receipts.
ActionButton {
    id: control
    label:"♻︎";labelPixelSize:18
    accentColor:Colors.green
    idleForegroundColor:Colors.white
    hoverForegroundColor:Colors.white
    keyboardSelectedForegroundColor:Colors.white
    idleContentGlowColor:Colors.omnitrix
    hoverContentGlowColor:Colors.omnitrix
    washSafePerimeter:true
    perimeterGlowEnabled:true
    wideGlowEnabled:false
    acceptedButtons:Qt.LeftButton
    Accessible.name:"Move saved network profile to recoverable Trash"
}
