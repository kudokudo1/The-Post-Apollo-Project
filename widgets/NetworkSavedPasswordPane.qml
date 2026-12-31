import QtQuick
import "../components"

Column{
    id:pane
    required property var owner
    required property var profile
    property string documentSelectionRole:"exclude"
    signal submitRequested(string secret)
    spacing:4
    NetworkHashText{width:parent.width;text:"NEW PERSONAL PASSWORD // OLD PASSWORD NEVER READ";font.pixelSize:9;color:Colors.yellow;wrapMode:Text.Wrap}
    Rectangle{width:parent.width;height:28;color:Colors.black;border.width:1;border.color:password.activeFocus?Colors.magenta:Colors.cyan
        ApolloTextInput{id:password;objectName:"networkSavedNewPassword";anchors.fill:parent;anchors.margins:4;color:Colors.white;clip:true;echoMode:TextInput.Password;passwordCharacter:"✦";passwordMaskDelay:0;maximumLength:256;selectByMouse:false;Accessible.name:"New saved Wi-Fi password";
            inputMethodHints:Qt.ImhHiddenText|Qt.ImhSensitiveData|Qt.ImhNoPredictiveText|Qt.ImhNoAutoUppercase}
    }
    NetworkSettingsModeButton{objectName:"networkSavedPasswordApply";width:parent.width;height:28;textOnly:true;bordered:true;labelText:"SAVE NEW PASSWORD";interactive:password.text.length>0&&!pane.owner.busy&&!pane.owner.outcomeUnknown;opacity:interactive?1:.45
        onTriggered:{const secret=password.text;password.clear();pane.submitRequested(secret)}}
    Component.onDestruction:password.clear()
}
