import QtQuick
import "../components"
import "CreationStationColorMath.js" as ColorMath

// RGB and HSV are two views of exactly the same Soul-local front-slot ink.
// No separate color, palette authority, or alpha range is introduced here.
Item {
    id: root
    objectName: "soulPane3ColorSliders"
    required property var draft
    clip:true
    readonly property var rgb:ColorMath.rgb(draft.hue,draft.saturation,draft.brightness)
    readonly property bool showFooter:width>=28&&height>=48
    function setChannel(key,value){
        if(!Number.isFinite(value))return false;
        if(key==="h")return draft.editHsv(value/360,draft.saturation,draft.brightness);
        if(key==="s")return draft.editHsv(draft.hue,value/100,draft.brightness);
        if(key==="v")return draft.editHsv(draft.hue,draft.saturation,value/100);
        const p={r:Math.round(rgb.r*255),g:Math.round(rgb.g*255),b:Math.round(rgb.b*255)};
        if(!["r","g","b"].includes(key))return false;
        p[key]=Math.max(0,Math.min(255,Math.round(value)));
        const hex="#"+[p.r,p.g,p.b].map(v=>v.toString(16).padStart(2,"0")).join("");
        const hsv=ColorMath.fromHex(hex,draft.hue);
        return draft.editHsv(hsv.h,hsv.s,hsv.v);
    }
    function channelValue(key){
        return key==="h"?Math.min(359,Math.round(draft.hue*360)):
            key==="s"?Math.round(draft.saturation*100):key==="v"?Math.round(draft.brightness*100):Math.round(rgb[key]*255);
    }
    function channelInk(key,x){
        if(key==="h")return ColorMath.hex(x,1,1);
        if(key==="s")return ColorMath.hex(draft.hue,x,draft.brightness);
        if(key==="v")return ColorMath.hex(draft.hue,draft.saturation,x);
        const p={r:rgb.r,g:rgb.g,b:rgb.b};p[key]=x;
        return Qt.rgba(p.r,p.g,p.b,1);
    }
    Flickable {
        id: workspace
        objectName:"soulPane3SliderWorkspace"
        anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right
        anchors.rightMargin:rail.visible?rail.reservedExtent+2:0
        anchors.bottom:footer.visible?footer.top:parent.bottom
        anchors.bottomMargin:footer.visible?2:0
        clip:true;contentWidth:width;contentHeight:column.implicitHeight
        boundsBehavior:Flickable.StopAtBounds;flickableDirection:Flickable.VerticalFlick
        interactive:contentHeight>height
        Column {
            id:column
            width:workspace.width;spacing:2
            Repeater {
                model:[{id:"hsv",title:"HSV",channels:[{id:"h",label:"Hue",max:359},{id:"s",label:"Saturation",max:100},{id:"v",label:"Brightness",max:100}]},
                       {id:"rgb",title:"RGB",channels:[{id:"r",label:"Red",max:255},{id:"g",label:"Green",max:255},{id:"b",label:"Blue",max:255}]}]
                Column {
                    required property var modelData
                    width:column.width;spacing:2
                    GohuText {
                        width:parent.width;height:11;text:modelData.title;color:Colors.cyan;font.pixelSize:9
                    }
                    Repeater {
                        model:modelData.channels
                        Item {
                            id:row
                            required property var modelData
                            readonly property bool narrow:width<100
                            readonly property int value:root.channelValue(modelData.id)
                            width:column.width;height:narrow?28:18
                            GohuText {
                                x:0;y:0;width:row.narrow?12:Math.min(52,row.width*.35);height:row.narrow?10:18
                                text:row.narrow?row.modelData.id.toUpperCase():row.modelData.label
                                color:Colors.white;font.pixelSize:9;elide:Text.ElideRight;verticalAlignment:Text.AlignVCenter
                            }
                            GohuText {
                                objectName:"soulPane3SliderValue_"+row.modelData.id
                                anchors.right:parent.right;y:0;width:21;height:row.narrow?10:18
                                text:String(row.value);color:Colors.white;font.pixelSize:9
                                horizontalAlignment:Text.AlignRight;verticalAlignment:Text.AlignVCenter
                            }
                            SelectorSlider {
                                objectName:"soulPane3Slider_"+row.modelData.id
                                x:row.narrow?0:Math.min(52,row.width*.35)+2
                                y:row.narrow?11:0;width:Math.max(0,row.width-x-(row.narrow?0:23));height:row.narrow?17:18
                                selectorProfile:"step";horizontalLayout:true;horizontalTrackInset:1
                                minimumValue:0;maximumValue:row.modelData.max;valueStep:1
                                currentValue:row.value;showIndexReadout:false
                                responsiveHardware:true;responsiveThumbMinLength:7
                                accentColor:Colors.cyan
                                horizontalTrackGradient:Gradient{
                                    orientation:Gradient.Horizontal
                                    GradientStop{position:0;color:root.channelInk(row.modelData.id,0)}
                                    GradientStop{position:1/6;color:root.channelInk(row.modelData.id,1/6)}
                                    GradientStop{position:2/6;color:root.channelInk(row.modelData.id,2/6)}
                                    GradientStop{position:.5;color:root.channelInk(row.modelData.id,.5)}
                                    GradientStop{position:4/6;color:root.channelInk(row.modelData.id,4/6)}
                                    GradientStop{position:5/6;color:root.channelInk(row.modelData.id,5/6)}
                                    GradientStop{position:1;color:root.channelInk(row.modelData.id,1)}
                                }
                                Accessible.name:row.modelData.label+" ink"
                                onValueRequested:value=>root.setChannel(row.modelData.id,value)
                            }
                        }
                    }
                }
            }
        }
    }
    NeonScrollBar {
        id:rail;objectName:"soulPane3SliderScrollbar"
        flickable:workspace;orientation:Qt.Vertical;preserveDragOffset:true
        x:workspace.x+workspace.width+2;y:workspace.y;height:workspace.height
        visible:workspace.contentHeight>workspace.height
    }
    Item {
        id:footer
        anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom
        visible:root.showFooter;height:visible?(width>=110?swatches.implicitHeight:swatches.implicitHeight+11):0
        SoulInkSwatches{
            id:swatches;anchors.left:parent.left;anchors.bottom:parent.bottom
            width:Math.min(parent.width,36);height:implicitHeight
            draft:root.draft;prefix:"soulPaneThreeSliders"
        }
        GohuText {
            objectName:"soulPane3SliderHex"
            x:parent.width>=110?swatches.width+3:0;y:0
            width:Math.max(0,parent.width-x);height:parent.width>=110?parent.height:11
            text:root.draft.selectedAlpha===0?"TRANSPARENT":root.draft.selectedHex
            color:Colors.white;font.pixelSize:9;elide:Text.ElideRight;verticalAlignment:Text.AlignVCenter
        }
    }
}
