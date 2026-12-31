import QtQuick
import "../components"

Item{
    id:pane
    required property var owner
    property string documentSelectionRole:"exclude"
    property string security:"wpa-psk"
    property string device:""
    property bool confirmSwitch:false
    readonly property var readyDevices:owner.devices.filter(d=>d.ready)
    readonly property var target:readyDevices.find(d=>d.path===device)??null
    readonly property bool protectedNetwork:["wpa-psk","sae"].includes(security)
    readonly property bool valid:!!ssid.text.trim()&&(!protectedNetwork||password.text.length>0)
    signal cancel()
    Component.onCompleted:if(readyDevices.length===1)device=readyDevices[0].path
    Component.onDestruction:password.clear()
    function submit(connect){
        if(!valid||owner.busy||owner.outcomeUnknown||(connect&&!target))return
        if(connect&&target.active&&!confirmSwitch){confirmSwitch=true;return}
        const secret=protectedNetwork?password.text:""
        password.clear()
        owner.createHidden(ssid.text,security,secret,connect,connect?device:"")
    }
    Rectangle{anchors.fill:parent;color:Colors.dark;border.width:1;border.color:Colors.cyan}
    Flickable{
        id:scroll;objectName:"networkHiddenScroll";anchors.fill:parent;anchors.margins:6;anchors.rightMargin:6+rail.reservedExtent;clip:true;contentWidth:width;contentHeight:column.implicitHeight
        boundsBehavior:Flickable.StopAtBounds
        Column{
            id:column;width:scroll.width;spacing:4
            NetworkHashText{width:parent.width;text:"HIDDEN WI-FI // EXACT NETWORK NAME";font.pixelSize:11;color:Colors.cyan}
            Rectangle{width:parent.width;height:29;color:Colors.black;border.width:1;border.color:ssid.activeFocus?Colors.magenta:Colors.cyan
                ApolloTextInput{id:ssid;objectName:"networkHiddenSsid";anchors.fill:parent;anchors.margins:4;color:Colors.white;clip:true;maximumLength:32;selectByMouse:true;Accessible.name:"Hidden Wi-Fi network name";onTextEdited:pane.confirmSwitch=false}
            }
            NetworkHashText{width:parent.width;text:"SECURITY";font.pixelSize:10;color:Colors.cyan}
            Row{
                width:parent.width;height:27;spacing:3
                Repeater{
                    model:[{id:"open",label:"OPEN"},{id:"wpa-psk",label:"WPA2"},{id:"sae",label:"WPA3"},{id:"owe",label:"OWE"}]
                    ModeButton{required property var modelData;objectName:"networkHiddenSecurity_"+modelData.id;width:(parent.width-9)/4;height:parent.height;textOnly:true;bordered:true;labelFontSize:9;labelText:modelData.label;selected:pane.security===modelData.id
                        onTriggered:{pane.security=modelData.id;password.clear();pane.confirmSwitch=false}}
                }
            }
            NetworkHashText{visible:pane.protectedNetwork;width:parent.width;text:"PASSWORD // NETWORKMANAGER MAY SAVE IT";font.pixelSize:9;color:Colors.yellow;wrapMode:Text.Wrap}
            Rectangle{visible:pane.protectedNetwork;width:parent.width;height:29;color:Colors.black;border.width:1;border.color:password.activeFocus?Colors.magenta:Colors.cyan
                ApolloTextInput{id:password;objectName:"networkHiddenPassword";anchors.fill:parent;anchors.margins:4;color:Colors.white;clip:true;echoMode:TextInput.Password;maximumLength:256;selectByMouse:false;Accessible.name:"Hidden Wi-Fi password";
                    inputMethodHints:Qt.ImhHiddenText|Qt.ImhSensitiveData|Qt.ImhNoPredictiveText|Qt.ImhNoAutoUppercase;onTextEdited:pane.confirmSwitch=false}
            }
            NetworkHashText{width:parent.width;text:"CHOOSE WI-FI ADAPTER";font.pixelSize:9;color:Colors.cyan}
            Repeater{model:pane.readyDevices;ModeButton{required property var modelData;width:parent.width;height:27;textOnly:true;bordered:true;labelText:modelData.name+(modelData.active?" // CURRENT CONNECTION":"");selected:pane.device===modelData.path;onTriggered:{pane.device=modelData.path;pane.confirmSwitch=false}}}
            ModeButton{objectName:"networkHiddenSave";width:parent.width;height:29;textOnly:true;bordered:true;labelText:"SAVE PROFILE ONLY";interactive:pane.valid&&!pane.owner.busy&&!pane.owner.outcomeUnknown;opacity:interactive?1:.45;onTriggered:pane.submit(false)}
            ModeButton{objectName:"networkHiddenConnect";width:parent.width;height:29;textOnly:true;bordered:true;labelText:pane.confirmSwitch?"CONFIRM SWITCH TO HIDDEN NETWORK":"SAVE & CONNECT";interactive:pane.valid&&!!pane.target&&!pane.owner.busy&&!pane.owner.outcomeUnknown;opacity:interactive?1:.45;onTriggered:pane.submit(true)}
            ModeButton{objectName:"networkHiddenCancel";width:parent.width;height:28;textOnly:true;bordered:true;labelText:"CANCEL";interactive:!pane.owner.busy;onTriggered:{password.clear();pane.cancel()}}
        }
    }
    NeonScrollBar{id:rail;flickable:scroll;geometryHost:pane;visible:scroll.contentHeight>scroll.height}
}
