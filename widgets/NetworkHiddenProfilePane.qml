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
    readonly property bool enterpriseNetwork:security==="wpa-eap"
    readonly property bool valid:!!ssid.text.trim()&&(!protectedNetwork||password.text.length>0)&&(!enterpriseNetwork||enterpriseLoader.item?.request()!==null&&!!enterpriseLoader.item)
    signal cancel()
    Component.onCompleted:if(readyDevices.length===1)device=readyDevices[0].path
    Component.onDestruction:password.clear()
    function submit(connect){
        if(!valid||owner.busy||owner.outcomeUnknown||(connect&&!target))return
        if(connect&&target.active&&!confirmSwitch){confirmSwitch=true;return}
        const secret=protectedNetwork?password.text:""
        password.clear()
        const draft=enterpriseNetwork?enterpriseLoader.item?.request():null;
        enterpriseLoader.item?.clearSecrets();owner.createHidden(ssid.text,security,secret,connect,connect?device:"",draft)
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
                    model:[{id:"open",label:"OPEN"},{id:"wpa-psk",label:"WPA2"},{id:"sae",label:"WPA3"},{id:"owe",label:"OWE"},{id:"wpa-eap",label:"EAP"}]
                    NetworkSettingsModeButton{required property var modelData;objectName:"networkHiddenSecurity_"+modelData.id;width:(parent.width-12)/5;height:parent.height;textOnly:true;bordered:true;preferredLabelFontSize:9;labelText:modelData.label;selected:pane.security===modelData.id;interactive:modelData.id!=="wpa-eap"||!!pane.owner.enterpriseTemplate
                        onTriggered:{pane.security=modelData.id;password.clear();pane.confirmSwitch=false}}
                }
            }
            NetworkHashText{visible:pane.protectedNetwork;width:parent.width;text:"PASSWORD // NETWORKMANAGER MAY SAVE IT";font.pixelSize:9;color:Colors.yellow;wrapMode:Text.Wrap}
            Rectangle{visible:pane.protectedNetwork;width:parent.width;height:29;color:Colors.black;border.width:1;border.color:password.activeFocus?Colors.magenta:Colors.cyan
                ApolloTextInput{id:password;objectName:"networkHiddenPassword";anchors.fill:parent;anchors.margins:4;color:Colors.white;clip:true;echoMode:TextInput.Password;passwordCharacter:"✦";passwordMaskDelay:0;maximumLength:256;selectByMouse:false;Accessible.name:"Hidden Wi-Fi password";
                    inputMethodHints:Qt.ImhHiddenText|Qt.ImhSensitiveData|Qt.ImhNoPredictiveText|Qt.ImhNoAutoUppercase;onTextEdited:pane.confirmSwitch=false}
            }
            Loader{id:enterpriseLoader;width:parent.width;active:pane.enterpriseNetwork;sourceComponent:NetworkEnterpriseSettings{width:enterpriseLoader.width;profile:pane.owner.enterpriseTemplate;owner:pane.owner;creating:true;wifiSecurityTarget:"wpa-eap"}}
            NetworkHashText{width:parent.width;text:"CHOOSE WI-FI ADAPTER";font.pixelSize:9;color:Colors.cyan}
            Repeater{model:pane.readyDevices;NetworkSettingsModeButton{required property var modelData;width:parent.width;height:27;textOnly:true;bordered:true;labelText:modelData.name+(modelData.active?" // CURRENT CONNECTION":"");selected:pane.device===modelData.path;onTriggered:{pane.device=modelData.path;pane.confirmSwitch=false}}}
            NetworkSettingsModeButton{objectName:"networkHiddenSave";width:parent.width;height:29;textOnly:true;bordered:true;labelText:"SAVE PROFILE ONLY";interactive:pane.valid&&!pane.owner.busy&&!pane.owner.outcomeUnknown;opacity:interactive?1:.45;onTriggered:pane.submit(false)}
            NetworkSettingsModeButton{objectName:"networkHiddenConnect";width:parent.width;height:29;textOnly:true;bordered:true;labelText:pane.confirmSwitch?"CONFIRM SWITCH TO HIDDEN NETWORK":"SAVE & CONNECT";interactive:pane.valid&&!!pane.target&&!pane.owner.busy&&!pane.owner.outcomeUnknown;opacity:interactive?1:.45;onTriggered:pane.submit(true)}
            NetworkSettingsModeButton{objectName:"networkHiddenCancel";width:parent.width;height:28;textOnly:true;bordered:true;labelText:"CANCEL";interactive:!pane.owner.busy;onTriggered:{password.clear();pane.cancel()}}
        }
    }
    NeonScrollBar{id:rail;flickable:scroll;geometryHost:pane;visible:scroll.contentHeight>scroll.height}
}
