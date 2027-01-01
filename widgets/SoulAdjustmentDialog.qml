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
    width:250;height:Math.min(388,Math.max(150,root.parent?root.parent.Window.height-10:388),fields.implicitHeight+87)
    margins:5;padding:5
    function edit(board,layer){
        if(!board||!Adjustment.isLayer(layer))return false;
        targetBoard=board.id;targetLayer=layer.id;expected=JSON.parse(JSON.stringify(layer.adjustment));
        fields.load(expected);fieldScroll.contentY=0;notice="";open();return true;
    }
    function apply(){
        const v=fields.value;
        if(!fields.valid||!owner.setAdjustment(targetBoard,targetLayer,expected,v)){notice=owner.notice||"INVALID ADJUSTMENT";return false;}close();return true;
    }
    background:Rectangle{color:Colors.black;border.color:Colors.rose;border.width:1;PrismBorderGlow{anchors.fill:parent;compact:true;flameMode:true;strength:.65}}
    Column{
        anchors.fill:parent;spacing:3
        GohuText{text:"ADJUSTMENT";width:parent.width;height:15;color:Colors.yellow;font.pixelSize:11}
        GohuText{text:"Layers below · same group";width:parent.width;height:14;color:Colors.white;font.pixelSize:9}
        Item{
            width:parent.width;height:Math.max(24,parent.height-80)
            readonly property bool overflow:fields.implicitHeight>fieldScroll.height
            Flickable{
                id:fieldScroll;objectName:"soulAdjustmentFieldScroll";anchors.fill:parent;anchors.rightMargin:parent.overflow?bar.reservedExtent:0
                contentWidth:width;contentHeight:fields.implicitHeight;clip:true;boundsBehavior:Flickable.StopAtBounds;flickableDirection:Flickable.VerticalFlick
                SoulAdjustmentFields{id:fields;width:fieldScroll.width;inputPrefix:"soulAdjustment";editable:true}
            }
            NeonScrollBar{id:bar;anchors.top:parent.top;anchors.bottom:parent.bottom;anchors.right:parent.right;flickable:fieldScroll;visible:parent.overflow}
        }
        GohuText{text:root.notice;elide:Text.ElideRight;width:parent.width;height:15;font.pixelSize:9;color:Colors.yellow}
        Row{width:parent.width;height:24;spacing:3
            ModeButton{objectName:"soulAdjustmentApply";width:(parent.width-3)/2;height:24;textOnly:true;bordered:true;labelText:"APPLY";onTriggered:root.apply()}
            SoulCancelButton{objectName:"soulAdjustmentCancel";width:(parent.width-3)/2;height:24;label:"CANCEL";onTriggered:root.close()}
        }
    }
}
