import QtQuick
import Qt5Compat.GraphicalEffects
import QtQuick.Controls as Controls
import "../components"
import "../modules/NetworkReadPolicy.js" as ReadPolicy

// The existing dashboard connection glyph and single-source glow, shared by
// the exact saved profile gear. This control owns paint only, never authority.
ModeButton{
    id:action
    property bool iconConnect:true
    property bool disconnecting:false
    property bool enteringPassword:false
    property bool actualPending:false
    property bool inViewport:true
    property bool signalStale:false
    property var signalStrength:undefined
    property bool mutedObservation:signalPercent<0
    property string satelliteObjectName:"networkConnectionSatellite"
    readonly property int signalPercent:ReadPolicy.signalPercent(signalStrength)
    readonly property bool disconnectHovered:disconnecting&&hovered
    width:iconConnect?Math.max(30,(connectGlyph.item?.implicitWidth??64)+8):Math.min(96,parent.width*.36);height:28
    textOnly:true;bordered:true;labelFontSize:9
    customArtwork:iconConnect;primaryGlowEnabled:!iconConnect
    readonly property color signalInk:signalStale||signalPercent<0?Colors.white:Colors[ReadPolicy.signalInkName(signalStrength)]
    readonly property color satelliteGlow:disconnectHovered?Colors.red:!disconnecting&&actualPending?Colors.magenta:hovered?Colors.orange:signalInk
    idlePrimaryColor:enteringPassword?Colors.red:Colors.cyan
    hoverPrimaryColor:disconnectHovered||enteringPassword?Colors.red:!disconnecting&&actualPending?Colors.magenta:Colors.orange
    hoveredFillColor:enteringPassword?Colors.black:Colors.yellow
    pressedFillColor:enteringPassword?Colors.red:Colors.magenta
    perimeterGlowColor:disconnectHovered||enteringPassword?Colors.red:hoverPrimaryColor
    activeFocusOnTab:visible&&interactive
    Controls.ToolTip.visible:iconConnect&&hovered&&!pressed;Controls.ToolTip.delay:500;Controls.ToolTip.text:Accessible.name+" // "+Accessible.description
    Loader{
        id:connectGlyph;anchors.centerIn:parent;active:action.iconConnect
        // A single untranslated source-local layer, never a separate sampled copy.
        layer.enabled:active&&visible&&Window.window!==null&&GraphicsInfo.api!==GraphicsInfo.Software
        layer.effect:DropShadow{
            horizontalOffset:0;verticalOffset:0;transparentBorder:true
            radius:action.actualPending?VisualLanguage.modeIconSelectedRadius:action.hovered?VisualLanguage.modeIconHoverRadius:VisualLanguage.modeIconIdleRadius
            samples:action.actualPending?VisualLanguage.modeIconSelectedSamples:action.hovered?VisualLanguage.modeIconHoverSamples:VisualLanguage.modeIconIdleSamples
            color:Qt.rgba(action.satelliteGlow.r,action.satelliteGlow.g,action.satelliteGlow.b,action.pressed?VisualLanguage.modeIconPressedOpacity:action.actualPending?VisualLanguage.modeIconSelectedOpacity:action.hovered?VisualLanguage.modeIconHoverOpacity:VisualLanguage.modeIconIdleOpacity)
        }
        sourceComponent:NetworkSatelliteIcon{
            objectName:action.satelliteObjectName
            glyphSize:12;coreGlyphSize:14;slotSize:20;reserveStrongTier:true
            stateName:ReadPolicy.signalTier(action.signalStrength)
            mutedObservation:action.mutedObservation
            pendingPulse:action.inViewport&&action.visible&&!action.disconnecting&&action.actualPending&&!mutedObservation
            overrideInk:true;foregroundOverride:action.pressed?Colors.black:action.satelliteGlow
        }
    }
    Keys.onReturnPressed:if(interactive)triggered()
    Keys.onSpacePressed:if(interactive)triggered()
}
