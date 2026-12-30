import QtQuick
import "../components"

// Local projection of SwayPX master 6592ad5f animation_manager.c and
// desktop/transaction.c. The 250ms sample is the committed Post Apollo
// Sway config 2a6e0bf4, not a live compositor read or movement request.
// Example sample distances are local; easing, pop factor and CRT phases
// are the actual source constants.
Item {
    id:preview
    objectName:"creationStationFxMotionSpecimen"
    required property string style
    required property string eventId
    readonly property int durationMs:250
    readonly property real popFactor:.8
    readonly property real crtCollapseEnd:.8
    readonly property string resolvedStyle:style==="inherit"?"default":style
    property real progress:0
    property bool externalClock:false
    property bool externalRunning:false
    readonly property bool running:externalClock?externalRunning:motion.running
    function resetPreview(){motion.stop();progress=0;}
    onStyleChanged:if(!externalClock)resetPreview()
    onEventIdChanged:if(!externalClock)resetPreview()
    function ease(p){const q=1-Math.max(0,Math.min(1,p));return 1-q*q*q;}
    function replay(){resetPreview();motion.start();}
    NumberAnimation {
        id:motion;target:preview;property:"progress";from:0;to:1
        duration:preview.durationMs;easing.type:Easing.Linear
    }
    Item {
        id:field
        anchors.left:parent.left;anchors.right:preview.externalClock?parent.right:play.left;anchors.rightMargin:preview.externalClock?0:6
        anchors.top:parent.top;anchors.bottom:parent.bottom
        clip:true
        readonly property real span:Math.max(0,width-8)
        readonly property real fullW:Math.min(86,span*.64)
        readonly property real fullH:Math.min(31,Math.max(0,height-6))
        readonly property real eased:preview.ease(preview.progress)
        readonly property bool crt:preview.resolvedStyle==="crt"
        readonly property bool openEvent:preview.eventId==="open"
        readonly property bool closeEvent:preview.eventId==="close"
        readonly property bool resizeEvent:preview.eventId==="resize"
        readonly property real collapse:preview.ease(Math.min(1,preview.progress/preview.crtCollapseEnd))
        readonly property bool lineHold:crt&&closeEvent&&preview.progress>=preview.crtCollapseEnd
        readonly property real sampleAlpha:crt&&(openEvent||closeEvent)?1:openEvent?eased:closeEvent?1-eased:1
        Rectangle {
            id:sample
            objectName:"creationStationFxMotionRectangle"
            readonly property bool finishedClose:field.closeEvent&&preview.progress>=1&&!preview.running
            width:Math.max(0,field.crt&&(field.openEvent||field.closeEvent)?field.fullW:
                field.closeEvent?field.fullW*(1-(1-preview.popFactor)*field.eased):
                field.openEvent||field.resizeEvent?field.fullW*(preview.popFactor+(1-preview.popFactor)*field.eased):field.fullW)
            height:Math.max(0,field.crt&&field.openEvent?1+(field.fullH-1)*field.eased:
                field.crt&&field.closeEvent?field.fullH+(3-field.fullH)*field.collapse:
                field.closeEvent?field.fullH*(1-(1-preview.popFactor)*field.eased):
                field.openEvent||field.resizeEvent?field.fullH*(preview.popFactor+(1-preview.popFactor)*field.eased):field.fullH)
            x:preview.eventId==="move"?4+Math.max(0,field.span-width)*field.eased:(field.width-width)/2
            y:(field.height-height)/2
            opacity:field.sampleAlpha
            visible:!finishedClose
            color:field.lineHold?Colors.cyan:Colors.black
            border.width:1;border.color:Colors.cyan
            GohuText {
                anchors.centerIn:parent
                visible:!field.lineHold&&sample.height>=12
                text:"PX";font.pixelSize:10;color:Colors.white
            }
        }
    }
    ActionButton {
        id:play
        visible:!preview.externalClock
        objectName:preview.externalClock?"creationStationFxMotionInternalPlay":"creationStationFxMotionPlay"
        anchors.right:parent.right;anchors.verticalCenter:parent.verticalCenter
        width:46;height:22;label:"PLAY";labelPixelSize:9
        onTriggered:preview.replay()
    }
}
