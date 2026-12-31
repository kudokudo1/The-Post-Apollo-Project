import QtQuick
import "../components"

// Inline credential editor for the exact selected network. Its secret lives
// only in this masked TextInput, which clears immediately on submit or unmount.
Item {
    id:pane
    property string documentSelectionRole:"exclude"
    required property var actionOwner
    implicitHeight:body.implicitHeight+10
    readonly property bool ready:actionOwner?.needsPassword===true&&actionOwner.validPassword(password.text)
    function submit(){if(!ready)return false;const value=password.text;password.clear();return actionOwner.submitPassword(value);}
    function cancel(){password.clear();return actionOwner.cancelPassword();}
    Component.onCompleted:password.forceActiveFocus()
    Component.onDestruction:password.clear()
    Rectangle{anchors.fill:parent;color:Colors.black;border.width:1;border.color:Colors.cyan}
    Column{
        id:body;anchors{left:parent.left;right:parent.right;top:parent.top;margins:5}spacing:4
        NetworkHashText{width:parent.width;text:"PASSWORD // "+pane.actionOwner.securityLabel(pane.actionOwner.pendingTarget);font.pixelSize:10;color:Colors.cyan;textFormat:Text.PlainText;elide:Text.ElideRight}
        Rectangle{
            width:parent.width;height:27;color:Colors.dark;border.width:1;border.color:password.activeFocus?Colors.magenta:Colors.cyan
            ApolloTextInput{
                id:password;objectName:"networkWifiPassword";anchors.fill:parent;anchors.margins:4;clip:true
                color:Colors.white;font.pixelSize:12;verticalAlignment:TextInput.AlignVCenter;echoMode:TextInput.Password;passwordCharacter:"✦";passwordMaskDelay:0;maximumLength:256;selectByMouse:false
                inputMethodHints:Qt.ImhHiddenText|Qt.ImhSensitiveData|Qt.ImhNoPredictiveText|Qt.ImhNoAutoUppercase
                Accessible.name:"Wi-Fi password"
                Keys.onReturnPressed:event=>{if(pane.ready)pane.submit();event.accepted=true;}
                Keys.onEscapePressed:event=>{pane.cancel();event.accepted=true;}
            }
        }
        NetworkHashText{width:parent.width;text:"NetworkManager may save this password. No Post Apollo copy.";font.pixelSize:9;color:Colors.yellow;wrapMode:Text.Wrap}
        Row{
            width:parent.width;height:26;spacing:4
            ActionButton{objectName:"networkWifiPasswordCancel";width:(parent.width-4)/2;height:parent.height;label:"CANCEL";accentColor:Colors.red;hoverForegroundColor:Colors.white;keyboardSelectedForegroundColor:Colors.white;washSafePerimeter:true;perimeterGlowEnabled:true;wideGlowEnabled:false;acceptedButtons:Qt.LeftButton;onTriggered:pane.cancel()}
            ModeButton{objectName:"networkWifiPasswordJoin";width:(parent.width-4)/2;height:parent.height;textOnly:true;bordered:true;labelText:"CONNECT";interactive:pane.ready;opacity:interactive?1:.45;onTriggered:pane.submit()}
        }
    }
}
