import QtQuick
import QtQuick.Controls as Controls
import "../components"
import "SoulAdjustmentPolicy.js" as Adjustment
Controls.Popup {
    id:root
    objectName:"soulAdjustmentDialog"
    required property var owner
    property string targetBoard:""
    property string targetLayer:""
    property var expected:null
    property string notice:""
    width:220;height:Math.min(208,Math.max(150,root.parent?root.parent.Window.height-10:208))
    margins:5;padding:5
    function edit(board,layer){
        if(!board||!Adjustment.isLayer(layer))return false;
        targetBoard=board.id;targetLayer=layer.id;expected=JSON.parse(JSON.stringify(layer.adjustment));
        brightness.rawText=String(expected.brightness);contrast.rawText=String(expected.contrast);hue.rawText=String(expected.hue);saturation.rawText=String(expected.saturation);notice="";open();return true;
    }
    function apply(){
        const v={version:1,brightness:brightness.value,contrast:contrast.value,hue:hue.value,saturation:saturation.value};
        if(!brightness.valid||!contrast.valid||!hue.valid||!saturation.valid||!Adjustment.valid(v)||!owner.setAdjustment(targetBoard,targetLayer,expected,v)){notice=owner.notice||"INVALID ADJUSTMENT";return false;}close();return true;
    }
    background:Rectangle{color:Colors.black;border.color:Colors.rose;border.width:1;PrismBorderGlow{anchors.fill:parent;compact:true;flameMode:true;strength:.65}}
    component Field:Row{
        id:field
        required property string fieldName
        required property string label
        property int limit:100
        property alias rawText:input.text
        readonly property int value:Number(input.text)
        readonly property bool valid:input.acceptableInput
        width:parent.width;height:24;spacing:3
        GohuText{width:parent.width-83;height:parent.height;color:Colors.white;text:field.label;font.pixelSize:11;verticalAlignment:Text.AlignVCenter}
        Item{width:80;height:24
            Rectangle{anchors.fill:parent;color:Colors.dark;border.width:1;border.color:input.activeFocus?Colors.yellow:Colors.rose}
            ApolloTextInput{id:input;objectName:field.fieldName;anchors.fill:parent;anchors.margins:3;color:Colors.white;font.pixelSize:11;selectByMouse:true;verticalAlignment:Text.AlignVCenter;validator:IntValidator{bottom:-field.limit;top:field.limit}
                text:"0"
            }
        }
    }
    Column{
        anchors.fill:parent;spacing:3
        GohuText{text:"ADJUSTMENT";width:parent.width;height:15;color:Colors.yellow;font.pixelSize:11}
        GohuText{text:"Layers below · same group";width:parent.width;height:14;color:Colors.white;font.pixelSize:9}
        Item{
            width:parent.width;height:Math.max(24,parent.height-80)
            readonly property bool overflow:fields.implicitHeight>fieldScroll.height
            Flickable{
                id:fieldScroll;anchors.fill:parent;anchors.rightMargin:parent.overflow?bar.reservedExtent:0
                contentWidth:width;contentHeight:fields.implicitHeight;clip:true;boundsBehavior:Flickable.StopAtBounds;flickableDirection:Flickable.VerticalFlick
                Column{
                    id:fields;width:fieldScroll.width;spacing:3
                    Field{id:brightness;fieldName:"soulAdjustmentBrightness";label:"BRIGHTNESS %"}
                    Field{id:contrast;fieldName:"soulAdjustmentContrast";label:"CONTRAST %"}
                    Field{id:hue;fieldName:"soulAdjustmentHue";label:"HUE °";limit:180}
                    Field{id:saturation;fieldName:"soulAdjustmentSaturation";label:"SATURATION %"}
                }
            }
            NeonScrollBar{id:bar;anchors.top:parent.top;anchors.bottom:parent.bottom;anchors.right:parent.right;flickable:fieldScroll;visible:parent.overflow}
        }
        GohuText{text:root.notice;elide:Text.ElideRight;width:parent.width;height:15;font.pixelSize:9;color:Colors.yellow}
        Row{width:parent.width;height:24;spacing:3
            ModeButton{objectName:"soulAdjustmentApply";width:(parent.width-3)/2;height:24;textOnly:true;bordered:true;labelText:"APPLY";onTriggered:root.apply()}
            ModeButton{objectName:"soulAdjustmentCancel";width:(parent.width-3)/2;height:24;textOnly:true;bordered:true;labelText:"CANCEL";onTriggered:root.close()}
        }
    }
}
