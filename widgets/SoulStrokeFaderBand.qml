import QtQuick
import "../components"
import "SoulTransparencyPaint.js" as Guide

// Visual hardware is the same shared PX-6 SelectorSlider configuration,
// without the media or PipeWire owner. These are local stroke settings only.
Item{
    id:band
    objectName:"soulStrokeFaderBand"
    required property var draft
    property var viewport:null
    readonly property var board:viewport?.doc.selectedBoard??null
    readonly property var plastic:Object.assign({},Colors.forestPlastic("post-apollo-black"),{shallowSliderBevel:true,deeperInnerCornerFacets:true,solidUnpowered:true,unpoweredGrayWash:.10})
    clip:true
    Rectangle{anchors.fill:parent;color:Colors.dark;opacity:.72}
    PrismBorderGlow{anchors.fill:parent;flameMode:true;compact:true;strength:.55}
    Component{
        id:opacityGuide
        Canvas{
            objectName:"soulStrokeOpacityGuideTrack"
            renderTarget:Canvas.Image
            readonly property var mode:band.board?.skyGuide??null
            readonly property int seed:band.board?.skySeed??0
            readonly property var stars:band.viewport?.guideStars??[]
            onModeChanged:requestPaint();onSeedChanged:requestPaint();onStarsChanged:requestPaint()
            onWidthChanged:requestPaint();onHeightChanged:requestPaint()
            onPaint:{
                if(width<=0||height<=0)return;
                const ctx=getContext("2d");ctx.save();
                const span=Math.max(100,height),ox=mode&&mode.mode!=="checker"?(span-width)/2:0;
                Guide.paintTrack(ctx,width,height,.40,seed,mode,stars,ox,0,span,span,6,true);ctx.restore();
            }
        }
    }
    Column{
        anchors.fill:parent;anchors.margins:2;spacing:3
        Repeater{
            model:[{id:"thickness",label:"PX",unit:"px",max:200},{id:"opacity",label:"OP",unit:"%",max:100}]
            Item{
                id:strip
                required property var modelData
                width:Math.max(0,band.width-4);height:Math.max(0,(band.height-7)/2)
                readonly property real value:band.draft.activeStroke[modelData.id]
                readonly property int minimum:band.draft.activeStrokeKey==="pixel"&&modelData.id==="thickness"?1:0
                readonly property int maximum:modelData.id==="thickness"?band.draft.brushSizeMaximum(band.draft.activeStrokeKey):modelData.max
                readonly property real step:modelData.id==="thickness"?band.draft.brushSizeStep(band.draft.activeStrokeKey):1
                readonly property real level:(value-minimum)/Math.max(1,maximum-minimum)
                property string gestureKey:""
                objectName:"soulStrokeStrip_"+modelData.id
                Rectangle{
                    id:circle
                    objectName:"soulStrokeCircle_"+strip.modelData.id
                    anchors.top:parent.top;anchors.horizontalCenter:parent.horizontalCenter
                    width:Math.max(0,Math.min(25,strip.width-2,strip.height*.22));height:width;radius:width/2
                    color:Colors.black;border.width:1;border.color:Colors.rose
                    Rectangle{
                        id:indicator
                        objectName:"soulStrokeIndicator_"+strip.modelData.id
                        width:Math.max(0,circle.width-8);height:3;radius:1;anchors.centerIn:parent;color:Colors.dark
                        Rectangle{
                            objectName:"soulStrokeIndicatorFill_"+strip.modelData.id
                            anchors.left:parent.left;anchors.verticalCenter:parent.verticalCenter
                            width:parent.width*strip.level;height:parent.height;radius:1
                            color:Colors.volumeGlow(strip.level*300)
                        }
                    }
                }
                GohuText{
                    id:readout
                    objectName:"soulStrokeReadout_"+strip.modelData.id
                    anchors.top:circle.bottom;anchors.horizontalCenter:parent.horizontalCenter
                    width:parent.width;height:13;text:strip.value+strip.modelData.unit;color:Colors.white
                    font.pixelSize:9;horizontalAlignment:Text.AlignHCenter;verticalAlignment:Text.AlignVCenter;elide:Text.ElideRight
                }
                SelectorSlider{
                    id:fader
                    objectName:"soulStrokeFader_"+strip.modelData.id
                    anchors.top:readout.bottom;anchors.bottom:parent.bottom;anchors.horizontalCenter:parent.horizontalCenter
                    width:Math.min(26,Math.max(0,parent.width-2))
                    visible:height>=36;compactVerticalRailInset:8
                    slimVerticalTrack:true;quietVerticalGripLight:true;emissiveVerticalRail:true
                    insetMetalVerticalTrack:true;compactVerticalStep:true;insetPlastic:band.plastic
                    selectorProfile:"step";horizontalLayout:false;responsiveHardware:true
                    minimumValue:strip.minimum;maximumValue:strip.maximum;currentValue:strip.value
                    verticalTrackPaint:strip.modelData.id==="opacity"?opacityGuide:null
                    enabledSlider:true;valueStep:strip.step
                    Accessible.name:strip.modelData.id+" "+strip.modelData.unit
                    onStepGestureActiveChanged:strip.gestureKey=stepGestureActive?band.draft.activeStrokeKey:""
                    onValueRequested:value=>{if(!stepGestureActive||strip.gestureKey===band.draft.activeStrokeKey)band.draft.setStroke(band.draft.activeStrokeKey,strip.modelData.id,Math.round(value/strip.step)*strip.step);}
                }
            }
        }
    }
}
