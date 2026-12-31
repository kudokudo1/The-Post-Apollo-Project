import QtQuick
import Qt5Compat.GraphicalEffects

// Universal ordinary Lock/Unlock face. The semantic state belongs to the
// caller (history, artwork layer, settings, etc.). This component only
// renders the established Notification Hub key/padlock and requests a toggle.
ActionButton {
    id: control
    property bool locked:false
    property color lockAccent:Colors.cyan
    property color lockedAccent:Colors.magenta
    property color lockedInk:Colors.orange
    property int lockGlyphPixelSize:15
    signal lockRequested(bool requestedLocked)
    implicitWidth:24
    implicitHeight:28
    label:locked?"🔒︎":"🗝"
    showLabel:false
    selected:locked
    accentColor:lockAccent
    idleFillColor:Colors.dark
    hoverFillColor:Colors.yellow
    selectedFillColor:Colors.yellow
    pressedFillColor:Colors.magenta
    idleForegroundColor:lockAccent
    hoverForegroundColor:Colors.orange
    selectedForegroundColor:lockedInk
    pressedForegroundColor:locked?lockedInk:Colors.black
    idleBorderColor:lockAccent
    hoverBorderColor:Colors.orange
    selectedBorderColor:lockedInk
    pressedBorderColor:locked?lockedInk:Colors.magenta
    idleContentGlowColor:lockAccent
    hoverContentGlowColor:Colors.orange
    selectedContentGlowColor:hovered?Colors.orange:lockedAccent
    pressedContentGlowColor:Colors.magenta
    idleSoftGlowColor:lockAccent
    selectedSoftGlowColor:lockedInk
    contentGlowRadius:10
    contentGlowSamples:13
    contentGlowIdleOpacity:.55
    contentGlowHoverOpacity:.70
    contentGlowSelectedOpacity:hovered?.70:.55
    contentGlowPressedOpacity:.90
    softGlowIdleOpacity:.10
    softGlowHoverOpacity:.44
    softGlowSelectedOpacity:hovered?.44:.32
    softGlowPressedOpacity:.60
    washSafePerimeter:true
    perimeterGlowEnabled:true
    wideGlowEnabled:false
    contentGlowEnabled:false
    contentGlowSource:null
    acceptedButtons:Qt.LeftButton
    keyboardActivationSignal:"leftClicked"
    Accessible.name:locked?"Unlock":"Lock"
    Accessible.description:locked?"Editing locked":"Editing unlocked"
    onLeftClicked:if(available&&enabled)lockRequested(!locked)

    GohuText{
        id:glyph
        objectName:"universalLockGlyph"
        documentSelectionRole:"exclude"
        anchors.centerIn:parent
        text:control.label
        textFormat:Text.PlainText
        font.pixelSize:Math.max(1,Math.min(control.lockGlyphPixelSize,Math.floor(Math.min(control.width,control.height)*.75)))
        color:control.foregroundColor
        // One scene-local glyph/shadow, not a second separately rendered
        // sampled copy, and an unmodified source on the software renderer.
        layer.enabled:visible&&Window.window!==null&&GraphicsInfo.api!==GraphicsInfo.Software
        layer.effect:DropShadow{
            horizontalOffset:0;verticalOffset:0;transparentBorder:true
            radius:control.contentGlowRadius;samples:control.contentGlowSamples
            color:Qt.rgba(control.contentGlowColor.r,control.contentGlowColor.g,control.contentGlowColor.b,control.contentGlowColor.a*control.effectiveContentGlowOpacity)
        }
    }
}
