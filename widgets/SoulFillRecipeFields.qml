import QtQuick
import "../components"
import "SoulFillLayerPolicy.js" as Fill
Column{
    id:root
    property bool editable:true
    property var inkDraft:null
    spacing:3
    function load(q){
        mode.currentIndex=["solid","gradient","pattern"].indexOf(q.kind);
        a.text=q.colorA.hex;b.text=q.colorB.hex;alphaA.text=String(q.colorA.alpha);alphaB.text=String(q.colorB.alpha);
        angle.text=String(q.angle);pattern.currentIndex=["stripe","checker"].indexOf(q.pattern);cell.text=String(q.size);
    }
    readonly property var value:({version:1,kind:["solid","gradient","pattern"][mode.currentIndex],colorA:{hex:a.text,alpha:Number(alphaA.text)},colorB:{hex:b.text,alpha:Number(alphaB.text)},angle:Number(angle.text),pattern:["stripe","checker"][pattern.currentIndex],size:Number(cell.text)})
    readonly property bool valid:a.valid&&b.valid&&alphaA.valid&&alphaB.valid&&angle.valid&&cell.valid&&Fill.valid(value)
    component Field:Item{
        required property string caption
        required property string inputName
        property alias text:input.text
        property alias validator:input.validator
        readonly property bool valid:input.text.length>0&&input.acceptableInput
        width:parent.width;height:24
        GohuText{width:Math.min(92,parent.width*.42);height:parent.height;text:parent.caption;color:Colors.white;font.pixelSize:10;verticalAlignment:Text.AlignVCenter}
        Rectangle{x:Math.min(92,parent.width*.42);width:parent.width-x;height:parent.height;color:Colors.dark;border.width:1;border.color:input.activeFocus?Colors.yellow:Colors.rose
            ApolloTextInput{id:input;objectName:parent.parent.inputName;anchors.fill:parent;anchors.margins:3;selectByMouse:true;clip:true;color:Colors.white;font.pixelSize:10;verticalAlignment:TextInput.AlignVCenter;enabled:root.editable;maximumLength:7}
        }
    }
    GohuText{text:"EDITABLE FILL PAINT";height:15;width:parent.width;color:Colors.yellow;font.pixelSize:10}
    SoulCanvasCombo{id:mode;objectName:"soulFillRecipeKind";width:parent.width;height:24;model:["Solid","Gradient","Pattern"];enabled:root.editable}
    Field{id:a;caption:"Color A HEX";inputName:"soulFillColorA";validator:RegularExpressionValidator{regularExpression:/^#[0-9a-fA-F]{6}$/}}
    Field{id:alphaA;caption:"Alpha A";inputName:"soulFillAlphaA";validator:IntValidator{bottom:0;top:255}}
    Rectangle{width:parent.width;height:8;color:a.valid?a.text:Colors.dark;opacity:alphaA.valid?Number(alphaA.text)/255:1}
    Field{id:b;caption:"Color B HEX";inputName:"soulFillColorB";visible:mode.currentIndex!==0;validator:RegularExpressionValidator{regularExpression:/^#[0-9a-fA-F]{6}$/}}
    Field{id:alphaB;caption:"Alpha B";inputName:"soulFillAlphaB";visible:mode.currentIndex!==0;validator:IntValidator{bottom:0;top:255}}
    Rectangle{visible:mode.currentIndex!==0;width:parent.width;height:8;color:b.valid?b.text:Colors.dark;opacity:alphaB.valid?Number(alphaB.text)/255:1}
    Field{id:angle;caption:"Angle °";inputName:"soulFillAngle";visible:mode.currentIndex!==0;validator:IntValidator{bottom:0;top:359}}
    SoulCanvasCombo{id:pattern;objectName:"soulFillPattern";visible:mode.currentIndex===2;width:parent.width;height:24;model:["Stripes","Checker"];enabled:root.editable}
    Field{id:cell;caption:"Cell size px";inputName:"soulFillCell";visible:mode.currentIndex===2;validator:IntValidator{bottom:4;top:1024}}
}
