import QtQuick
import "../components"

Item {
    id:root
    objectName:"soulPenPanel"
    required property var profile
    signal closeRequested()
    signal clearTestRequested()
    property bool hotkeys:false
    clip:true
    Rectangle{anchors.fill:parent;color:Colors.black;opacity:.98}
    PrismBorderGlow{anchors.fill:parent;flameMode:true;compact:true;strength:1}
    Column{
        id:header;anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right;anchors.margins:5;spacing:3
        Row{
            width:parent.width;height:24;spacing:3
            GohuText{width:parent.width-48;height:parent.height;text:"PEN / TABLET";color:Colors.white;font.pixelSize:12;verticalAlignment:Text.AlignVCenter}
            ModeButton{objectName:"soulPenClose";width:45;height:parent.height;textOnly:true;labelText:"BACK";onTriggered:root.closeRequested()}
        }
        Row{width:parent.width;height:25;spacing:3
            ModeButton{width:(parent.width-3)/2;height:parent.height;textOnly:true;labelText:"PEN";selected:!root.hotkeys;onTriggered:root.hotkeys=false}
            ModeButton{objectName:"soulPenHotkeys";width:(parent.width-3)/2;height:parent.height;textOnly:true;labelText:"HOTKEYS";selected:root.hotkeys;onTriggered:root.hotkeys=true}
        }
    }
    Item{
        objectName:"soulTabletHotkeysPage"
        visible:root.hotkeys;anchors.top:header.bottom;anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom;anchors.margins:5
        Flickable{
            id:buttonScroll;anchors.fill:parent;anchors.rightMargin:buttonBar.reservedExtent+2
            clip:true;contentWidth:width;contentHeight:buttonBody.implicitHeight;boundsBehavior:Flickable.StopAtBounds;flickableDirection:Flickable.VerticalFlick
            Column{
                id:buttonBody;width:buttonScroll.width;spacing:5
                GohuText{width:parent.width;text:"PEN / TABLET BUTTONS";color:Colors.yellow;font.pixelSize:10}
                SelectableGohuText{width:parent.width;text:root.profile.observation?"OBSERVED: "+root.profile.observation.name+" • "+root.profile.observation.buttons+" reported buttons":"NO TABLET EVENT RECEIVED";color:Colors.cyan;font.pixelSize:9;wrapMode:Text.Wrap}
                Repeater{model:["right","middle"];delegate:Row{
                    required property string modelData;width:buttonBody.width;height:24;spacing:3
                    GohuText{width:parent.width*.42;height:parent.height;text:modelData.toUpperCase()+" PEN";color:Colors.white;font.pixelSize:10;verticalAlignment:Text.AlignVCenter}
                    ModeButton{objectName:"soulPenButton_"+modelData;width:parent.width*.58-3;height:parent.height;textOnly:true;labelText:(modelData==="right"?root.profile.rightAction:root.profile.middleAction).toUpperCase();onTriggered:{const value=modelData==="right"?root.profile.rightAction:root.profile.middleAction;root.profile.setAction(modelData,root.profile.actions[(root.profile.actions.indexOf(value)+1)%root.profile.actions.length]);}}
                }}
                SelectableGohuText{width:parent.width;text:"These session mappings apply only to actual stylus right/middle button events delivered to the canvas. Tablet express/pad keys are not enumerated by this interface; no device-wide bindings are written. General keyboard shortcuts are in Settings → Hotkeys.";color:Colors.white;font.pixelSize:9;wrapMode:Text.Wrap}
            }
        }
        NeonScrollBar{id:buttonBar;flickable:root.hotkeys?buttonScroll:null;geometryHost:parent;barAreaWidth:8;barHandleWidth:5;railWidth:2;railColor:Colors.orange;handleColor:Colors.rose}
    }
    Item{
        visible:!root.hotkeys;anchors.top:header.bottom;anchors.topMargin:5;anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom;anchors.margins:5
        Flickable{
            id:scroll;anchors.fill:parent;anchors.rightMargin:bar.reservedExtent+2;clip:true;contentWidth:width;contentHeight:body.implicitHeight;boundsBehavior:Flickable.StopAtBounds;flickableDirection:Flickable.VerticalFlick
            Column{
                id:body;width:scroll.width;spacing:4
                GohuText{width:parent.width;text:root.profile.observation?"QT TABLET: "+root.profile.observation.name:"NO TABLET EVENT RECEIVED";color:Colors.cyan;font.pixelSize:10;wrapMode:Text.Wrap}
                GohuText{width:parent.width;text:root.profile.observation?"Pressure: "+(root.profile.observation.pressure===null?"unavailable":root.profile.observation.pressure.toFixed(3))+" | Rotation: "+(root.profile.observation.rotation===null?"unavailable":root.profile.observation.rotation.toFixed(1))+"\nTilt: "+(root.profile.observation.tilt?"capability reported; values unavailable":"not reported")+" | Buttons: "+root.profile.observation.buttons:"Use the pen over canvas. Mouse does not report tablet pressure.";color:Colors.white;font.pixelSize:10;wrapMode:Text.Wrap}
                Row{width:parent.width;height:24;spacing:3
                    ModeButton{objectName:"soulPenPressureToggle";width:(parent.width-3)/2;height:parent.height;textOnly:true;labelText:"PRESSURE";selected:root.profile.pressureEnabled;onTriggered:root.profile.pressureEnabled=!root.profile.pressureEnabled}
                    ModeButton{objectName:"soulPenTestToggle";width:(parent.width-3)/2;height:parent.height;textOnly:true;labelText:"TEST";selected:root.profile.testMode;onTriggered:{root.profile.testMode=!root.profile.testMode;root.clearTestRequested()}}
                }
                GohuText{width:parent.width;text:"Pressure at stroke start only. Test marks are temporary and drawn on current canvas view. Session settings only.";color:Colors.yellow;font.pixelSize:9;wrapMode:Text.Wrap}
                Row{width:parent.width;height:24;spacing:3
                    ModeButton{width:(parent.width-3)/2;height:parent.height;textOnly:true;labelText:"WIDTH";selected:root.profile.pressureTarget==="width";onTriggered:root.profile.pressureTarget="width"}
                    ModeButton{width:(parent.width-3)/2;height:parent.height;textOnly:true;labelText:"OPACITY";selected:root.profile.pressureTarget==="opacity";onTriggered:root.profile.pressureTarget="opacity"}
                }
                GohuText{width:parent.width;text:"SENSITIVITY  "+root.profile.sensitivity+"%";color:Colors.white;font.pixelSize:10}
                SelectorSlider{objectName:"soulPenSensitivity";width:parent.width;height:24;selectorProfile:"step";horizontalLayout:true;showIndexReadout:false;responsiveHardware:true;minimumValue:25;maximumValue:200;valueStep:1;currentValue:root.profile.sensitivity;onValueRequested:value=>root.profile.sensitivity=Math.round(value)}
                GohuText{width:parent.width;text:"PRESSURE CURVE  "+(root.profile.curve/100).toFixed(2);color:Colors.white;font.pixelSize:10}
                SelectorSlider{objectName:"soulPenCurve";width:parent.width;height:24;selectorProfile:"step";horizontalLayout:true;showIndexReadout:false;responsiveHardware:true;minimumValue:25;maximumValue:300;valueStep:1;currentValue:root.profile.curve;onValueRequested:value=>root.profile.curve=Math.round(value)}
                Canvas{id:curveGraph;width:parent.width;height:46;onWidthChanged:requestPaint();onPaint:{const c=getContext("2d");c.reset();c.clearRect(0,0,width,height);c.strokeStyle=Colors.cyan;c.lineWidth=1.5;c.beginPath();for(let i=0;i<=40;i++){const x=i/40,y=root.profile.ratio(x);if(i===0)c.moveTo(1,height-2-y*(height-4));else c.lineTo(x*(width-2)+1,height-2-y*(height-4));}c.stroke();}Connections{target:root.profile;function onSensitivityChanged(){curveGraph.requestPaint();}function onCurveChanged(){curveGraph.requestPaint();}}}
                Row{width:parent.width;height:24;spacing:3
                    ModeButton{objectName:"soulPenReset";width:(parent.width-3)/2;height:parent.height;textOnly:true;labelText:"RESET";onTriggered:root.profile.reset()}
                    ModeButton{objectName:"soulPenClearTest";width:(parent.width-3)/2;height:parent.height;textOnly:true;labelText:"CLEAR TEST";enabled:root.profile.testMode;onTriggered:root.clearTestRequested()}
                }
            }
        }
        NeonScrollBar{id:bar;flickable:scroll;geometryHost:parent;barAreaWidth:8;barHandleWidth:5;railWidth:2;railColor:Colors.orange;handleColor:Colors.rose}
    }
}
