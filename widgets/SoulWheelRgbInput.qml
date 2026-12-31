import QtQuick
import QtQuick.Controls as QQC
import "../components"
// Read/write the existing Soul ink channels. Text is an uncommitted draft
// only while focused; switching slots or Escape discards it.
Rectangle {
    id:root
    required property var draft
    required property string channel
    property bool cmyk:false
    property string boardScope:""
    property string editBoard:""
    readonly property string namePrefix:cmyk?"soulPane3WheelCmyk":"soulPane3WheelRgb"
    readonly property bool stacked:width<22
    readonly property bool editing:input.activeFocus
    readonly property int currentValue:cmyk?draft.cmykValues(boardScope)[channel]:draft.channelValue(channel)
    property string editFront:""
    property string editActive:""
    objectName:namePrefix+"Box_"+channel
    color:Colors.black;border.width:1;border.color:input.activeFocus?Colors.cyan:Colors.rose
    onCurrentValueChanged:if(!input.activeFocus)input.text=String(currentValue)
    onBoardScopeChanged:cancel()
    function cancel(){input.focus=false;input.text=String(currentValue);}
    function commit(){
        if(editFront!==draft.frontSlot||editActive!==draft.activeSlot||editBoard!==boardScope||!/^\d{1,3}$/.test(input.text)){cancel();return false;}
        const value=Number(input.text);input.focus=false;const ok=cmyk?draft.setCmykChannel(boardScope,channel,value):draft.setChannel(channel,value);input.text=String(currentValue);return ok;
    }
    Connections{
        target:root.draft
        function onFrontSlotChanged(){root.cancel();}
        function onActiveSlotChanged(){root.cancel();}
    }
    GohuText{
        width:root.stacked?parent.width:8;height:root.stacked?8:parent.height;anchors.left:parent.left;anchors.leftMargin:root.stacked?0:1;anchors.top:parent.top
        horizontalAlignment:root.stacked?Text.AlignHCenter:Text.AlignLeft
        font.pixelSize:8;text:root.channel.toUpperCase();color:Colors.white;verticalAlignment:Text.AlignVCenter
    }
    TextInput{
        id:input
        objectName:root.namePrefix+"Input_"+root.channel
        anchors.left:parent.left;anchors.leftMargin:root.stacked?1:8;anchors.right:parent.right;anchors.rightMargin:1
        anchors.top:parent.top;anchors.topMargin:root.stacked?8:0;anchors.bottom:parent.bottom
        text:String(root.currentValue);color:Colors.white;font.pixelSize:root.width<28?8:9
        selectionColor:Colors.magenta;selectedTextColor:Colors.black
        selectByMouse:true;activeFocusOnTab:root.visible;clip:true
        horizontalAlignment:Text.AlignRight;verticalAlignment:Text.AlignVCenter
        maximumLength:3;inputMethodHints:Qt.ImhDigitsOnly
        validator:RegularExpressionValidator{regularExpression:/^[0-9]{0,3}$/}
        Accessible.name:"Edit "+({"r":"Red","g":"Green","b":"Blue","c":"Cyan","m":"Magenta","y":"Yellow","k":"Black"}[root.channel])+(root.cmyk?" CMYK (0–100%)":" RGB (0–255)")
        onActiveFocusChanged:{
            if(activeFocus){root.editFront=root.draft.frontSlot;root.editActive=root.draft.activeSlot;root.editBoard=root.boardScope;text=String(root.currentValue);selectAll();}
            else text=String(root.currentValue);
        }
        Keys.onReturnPressed:event=>{root.commit();event.accepted=true;}
        Keys.onEnterPressed:event=>{root.commit();event.accepted=true;}
        Keys.onEscapePressed:event=>{root.cancel();event.accepted=true;}
    }
    QQC.ToolTip.visible:input.activeFocus&&root.cmyk
    QQC.ToolTip.text:"CMYK device intent · 0–100% · RGB preview"
    MouseArea{anchors.fill:parent;visible:!input.activeFocus;acceptedButtons:Qt.LeftButton;cursorShape:Qt.IBeamCursor
        onClicked:{input.forceActiveFocus();input.selectAll();}
    }
}
