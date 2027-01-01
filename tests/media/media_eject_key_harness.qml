import QtQuick
import QtQuick.Window
import "../../components" as C
Window {
    id:root
    width:200;height:120;visible:true;color:"#16051F"
    property bool admitted:false
    property bool retainLight:false
    property bool warning:false
    property int actions:0
    property var finish:C.Colors.forestPlastic("post-apollo-black")
    // Existing PX-5 browser Eject recipe before extraction. This baseline is
    // only a native pixel witness, not a second production implementation.
    C.ActionButton {
        id:prior;objectName:"priorEject";x:14;y:13;width:62;height:62
        available:root.admitted
        keepVerifiedMoldedGlow:root.retainLight
        hoverWhenUnavailable:keepVerifiedMoldedGlow
        readonly property bool lit:available||keepVerifiedMoldedGlow
        readonly property bool restartWarning:root.warning
        idleFillColor:root.finish.base
        idleBorderColor:root.finish.edge
        raisedUnavailableMoldedCap:true
        moldedInkStates:true
        plasticMaterial:root.finish
        showLabel:false
        moldedStateGlowUsesConfiguredColors:true
        idleContentGlowColor:C.Colors.red
        hoverContentGlowColor:C.Colors.red
        pressedContentGlowColor:C.Colors.red
        selectedContentGlowColor:C.Colors.red
        keyboardSelectedContentGlowColor:C.Colors.red
        hoverBorderColor:C.Colors.red
        pressedBorderColor:C.Colors.red
        contentGlowIdleOpacity:lit?(restartWarning?.74:.50):0
        contentGlowHoverOpacity:restartWarning?.83:.64
        C.MediaTransportGlyph {
            anchors.centerIn:parent
            width:Math.max(0,Math.min(prior.artworkFaceWidth,prior.artworkFaceHeight)-3)
            height:width;symbol:"eject"
            ink:prior.lit&&!prior.pressed?C.Colors.white:C.Colors.black
            engravedCut:root.finish.recess
            engravedLip:Qt.alpha(root.finish.highlight,.45)
        }
    }
    C.MediaEjectButton {
        objectName:"sharedEject";x:94;y:13;width:62;height:62
        ejectMaterial:root.finish;available:root.admitted
        keepVerifiedMoldedGlow:root.retainLight
        hoverWhenUnavailable:keepVerifiedMoldedGlow
        restartWarning:root.warning
        onTriggered:root.actions++
    }
}
