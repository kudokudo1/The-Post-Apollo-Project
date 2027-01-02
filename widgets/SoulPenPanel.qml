import QtQuick
import "../components"

Item {
    id:root
    objectName:"soulPenPanel"
    required property var profile
    property var inventory:null
    readonly property var hardware:inventory?.matching("tablet-capable")??[]
    onHotkeysChanged:if(hotkeys&&inventory)inventory.refresh()
    function controls(group){const out=[];for(const e of group.endpoints??[])for(const c of e.tablet_controls??[])out.push(c);return out;}
    signal closeRequested()
    signal clearTestRequested()
    property bool hotkeys:false
    SoulMenuFrame{id:chrome;anchors.fill:parent;title:"PEN / TABLET";backObjectName:"soulPenClose";onBackRequested:root.closeRequested()}
    Column{
        id:header;parent:chrome.bodyHost;anchors.top:parent.top;anchors.left:parent.left;anchors.right:parent.right;spacing:3
        Row{width:parent.width;height:25;spacing:3
            SoulSettingsModeButton{width:(parent.width-3)/2;height:parent.height;textOnly:true;labelText:"PEN";selected:!root.hotkeys;onTriggered:root.hotkeys=false}
            SoulSettingsModeButton{objectName:"soulPenHotkeys";width:(parent.width-3)/2;height:parent.height;textOnly:true;labelText:"HOTKEYS";selected:root.hotkeys;onTriggered:root.hotkeys=true}
        }
    }
    Item{
        objectName:"soulTabletHotkeysPage";parent:chrome.bodyHost
        visible:root.hotkeys;anchors.top:header.bottom;anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom;anchors.topMargin:4
        Flickable{
            id:buttonScroll;anchors.fill:parent;anchors.rightMargin:buttonBar.reservedExtent+2
            clip:true;contentWidth:width;contentHeight:buttonBody.implicitHeight;boundsBehavior:Flickable.StopAtBounds;flickableDirection:Flickable.VerticalFlick
            Column{
                id:buttonBody;width:buttonScroll.width;spacing:5
                SoulMenuHashText{width:parent.width;text:"PEN BUTTONS / DEVICE";color:Colors.yellow;font.pixelSize:10}
                SoulMenuHashText{width:parent.width;literalValues:[root.profile.observation?.name??""];text:root.profile.observation?"OBSERVED: "+root.profile.observation.name+" • "+root.profile.observation.buttons+" reported buttons":"NO TABLET EVENT RECEIVED";color:Colors.cyan;font.pixelSize:9;wrapMode:Text.Wrap}
                Repeater{model:root.profile.devices;delegate:SoulSettingsModeButton{
                    required property var modelData;objectName:"soulPenDevice_"+index
                    required property int index
                    width:buttonBody.width;height:24;textOnly:true;labelText:modelData.name+" • "+modelData.count
                    selected:root.profile.selectedDeviceId===modelData.id;onTriggered:root.profile.selectDevice(modelData.id)
                }}
                Repeater{model:root.profile.selectedDevice?.buttons??[];delegate:Row{
                    required property string modelData;width:buttonBody.width;height:24;spacing:3
                    SoulMenuHashText{width:parent.width*.53;height:parent.height;text:root.profile.signalLabel(modelData);color:Colors.white;font.pixelSize:10;verticalAlignment:Text.AlignVCenter;elide:Text.ElideRight}
                    SoulSettingsModeButton{objectName:"soulObservedPenButton_"+modelData;width:parent.width*.47-3;height:parent.height;textOnly:true;labelText:root.profile.selectedAction(modelData).toUpperCase();onTriggered:{const value=root.profile.selectedAction(modelData);root.profile.setDeviceAction(modelData,root.profile.actions[(root.profile.actions.indexOf(value)+1)%root.profile.actions.length]);}}
                }}
                SoulMenuHashText{width:parent.width;text:"Press a pen side button on the canvas to identify its actual signal. Physical top/bottom/center positions are unknown until the hardware reports them.";color:Colors.white;font.pixelSize:9;wrapMode:Text.Wrap}
                SoulMenuHashText{width:parent.width;text:"LEGACY SIGNAL DEFAULTS";color:Colors.yellow;font.pixelSize:10}
                Repeater{model:["right","middle"];delegate:Row{
                    required property string modelData;width:buttonBody.width;height:24;spacing:3
                    SoulMenuHashText{width:parent.width*.53;height:parent.height;text:modelData==="right"?"SECONDARY SIGNAL":"AUXILIARY SIGNAL";color:Colors.white;font.pixelSize:10;verticalAlignment:Text.AlignVCenter;elide:Text.ElideRight}
                    SoulSettingsModeButton{objectName:"soulPenButton_"+modelData;width:parent.width*.47-3;height:parent.height;textOnly:true;labelText:(modelData==="right"?root.profile.rightAction:root.profile.middleAction).toUpperCase();onTriggered:{const value=modelData==="right"?root.profile.rightAction:root.profile.middleAction;root.profile.setAction(modelData,root.profile.actions[(root.profile.actions.indexOf(value)+1)%root.profile.actions.length]);}}
                }}
                SoulMenuHashText{width:parent.width;text:"TABLET HARDWARE / PAD";color:Colors.yellow;font.pixelSize:10}
                SoulSettingsModeButton{objectName:"soulTabletInventoryRefresh";width:parent.width;height:24;textOnly:true;labelText:root.inventory?.busy?"READING HARDWARE":"REFRESH DEVICES";enabled:!!root.inventory&&!root.inventory.busy;onTriggered:root.inventory.refresh()}
                SoulMenuHashText{width:parent.width;text:!root.inventory?"HARDWARE INVENTORY UNAVAILABLE":root.inventory.status==="unavailable"?"HARDWARE INVENTORY UNAVAILABLE":root.hardware.length?"CURRENT ATTACHMENT INVENTORY":"NO TABLET CLASSIFIED BY HARDWARE INVENTORY";color:Colors.cyan;font.pixelSize:9;wrapMode:Text.Wrap}
                Repeater{model:root.hardware;delegate:Column{
                    required property var modelData;width:buttonBody.width;spacing:3
                    SoulMenuHashText{width:parent.width;literalText:true;text:modelData.name;wrapMode:Text.Wrap;color:Colors.white;font.pixelSize:11}
                    Repeater{model:root.controls(modelData);delegate:SoulMenuHashText{
                        required property var modelData;width:parent.width;text:modelData.label+" • "+(modelData.kind==="pad-axis"?"AXIS":modelData.kind==="pad-button"?"PAD BUTTON":"PEN BUTTON");color:Colors.cyan;font.pixelSize:10;wrapMode:Text.Wrap
                    }}
                }}
                SoulMenuHashText{width:parent.width;text:"Reported pad keys/axes are not yet connected to a device action route. No host mapping or global key capture. Session pen mappings apply only to observed stylus signals delivered to Soul.";color:Colors.white;font.pixelSize:9;wrapMode:Text.Wrap}
            }
        }
        NeonScrollBar{id:buttonBar;flickable:root.hotkeys?buttonScroll:null;geometryHost:parent;barAreaWidth:8;barHandleWidth:5;railWidth:2;railColor:Colors.orange;handleColor:Colors.rose}
    }
    Item{
        parent:chrome.bodyHost;visible:!root.hotkeys;anchors.top:header.bottom;anchors.left:parent.left;anchors.right:parent.right;anchors.bottom:parent.bottom;anchors.topMargin:4
        Flickable{
            id:scroll;anchors.fill:parent;anchors.rightMargin:bar.reservedExtent+2;clip:true;contentWidth:width;contentHeight:body.implicitHeight;boundsBehavior:Flickable.StopAtBounds;flickableDirection:Flickable.VerticalFlick
            Column{
                id:body;width:scroll.width;spacing:4
                SoulMenuHashText{width:parent.width;literalValues:[root.profile.observation?.name??""];text:root.profile.lastInputKind==="compatibility"?"COMPATIBILITY POINTER // PRESSURE UNAVAILABLE":root.profile.observation?"QT TABLET: "+root.profile.observation.name:"NO TABLET EVENT RECEIVED";color:Colors.cyan;font.pixelSize:10;wrapMode:Text.Wrap}
                SoulMenuHashText{width:parent.width;text:root.profile.lastInputKind==="compatibility"?"Using normal brush width and opacity. No native tablet pressure was delivered.":root.profile.observation?"Pressure: "+(root.profile.observation.pressure===null?"unavailable":root.profile.observation.pressure.toFixed(3))+" | Rotation: "+(root.profile.observation.rotation===null?"unavailable":root.profile.observation.rotation.toFixed(1))+"\nTilt: "+(root.profile.observation.tilt?"capability reported; values unavailable":"not reported")+" | Buttons: "+root.profile.observation.buttons:"Use the pen over canvas. Mouse does not report tablet pressure.";color:Colors.white;font.pixelSize:10;wrapMode:Text.Wrap}
                Row{width:parent.width;height:24;spacing:3
                    SoulSettingsModeButton{objectName:"soulPenPressureToggle";width:(parent.width-3)/2;height:parent.height;textOnly:true;labelText:"PRESSURE";selected:root.profile.pressureEnabled;onTriggered:root.profile.pressureEnabled=!root.profile.pressureEnabled}
                    SoulSettingsModeButton{objectName:"soulPenTestToggle";width:(parent.width-3)/2;height:parent.height;textOnly:true;labelText:"TEST";selected:root.profile.testMode;onTriggered:{root.profile.testMode=!root.profile.testMode;root.clearTestRequested()}}
                }
                SoulMenuHashText{width:parent.width;text:"Continuous pressure on Pen, Pencil, Brush and Eraser (not Pixel, 1-bit or CMYK). Test marks are temporary. Session settings only.";color:Colors.yellow;font.pixelSize:9;wrapMode:Text.Wrap}
                Row{width:parent.width;height:24;spacing:3
                    SoulSettingsModeButton{objectName:"soulPressureWidth";width:(parent.width-6)/3;height:parent.height;textOnly:true;labelText:"WIDTH";selected:root.profile.pressureTarget==="width";onTriggered:root.profile.pressureTarget="width"}
                    SoulSettingsModeButton{objectName:"soulPressureFlow";width:(parent.width-6)/3;height:parent.height;textOnly:true;labelText:"FLOW";selected:root.profile.pressureTarget==="opacity";onTriggered:root.profile.pressureTarget="opacity"}
                    SoulSettingsModeButton{objectName:"soulPressureBoth";width:(parent.width-6)/3;height:parent.height;textOnly:true;labelText:"BOTH";selected:root.profile.pressureTarget==="both";onTriggered:root.profile.pressureTarget="both"}
                }
                SoulMenuHashText{width:parent.width;contextColor:Colors.cyan;text:"WIDTH RESPONSE  "+root.profile.widthInfluence+"%";color:Colors.white;font.pixelSize:10}
                SelectorSlider{objectName:"soulPenWidthInfluence";width:parent.width;height:24;selectorProfile:"step";horizontalLayout:true;showIndexReadout:false;responsiveHardware:true;minimumValue:0;maximumValue:100;valueStep:1;currentValue:root.profile.widthInfluence;enabled:root.profile.pressureTarget!=="opacity";onValueRequested:value=>root.profile.widthInfluence=Math.round(value)}
                SoulMenuHashText{width:parent.width;contextColor:Colors.magenta;text:"FLOW RESPONSE  "+root.profile.opacityInfluence+"%";color:Colors.white;font.pixelSize:10}
                SelectorSlider{objectName:"soulPenOpacityInfluence";width:parent.width;height:24;selectorProfile:"step";horizontalLayout:true;showIndexReadout:false;responsiveHardware:true;minimumValue:0;maximumValue:100;valueStep:1;currentValue:root.profile.opacityInfluence;enabled:root.profile.pressureTarget!=="width";onValueRequested:value=>root.profile.opacityInfluence=Math.round(value)}
                SoulMenuHashText{width:parent.width;text:root.profile.lastInputKind!=="compatibility"&&root.profile.observation?.pressure!==null&&root.profile.observation?.pressure!==undefined?"LIVE  WIDTH "+Math.round(root.profile.degree(root.profile.observation.pressure)[0]/10)+"%   FLOW "+Math.round(root.profile.degree(root.profile.observation.pressure)[1]/10)+"%":"LIVE RESPONSE // WAITING FOR PEN";color:Colors.cyan;font.pixelSize:9;wrapMode:Text.Wrap}
                SoulMenuHashText{width:parent.width;text:"SENSITIVITY  "+root.profile.sensitivity+"%";color:Colors.white;font.pixelSize:10}
                SelectorSlider{objectName:"soulPenSensitivity";width:parent.width;height:24;selectorProfile:"step";horizontalLayout:true;showIndexReadout:false;responsiveHardware:true;minimumValue:25;maximumValue:200;valueStep:1;currentValue:root.profile.sensitivity;onValueRequested:value=>root.profile.sensitivity=Math.round(value)}
                SoulMenuHashText{width:parent.width;text:"PRESSURE CURVE  "+(root.profile.curve/100).toFixed(2);color:Colors.white;font.pixelSize:10}
                SelectorSlider{objectName:"soulPenCurve";width:parent.width;height:24;selectorProfile:"step";horizontalLayout:true;showIndexReadout:false;responsiveHardware:true;minimumValue:25;maximumValue:300;valueStep:1;currentValue:root.profile.curve;onValueRequested:value=>root.profile.curve=Math.round(value)}
                SoulMenuHashText{width:parent.width;text:"CYAN: WIDTH   MAGENTA: FLOW";color:Colors.white;font.pixelSize:9}
                Canvas{id:curveGraph;width:parent.width;height:46;onWidthChanged:requestPaint();onPaint:{const c=getContext("2d");c.reset();c.clearRect(0,0,width,height);c.lineWidth=1.5;for(let k=0;k<2;k++){c.strokeStyle=k===0?Colors.cyan:Colors.magenta;c.beginPath();for(let i=0;i<=40;i++){const x=i/40,y=root.profile.degree(x)[k]/1000;if(i===0)c.moveTo(1,height-2-y*(height-4));else c.lineTo(x*(width-2)+1,height-2-y*(height-4));}c.stroke();}}Connections{target:root.profile;function onSensitivityChanged(){curveGraph.requestPaint();}function onCurveChanged(){curveGraph.requestPaint();}function onWidthInfluenceChanged(){curveGraph.requestPaint();}function onOpacityInfluenceChanged(){curveGraph.requestPaint();}function onPressureTargetChanged(){curveGraph.requestPaint();}}}
                Row{width:parent.width;height:24;spacing:3
                    SoulSettingsModeButton{resetArtwork:true;objectName:"soulPenReset";width:(parent.width-3)/2;height:parent.height;textOnly:true;labelText:"RESET";onTriggered:root.profile.reset()}
                    SoulSettingsModeButton{objectName:"soulPenClearTest";width:(parent.width-3)/2;height:parent.height;textOnly:true;labelText:"CLEAR TEST";enabled:root.profile.testMode;onTriggered:root.clearTestRequested()}
                }
            }
        }
        NeonScrollBar{id:bar;flickable:scroll;geometryHost:parent;barAreaWidth:8;barHandleWidth:5;railWidth:2;railColor:Colors.orange;handleColor:Colors.rose}
    }
}
