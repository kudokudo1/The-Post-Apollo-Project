import QtQuick
import Qt5Compat.GraphicalEffects
import "../components"

// Recoverable NetworkManager quarantine, distinct from permanent Burn.
// Use the actual dock Trash glyph and plain Text fallback, not a Gohu
// label that can lose the text-presentation recycle symbol.
ActionButton {
    id: control
    label:"Trash";showLabel:false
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

    contentGlowEnabled:false
    contentGlowSource:null
    TrashRecycleGlyph {
        id: glyph
        objectName:"networkTrashRecycleGlyph"
        anchors.centerIn:parent
        font.pixelSize:Math.max(1,Math.round(Math.min(control.width,control.height)*35/50))
        color:control.foregroundColor
        layer.enabled:visible&&Window.window!==null&&GraphicsInfo.api!==GraphicsInfo.Software
        layer.effect:DropShadow {
            horizontalOffset:0;verticalOffset:0;transparentBorder:true
            radius:control.contentGlowRadius;samples:control.contentGlowSamples
            color:Qt.rgba(control.contentGlowColor.r,control.contentGlowColor.g,control.contentGlowColor.b,control.contentGlowColor.a*control.effectiveContentGlowOpacity)
        }
    }
}
