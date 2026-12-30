import QtQuick
import QtQuick.Controls as Controls
import "../components"
import "SoulLayerStylePolicy.js" as Style

// Local dialog draft: no appearance mutation until explicit Apply to the
// exact selected layer and exact prior recipe.
Controls.Popup {
    id:root
    objectName:"soulLayerStyleDialog"
    required property var owner
    property string targetBoard:""
    property string targetLayer:""
    property var expected:null
    property bool overlayEnabled:false
    property string overlayColor:"#c74ec7"
    property int overlayOpacity:100
    property bool outlineEnabled:false
    property string notice:""
    width:220;height:320
    margins:5;padding:5
    closePolicy:Controls.Popup.CloseOnEscape|Controls.Popup.CloseOnPressOutside
    function edit(board,layer){
        if(!board||!layer)return;
        targetBoard=board.id;targetLayer=layer.id;expected=layer.layerStyle?JSON.parse(JSON.stringify(layer.layerStyle)):null;
        const v=Style.normalize(expected)??Style.defaults();overlayEnabled=v.colorOverlay.enabled;overlayColor=v.colorOverlay.color;overlayOpacity=v.colorOverlay.opacity;
        colorInput.text=overlayColor;opacityInput.text=String(overlayOpacity);
        const line=v.outline??Style.outlineDefaults();outlineEnabled=line.enabled;outlineColor.text=line.color;outlineOpacity.text=String(line.opacity);outlineSize.text=String(line.size);
        notice="";open();
    }
    function apply(){
        const o={enabled:outlineEnabled,color:outlineColor.text,opacity:Number(outlineOpacity.text),size:Number(outlineSize.text)};
        const useV2=expected?.version===2||JSON.stringify(o)!==JSON.stringify(Style.outlineDefaults());
        const input={version:useV2?2:1,colorOverlay:{enabled:overlayEnabled,color:colorInput.text,opacity:Number(opacityInput.text)}};
        if(useV2)input.outline=o;
        const value=Style.normalize(input);
        if(!value||!colorInput.acceptableInput||!opacityInput.acceptableInput||!outlineColor.acceptableInput||!outlineOpacity.acceptableInput||!outlineSize.acceptableInput){notice="INVALID STYLE SETTINGS";return false;}
        if(!owner.setLayerStyle(targetBoard,targetLayer,expected,value)){notice=owner.notice;return false;}
        close();return true;
    }
    background:Rectangle{color:Colors.black;border.color:Colors.rose;border.width:1;PrismBorderGlow{anchors.fill:parent;compact:true;flameMode:true;strength:.65}}
    Column{
        anchors.fill:parent;spacing:4
        GohuText{width:parent.width;height:16;text:"LAYER STYLE";color:Colors.yellow;font.pixelSize:11}
        GohuText{width:parent.width;height:14;text:"Color Overlay / Outline · nondestructive";color:Colors.white;font.pixelSize:9;elide:Text.ElideRight}
        ModeButton{objectName:"soulLayerStyleOverlayEnabled";width:parent.width;height:24;textOnly:true;bordered:true;labelText:root.overlayEnabled?"COLOR OVERLAY · ON":"COLOR OVERLAY · OFF";selected:root.overlayEnabled;onTriggered:root.overlayEnabled=!root.overlayEnabled}
        Row{
            width:parent.width;height:24;spacing:3
            Rectangle{width:23;height:parent.height;color:colorInput.acceptableInput?colorInput.text:Colors.dark;border.color:Colors.white;border.width:1}
            Item{width:parent.width-26;height:parent.height
                Rectangle{anchors.fill:parent;color:Colors.dark;border.color:colorInput.activeFocus?Colors.yellow:Colors.rose;border.width:1}
                TextInput{id:colorInput;objectName:"soulLayerStyleColor";anchors.fill:parent;anchors.margins:3;selectByMouse:true;color:Colors.white;font.pixelSize:11;verticalAlignment:TextInput.AlignVCenter;maximumLength:7;validator:RegularExpressionValidator{regularExpression:/^#[0-9a-fA-F]{6}$/}}
            }
        }
        Row{
            width:parent.width;height:20;spacing:2
            Repeater{model:[Colors.white,Colors.red,Colors.yellow,Colors.green,Colors.cyan,Colors.blue,Colors.magenta,Colors.black]
                ModeButton{
                    required property color modelData;required property int index
                    objectName:"soulLayerStyleSwatch_"+index;width:Math.floor((parent.width-14)/8);height:parent.height
                    customArtwork:true;labelText:"";labelGlowEnabled:false;bordered:true;onTriggered:colorInput.text=String(modelData)
                    Rectangle{anchors.fill:parent;anchors.margins:3;color:modelData;border.color:Colors.white;border.width:1}
                }
            }
        }
        Row{
            width:parent.width;height:23;spacing:3
            GohuText{width:55;height:parent.height;text:"OPACITY";color:Colors.white;font.pixelSize:9;verticalAlignment:Text.AlignVCenter}
            Item{width:40;height:parent.height
                Rectangle{anchors.fill:parent;color:Colors.dark;border.color:opacityInput.activeFocus?Colors.yellow:Colors.rose;border.width:1}
                TextInput{id:opacityInput;objectName:"soulLayerStyleOpacity";anchors.fill:parent;anchors.margins:3;color:Colors.white;font.pixelSize:11;verticalAlignment:TextInput.AlignVCenter;selectByMouse:true;maximumLength:3;validator:IntValidator{bottom:0;top:100}}
            }
            GohuText{width:10;height:parent.height;text:"%";color:Colors.white;font.pixelSize:10;verticalAlignment:Text.AlignVCenter}
            ModeButton{objectName:"soulLayerStyleOpacityDown";width:23;height:parent.height;textOnly:true;bordered:true;labelText:"−";onTriggered:opacityInput.text=String(Math.max(0,Number(opacityInput.text)-10))}
            ModeButton{objectName:"soulLayerStyleOpacityUp";width:23;height:parent.height;textOnly:true;bordered:true;labelText:"+";onTriggered:opacityInput.text=String(Math.min(100,Number(opacityInput.text)+10))}
        }
        Item{width:parent.width;height:4;PrismBorderGlow{anchors.fill:parent;divider:true;compact:true;flameMode:true;strength:.55}}
        ModeButton{objectName:"soulLayerStyleOutlineEnabled";width:parent.width;height:24;textOnly:true;bordered:true;labelText:root.outlineEnabled?"OUTLINE · ON":"OUTLINE · OFF";selected:root.outlineEnabled;onTriggered:root.outlineEnabled=!root.outlineEnabled}
        Row{
            width:parent.width;height:24;spacing:3
            Rectangle{width:23;height:parent.height;color:outlineColor.acceptableInput?outlineColor.text:Colors.dark;border.color:Colors.white;border.width:1}
            Item{width:parent.width-26;height:parent.height
                Rectangle{anchors.fill:parent;color:Colors.dark;border.color:outlineColor.activeFocus?Colors.yellow:Colors.rose;border.width:1}
                TextInput{id:outlineColor;objectName:"soulLayerStyleOutlineColor";anchors.fill:parent;anchors.margins:3;selectByMouse:true;color:Colors.white;font.pixelSize:11;verticalAlignment:TextInput.AlignVCenter;maximumLength:7;validator:RegularExpressionValidator{regularExpression:/^#[0-9a-fA-F]{6}$/}}
            }
        }
        Row{
            width:parent.width;height:24;spacing:3
            GohuText{width:43;height:parent.height;text:"SIZE px";color:Colors.white;font.pixelSize:9;verticalAlignment:Text.AlignVCenter}
            Item{width:36;height:parent.height
                Rectangle{anchors.fill:parent;color:Colors.dark;border.color:outlineSize.activeFocus?Colors.yellow:Colors.rose;border.width:1}
                TextInput{id:outlineSize;objectName:"soulLayerStyleOutlineSize";anchors.fill:parent;anchors.margins:3;selectByMouse:true;color:Colors.white;font.pixelSize:11;verticalAlignment:TextInput.AlignVCenter;maximumLength:2;validator:IntValidator{bottom:1;top:32}}
            }
            GohuText{width:55;height:parent.height;text:"OPACITY";color:Colors.white;font.pixelSize:9;verticalAlignment:Text.AlignVCenter}
            Item{width:39;height:parent.height
                Rectangle{anchors.fill:parent;color:Colors.dark;border.color:outlineOpacity.activeFocus?Colors.yellow:Colors.rose;border.width:1}
                TextInput{id:outlineOpacity;objectName:"soulLayerStyleOutlineOpacity";anchors.fill:parent;anchors.margins:3;selectByMouse:true;color:Colors.white;font.pixelSize:11;verticalAlignment:TextInput.AlignVCenter;maximumLength:3;validator:IntValidator{bottom:0;top:100}}
            }
            GohuText{width:10;height:parent.height;text:"%";color:Colors.white;font.pixelSize:10;verticalAlignment:Text.AlignVCenter}
        }
        GohuText{width:parent.width;height:26;text:root.notice||"Outline radius · 1–32 document pixels";color:root.notice?Colors.yellow:Colors.white;font.pixelSize:9;wrapMode:Text.Wrap;elide:Text.ElideRight}
        Row{
            width:parent.width;height:25;spacing:3
            ModeButton{objectName:"soulLayerStyleApply";width:(parent.width-3)/2;height:parent.height;textOnly:true;bordered:true;labelText:"APPLY";onTriggered:root.apply()}
            ModeButton{objectName:"soulLayerStyleCancel";width:(parent.width-3)/2;height:parent.height;textOnly:true;bordered:true;labelText:"CANCEL";onTriggered:root.close()}
        }
    }
}
