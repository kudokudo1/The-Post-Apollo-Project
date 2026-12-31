import QtQuick
import "../components"

// One real saved Wi-Fi security selector. EAP modes reuse the existing
// certificate/identity editor, while personal/LEAP credentials remain local.
Column {
    id:root
    property string documentSelectionRole:"exclude"
    required property var profile
    required property var owner
    property bool otherDraftDirty:false
    readonly property var info:profile?.securityDetails?.wifi??null
    readonly property string originalMode:info?.mode??""
    property string mode:""
    property bool reveal:false
    property bool confirmed:false
    readonly property bool eap:["wpa-eap","dynamic-wep"].includes(mode)
    readonly property bool passwordNeeded:["wpa-psk","sae","leap"].includes(mode)
    readonly property bool ready:info?.editable===true&&!owner.busy&&!owner.outcomeUnknown&&!otherDraftDirty
    readonly property bool dirty:mode!==originalMode||password.text.length>0||(mode==="leap"&&username.text!==(info?.identity??""))
    readonly property var rows:[
        {id:"none",label:"None"},{id:"leap",label:"LEAP"},{id:"dynamic-wep",label:"Dynamic WEP"},
        {id:"wpa-psk",label:"WPA/WPA2/WPA3 Personal"},{id:"wpa-eap",label:"WPA/WPA2 Enterprise"},
        {id:"sae",label:"WPA3 Personal"},{id:"owe",label:"Enhanced Open"}
    ].concat(originalMode==="unsupported"?[{id:"unsupported",label:"Advanced security (read only)"}]:[])
    spacing:4
    function clearSecrets(){password.clear();reveal=false;confirmed=false}
    function reset(){mode=originalMode;username.text=info?.identity??"";clearSecrets()}
    onProfileChanged:Qt.callLater(reset)
    onVisibleChanged:if(!visible){clearSecrets();mode=originalMode;username.text=info?.identity??""}
    Component.onCompleted:reset()
    Component.onDestruction:clearSecrets()
    function selectMode(value){if(!ready||value===mode)return;clearSecrets();mode=value;username.text=value==="leap"&&originalMode==="leap"?(info?.identity??""):""}
    function request(){
        if(!ready||eap||!dirty||!rows.some(r=>r.id===mode)||mode==="unsupported")return null
        if(mode==="leap"&&!username.text.trim())return null
        if(passwordNeeded&&mode!==originalMode&&!password.text.length)return null
        let d={mode:mode};if(mode!==originalMode)d.confirmReplace=true
        if(mode==="leap")d.identity=username.text
        if(passwordNeeded&&password.text.length)d.password=password.text
        return d
    }
    function save(){const d=request();if(!d)return;if(mode!==originalMode&&!confirmed){confirmed=true;return}
        if(owner.applyWifiSecurity(profile,d))clearSecrets()
    }
    NetworkHashText{width:parent.width;text:"SECURITY TYPE";font.pixelSize:10;color:Colors.cyan}
    SoulCanvasCombo{objectName:"networkWifiSecurityTypeCombo";width:parent.width;height:29;implicitWidth:parent.width;model:root.rows;textRole:"label";currentIndex:root.rows.findIndex(r=>r.id===root.mode);enabled:root.ready;onActivated:i=>root.selectMode(root.rows[i].id)}
    NetworkHashText{visible:!!root.info&&!root.ready;width:parent.width;text:root.info?.reason||"Save other profile changes first.";font.pixelSize:10;color:Colors.cyan;wrapMode:Text.Wrap}
    NetworkHashText{visible:["leap","dynamic-wep"].includes(root.mode);width:parent.width;text:"LEGACY SECURITY // Weak encryption; only use for networks requiring this mode.";font.pixelSize:9;color:Colors.yellow;wrapMode:Text.Wrap}
    NetworkHashText{visible:root.mode==="leap";width:parent.width;text:"USERNAME";font.pixelSize:9;color:Colors.cyan}
    Rectangle{visible:root.mode==="leap";width:parent.width;height:28;color:Colors.black;border.width:1;border.color:username.activeFocus?Colors.magenta:Colors.rose
        ApolloTextInput{id:username;objectName:"networkWifiSecurityUsername";anchors.fill:parent;anchors.margins:4;color:Colors.white;clip:true;maximumLength:256;enabled:root.ready;onTextEdited:root.confirmed=false}
    }
    NetworkHashText{visible:root.passwordNeeded;width:parent.width;text:root.originalMode===root.mode?"NEW PASSWORD (BLANK KEEPS SAVED)":"PASSWORD";font.pixelSize:9;color:Colors.cyan}
    Rectangle{visible:root.passwordNeeded;width:parent.width;height:28;color:Colors.black;border.width:1;border.color:password.activeFocus?Colors.magenta:Colors.rose
        ApolloTextInput{id:password;objectName:"networkWifiSecurityPassword";anchors.fill:parent;anchors.margins:4;color:Colors.white;clip:true;maximumLength:1024;enabled:root.ready;selectByMouse:false
            echoMode:root.reveal?TextInput.Normal:TextInput.Password;passwordCharacter:"✦";passwordMaskDelay:0
            inputMethodHints:Qt.ImhHiddenText|Qt.ImhSensitiveData|Qt.ImhNoPredictiveText|Qt.ImhNoAutoUppercase
            Accessible.name:"New Wi-Fi password";onTextEdited:root.confirmed=false}
    }
    ModeButton{visible:root.passwordNeeded;objectName:"networkWifiSecurityShowPassword";width:Math.min(parent.width,132);height:23;textOnly:true;bordered:true;selected:root.reveal;labelText:(root.reveal?"[✓] ":"[ ] ")+"Show Password";labelFontSize:9;interactive:root.ready;onTriggered:root.reveal=!root.reveal}
    NetworkHashText{visible:root.confirmed;width:parent.width;text:"CONFIRM REPLACING SECURITY ON THIS EXACT SAVED PROFILE";font.pixelSize:9;color:Colors.yellow;wrapMode:Text.Wrap}
    ModeButton{visible:!root.eap&&root.info?.editable===true;objectName:"networkWifiSecuritySave";width:parent.width;height:30;textOnly:true;bordered:true;labelText:root.confirmed?"CONFIRM SECURITY CHANGE":"SAVE WI-FI SECURITY";interactive:root.request()!==null;opacity:interactive?1:.45;onTriggered:root.save()}
}
