import QtQuick
import "../components"

// Explicitly navigation-only catalog choice. Dedicated mode rails deliberately
// remain ordinary ModeButton instances and never enter the content cursor.
ModeButton {
    id: button
    property bool keyboardNavTarget:true
    property bool available:enabled
    property bool destructive:false
    property string keyboardActivationSignal:"modeTriggered"
    property bool contentKeyboardPrimary:false
    property bool contentKeyboardNavigationActive:false
    property var contentNavigator:null
    keyboardActive:activeFocus||contentKeyboardNavigationActive
    keyboardSelected:activeFocus||contentKeyboardPrimary
    hoveredFillColor:contentKeyboardPrimary?idleFillColor:Colors.yellow
    border.width:contentKeyboardPrimary?Math.max(1,borderThickness):(bordered||authoredBorder?borderThickness:0)
    onPointerMoved:if(contentNavigator)contentNavigator.followPointer(button)
}
