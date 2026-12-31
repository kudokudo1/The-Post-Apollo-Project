import QtQuick
import "../components"

Row{
    id:field
    required property string fieldId
    required property string label
    required property int value
    property string sourceKey:""
    property int minimum:0
    property int maximum:1000000
    signal valueRequested(int value)
    spacing:3;height:25
    objectName:"soulArtboardField_"+fieldId
    onValueChanged:if(!input.activeFocus)input.text=String(value)
    onSourceKeyChanged:input.text=String(value)
    function commit(){if(!input.acceptableInput)return false;const number=Number(input.text);if(!Number.isInteger(number)||number<minimum||number>maximum)return false;valueRequested(number);input.focus=false;input.text=String(field.value);return true;}
    GohuText{width:58;height:parent.height;text:field.label;color:Colors.white;font.pixelSize:9;verticalAlignment:Text.AlignVCenter;elide:Text.ElideRight}
    Rectangle{
        width:Math.max(1,field.width-58-41-6);height:parent.height;color:Colors.black;border.width:1;border.color:input.activeFocus?Colors.yellow:Colors.rose
        ApolloTextInput{
            id:input
            objectName:"soulArtboardInput_"+field.fieldId
            anchors.fill:parent;anchors.margins:3
            text:String(field.value);color:Colors.white;font.pixelSize:10;verticalAlignment:TextInput.AlignVCenter
            selectByMouse:true;clip:true
            validator:IntValidator{bottom:field.minimum;top:field.maximum}
            Accessible.name:field.label
            onAccepted:field.commit()
        }
    }
    ModeButton{
        objectName:"soulArtboardApply_"+field.fieldId
        width:41;height:parent.height;textOnly:true;bordered:false;labelFontSize:9;labelText:"SET"
        enabled:input.acceptableInput
        onTriggered:field.commit()
    }
}
