import QtQuick
import QtQuick.Controls as Controls
import "../components"
import "SoulHalftonePolicy.js" as Tone

Controls.Popup{
    id:root
    objectName:"soulHalftoneDialog"
    required property var owner
    property string targetBoard:""
    property string targetLayer:""
    property var expected:null
    property var value:Tone.defaults()
    property string notice:""
    width:232;height:242;margins:4;padding:5
    closePolicy:Controls.Popup.CloseOnEscape|Controls.Popup.CloseOnPressOutside
    function edit(board,layer){
        if(!board||layer?.storageType!=="halftone"||!Tone.normalize(layer.halftoneRecipe))return false;
        targetBoard=board.id;targetLayer=layer.id;expected=JSON.parse(JSON.stringify(layer.halftoneRecipe));value=JSON.parse(JSON.stringify(expected));notice="";open();return true;
    }
    function changed(key,val){const n=Object.assign({},value);n[key]=val;value=n;}
    function apply(){if(!owner.setHalftoneRecipe(targetBoard,targetLayer,expected,value)){notice=owner.notice;return false;}close();return true;}
    background:Rectangle{color:Colors.black;border.color:Colors.rose;border.width:1;PrismBorderGlow{anchors.fill:parent;compact:true;flameMode:true;strength:.65}}
    Column{
        anchors.fill:parent;spacing:3
        GohuText{width:parent.width;height:16;text:"HALFTONE LAYER";color:Colors.yellow;font.pixelSize:11}
        GohuText{width:parent.width;height:13;text:"Logical-space dots · raw coverage retained";color:Colors.white;font.pixelSize:9;elide:Text.ElideRight}
        Repeater{
            model:[{key:"spacing",label:"DOT SPACING",min:3,max:64,unit:" px"},{key:"size",label:"DOT SIZE",min:25,max:200,unit:"%"},{key:"angle",label:"SCREEN ANGLE",min:0,max:179,unit:"°"}]
            Column{
                required property var modelData
                width:parent.width;spacing:1
                GohuText{width:parent.width;height:13;text:parent.modelData.label+" · "+root.value[parent.modelData.key]+parent.modelData.unit;color:Colors.cyan;font.pixelSize:10}
                SelectorSlider{
                    objectName:"soulHalftone_"+parent.modelData.key;width:parent.width;height:21
                    selectorProfile:"step";horizontalLayout:true;showIndexReadout:false;responsiveHardware:true;responsiveThumbMinLength:9
                    minimumValue:parent.modelData.min;maximumValue:parent.modelData.max;valueStep:1;currentValue:root.value[parent.modelData.key];accentColor:Colors.cyan
                    onValueRequested:n=>root.changed(parent.modelData.key,Math.round(n))
                }
            }
        }
        Row{width:parent.width;height:24;spacing:2
            Repeater{
                model:["circle","square","diamond"]
                ModeButton{required property string modelData;objectName:"soulHalftoneShape_"+modelData;width:(parent.width-4)/3;height:24;textOnly:true;labelText:modelData.toUpperCase();labelFontSize:9;selected:root.value.shape===modelData;onTriggered:root.changed("shape",modelData)}
            }
        }
        GohuText{width:parent.width;height:15;text:root.notice||"BLACK=LARGER DOTS • WHITE=ERASE";font.pixelSize:9;color:root.notice?Colors.yellow:Colors.white;elide:Text.ElideRight}
        Row{width:parent.width;height:24;spacing:2
            ModeButton{objectName:"soulHalftoneApply";width:(parent.width-2)/2;height:24;textOnly:true;labelText:"APPLY";onTriggered:root.apply()}
            ModeButton{objectName:"soulHalftoneCancel";width:(parent.width-2)/2;height:24;textOnly:true;labelText:"CANCEL";onTriggered:root.close()}
        }
    }
}
