import QtQuick
import "../components"

// Visual hardware is the same shared PX-6 SelectorSlider configuration,
// without the media or PipeWire owner. These are local stroke settings only.
Item{
    id:band
    objectName:"soulStrokeFaderBand"
    required property var draft
    readonly property var plastic:Object.assign({},Colors.forestPlastic("post-apollo-black"),{shallowSliderBevel:true,deeperInnerCornerFacets:true,solidUnpowered:true,unpoweredGrayWash:.10})
    clip:true
    Rectangle{anchors.fill:parent;color:Colors.dark;opacity:.72}
    PrismBorderGlow{anchors.fill:parent;flameMode:true;compact:true;strength:.55}
    Column{
        anchors.fill:parent;anchors.margins:2;spacing:3
        Repeater{
            model:[{id:"thickness",label:"PX",unit:"px",max:200},{id:"opacity",label:"OP",unit:"%",max:100}]
            Item{
                id:strip
                required property var modelData
                width:Math.max(0,band.width-4);height:Math.max(0,(band.height-7)/2)
                readonly property int value:band.draft.activeStroke[modelData.id]
                readonly property real level:value/modelData.max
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
                    minimumValue:0;maximumValue:strip.modelData.max;currentValue:strip.value
                    enabledSlider:true;valueStep:1
                    Accessible.name:strip.modelData.id+" "+strip.modelData.unit
                    onStepGestureActiveChanged:strip.gestureKey=stepGestureActive?band.draft.activeStrokeKey:""
                    onValueRequested:value=>{if(!stepGestureActive||strip.gestureKey===band.draft.activeStrokeKey)band.draft.setStroke(band.draft.activeStrokeKey,strip.modelData.id,Math.round(value));}
                }
            }
        }
    }
}
