import QtQuick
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
    // Keep the actual glyph stable when a row switches between an icon
    // and text action. A native layer.effect creates an internal
    // ShaderEffectSource which Qt cannot safely drain with recycled rows.
    // A pure RGB-preserving safe blur is a sibling, not a second crisp face.
    SafeGaussianBlur{
        objectName:"networkConnectionSatelliteHash"
        anchors.fill:connectGlyph;z:-1;safeSource:connectMask
        transparentBorder:true
        requestedVisible:action.iconConnect&&action.visible&&action.inViewport&&!action.pressed
            &&GraphicsInfo.api!==GraphicsInfo.Software
        radius:action.actualPending?VisualLanguage.modeIconSelectedRadius:action.hovered?VisualLanguage.modeIconHoverRadius:VisualLanguage.modeIconIdleRadius
        samples:action.actualPending?VisualLanguage.modeIconSelectedSamples:action.hovered?VisualLanguage.modeIconHoverSamples:VisualLanguage.modeIconIdleSamples
        opacity:action.actualPending?VisualLanguage.modeIconSelectedOpacity:action.hovered?VisualLanguage.modeIconHoverOpacity:VisualLanguage.modeIconIdleOpacity
    }
    Loader {
        id:connectMask;objectName:"networkConnectionSatelliteMask";anchors.fill:connectGlyph;visible:false
        sourceComponent:NetworkSatelliteIcon{
            glyphSize:12;coreGlyphSize:14;slotSize:20;reserveStrongTier:true
            stateName:ReadPolicy.signalTier(action.signalStrength)
            mutedObservation:action.mutedObservation
            opacity:connectGlyph.item?.waitPulse??1
            overrideInk:true;foregroundOverride:action.satelliteGlow
        }
    }
    Loader{
        id:connectGlyph;anchors.centerIn:parent;visible:action.iconConnect
        sourceComponent:NetworkSatelliteIcon{
            objectName:action.satelliteObjectName
            whiteWaves:true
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
