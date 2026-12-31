import QtQuick
import "../components"
import "../modules/NetworkReadPolicy.js" as NamePolicy

// Ephemeral user-entered PSK. Mounted only for the exact owner's credential
// prompt. No generic prompt/history, clipboard action, or persistence owner.
Item {
    id:pane
    property string documentSelectionRole:"exclude"
    required property var actionOwner
    readonly property bool ready:actionOwner?.needsPassword===true&&actionOwner.validPassword(password.text)
    function submit(){
        if(!ready)return false;
        const value=password.text;
        password.clear();
        return actionOwner.submitPassword(value);
    }
    function cancel(){password.clear();return actionOwner.cancelPassword();}
    Component.onCompleted:password.forceActiveFocus()
    Component.onDestruction:password.clear()
    Rectangle{anchors.fill:parent;color:Colors.dark;border.width:1;border.color:Colors.cyan}
    Flickable{
        id:scroll;anchors.fill:parent;anchors.margins:8;anchors.rightMargin:8+bar.reservedExtent
        clip:true;boundsBehavior:Flickable.StopAtBounds;flickableDirection:Flickable.VerticalFlick
        contentWidth:width;contentHeight:body.implicitHeight
    Column{
        id:body;width:scroll.width;spacing:6
        GohuText{width:parent.width;text:"WI-FI // PASSWORD REQUIRED";font.pixelSize:12;color:Colors.white;wrapMode:Text.Wrap}
        GohuText{width:parent.width;text:NamePolicy.safeObservedName(pane.actionOwner.pendingTarget?.name,"");textFormat:Text.PlainText;font.pixelSize:11;color:Colors.cyan;elide:Text.ElideRight}
        Rectangle{
            width:parent.width;height:30;color:Colors.black;border.width:1;border.color:password.activeFocus?Colors.magenta:Colors.cyan
            TextInput{
                id:password;objectName:"networkWifiPassword"
                anchors.fill:parent;anchors.margins:4;clip:true
                color:Colors.white;font.pixelSize:13;verticalAlignment:TextInput.AlignVCenter
                echoMode:TextInput.Password;maximumLength:256;selectByMouse:false
                inputMethodHints:Qt.ImhHiddenText|Qt.ImhSensitiveData|Qt.ImhNoPredictiveText|Qt.ImhNoAutoUppercase
                Accessible.name:"Wi-Fi password"
                Keys.onReturnPressed:event=>{if(pane.ready)pane.submit();event.accepted=true;}
                Keys.onEscapePressed:event=>{pane.cancel();event.accepted=true;}
            }
        }
        GohuText{
            width:parent.width;text:"NetworkManager may save this password in its existing connection profile. Post Apollo does not keep a copy.";
            font.pixelSize:10;color:Colors.yellow;wrapMode:Text.Wrap
        }
        Row{
            width:parent.width;height:30;spacing:4
            ModeButton{objectName:"networkWifiPasswordCancel";width:(parent.width-4)/2;height:parent.height;textOnly:true;bordered:true;labelText:"CANCEL";onTriggered:pane.cancel()}
            ModeButton{objectName:"networkWifiPasswordJoin";width:(parent.width-4)/2;height:parent.height;textOnly:true;bordered:true;labelText:"CONNECT";interactive:pane.ready;opacity:interactive?1:.45;onTriggered:pane.submit()}
        }
    }
    }
    NeonScrollBar{id:bar;flickable:scroll;geometryHost:pane;barAreaWidth:8;barHandleWidth:5;railWidth:2;railColor:Colors.cyan;handleColor:Colors.rose}
}
