import QtQuick
import "MediaDeckCelestialStar.js" as CelestialStar

// The original Network module's satellite, wave brackets and offline stars,
// now one paint-only vocabulary reusable by scoped instruments. No radio
// authority or polling belongs to this component.
Item {
    id: icon
    property string stateName: "disconnected"
    property real glyphSize: 18
    property real slotSize: 20
    property string coreGlyph:"🛰"
    property real coreGlyphSize:glyphSize
    property bool coreOutlineStar:false
    property real markSpacing:0
    // Optional bounded artwork slot (e.g. notification contacts). Fit the
    // entire authored illustration, including waves, rather than cropping
    // the edges or shrinking the star independently.
    property real fitBoxWidth: -1
    property real fitBoxHeight: -1
    scale: Math.max(0,Math.min(1,
        fitBoxWidth<0||implicitWidth<=0?1:Math.max(0,fitBoxWidth-1)/implicitWidth,
        fitBoxHeight<0||implicitHeight<=0?1:Math.max(0,fitBoxHeight-1)/implicitHeight))
    // Dock consumers opt into their shared open-state ink without changing
    // the status palette of Media, Notification or authoring specimens.
    property bool overrideInk:false
    property bool whiteWaves:false
    property color idleWaveInk:Colors.white
    property color foregroundOverride:Colors.magenta
    // Optional row behavior: keep the measured tier while an actual request
    // pulses; stale/unknown observations are quiet and visibly muted.
    property bool reserveStrongTier:false
    property bool pendingPulse:false
    property bool mutedObservation:false
    readonly property bool off: stateName==="off"
    readonly property bool wide: ["low","medium","strong"].includes(stateName)
    readonly property var marks: stateName==="strong"?["(","﹙","˓",coreGlyph,"˒","﹚",")"]
        : stateName==="medium"?["(","˓",coreGlyph,"˒",")"]
        : stateName==="low"?["˓",coreGlyph,"˒"] : [coreGlyph]
    readonly property color satelliteInk: overrideInk?foregroundOverride:mutedObservation?Colors.white:stateName==="pending"?Colors.yellow
        : stateName==="disconnected"||stateName==="offline"?Colors.white:Colors.cyan
    property real waitPulse:1
    readonly property bool waiting:visible&&!mutedObservation&&(stateName==="pending"||pendingPulse)
    SequentialAnimation on waitPulse {
        running: icon.waiting
        loops:Animation.Infinite
        NumberAnimation { to:.38; duration:480; easing.type:Easing.InOutSine }
        NumberAnimation { to:1; duration:480; easing.type:Easing.InOutSine }
        onRunningChanged: if(!running)icon.waitPulse=1
    }
    implicitWidth: reserveStrongTier?Math.max(slotSize,strongMeasure.implicitWidth):off?Math.max(slotSize,offlineStar.implicitWidth+4):wide?waveRow.implicitWidth:slotSize
    implicitHeight: slotSize
    GohuGlyphText {
        id: offlineStar
        objectName:"networkOfflineStar"
        anchors.centerIn: parent
        visible: icon.off
        text:"° ๋࣭ ⭑⋆.°"
        font.pixelSize: Math.round(icon.glyphSize*15/18)
        color: icon.overrideInk?icon.foregroundOverride:Colors.white
    }
    Row {
        id: strongMeasure
        visible:false;spacing:icon.markSpacing
        Repeater{model:["(","﹙","˓",icon.coreGlyph,"˒","﹚",")"]
            GohuGlyphText{required property string modelData;text:modelData;font.pixelSize:modelData===icon.coreGlyph?icon.coreGlyphSize:icon.glyphSize;width:modelData===icon.coreGlyph&&icon.coreOutlineStar?icon.coreGlyphSize:implicitWidth}
        }
    }
    Row {
        id: waveRow
        visible: !icon.off
        anchors.centerIn: parent
        spacing:icon.markSpacing
        opacity:icon.mutedObservation||icon.stateName==="offline"?.42:icon.waiting?icon.waitPulse:1
        Repeater {
            model:icon.marks
            GohuGlyphText {
                required property string modelData
                objectName: modelData===icon.coreGlyph?"networkSatelliteGlyph":"networkWaveGlyph"
                readonly property bool outlined:modelData===icon.coreGlyph&&icon.coreOutlineStar
                text:outlined?"":modelData
                width:outlined?icon.coreGlyphSize:implicitWidth
                height:outlined?icon.coreGlyphSize:implicitHeight
                font.pixelSize:modelData===icon.coreGlyph?icon.coreGlyphSize:icon.glyphSize
                anchors.verticalCenter:icon.coreGlyphSize!==icon.glyphSize?parent.verticalCenter:undefined
                color:modelData!==icon.coreGlyph&&icon.whiteWaves?Colors.white:icon.overrideInk?icon.foregroundOverride:modelData===icon.coreGlyph?icon.satelliteInk:icon.idleWaveInk
                Canvas{
                    objectName:"networkOutlineStar"
                    anchors.fill:parent;visible:parent.outlined;antialiasing:true
                    property color ink:icon.satelliteInk
                    onInkChanged:requestPaint()
                    onVisibleChanged:if(visible)requestPaint()
                    onWidthChanged:requestPaint();onHeightChanged:requestPaint()
                    onPaint:{const ctx=getContext("2d");ctx.reset();if(visible)CelestialStar.outline(ctx,width/2,height/2,Math.min(width,height)/2-1,ink,1.5);}
                }
            }
        }
    }
}

