import QtQuick
import Quickshell
import Quickshell.Io
import "../components"

// Separate, explicit transaction. Password fields are never hydrated from a
// profile receipt, and are cleared on dispatch, tab departure and profile change.
Column {
    id: root
    required property var profile
    required property var owner
    property bool otherDraftDirty:false
    property bool creating:false
    // External Wi-Fi security selector owns the mode; Ethernet keeps its
    // existing 802.1X enable/disable control and exact transaction.
    property string wifiSecurityTarget:""
    property bool macsecUseEap:false
    signal cancelMacsecMode()
    readonly property bool macsec:profile?.type==="macsec"
    readonly property bool macsecModeChanged:macsec&&macsecUseEap&&profile?.macsec?.mode===0
    readonly property bool wifiOuter:wifiSecurityTarget!==""
    readonly property bool wifiEap:["wpa-eap","dynamic-wep"].includes(wifiSecurityTarget)
    readonly property bool wifiModeChanged:wifiOuter&&wifiSecurityTarget!==profile?.securityDetails?.wifi?.mode
    readonly property var e:profile?.securityDetails?.enterprise??null
    readonly property bool originalEnabled:e?.enabled===true&&!wifiModeChanged&&!macsecModeChanged
    readonly property bool supported:wifiOuter?profile?.securityDetails?.wifi?.editable===true&&wifiEap:e?.editable===true&&(!macsec||profile?.macsec?.mode===1||macsecUseEap)
    readonly property bool ready:supported&&!owner.busy&&!owner.outcomeUnknown&&!otherDraftDirty
    property bool wanted:false
    property string method:""
    property string inner:""
    property string replacement:""
    property bool systemCa:false
    property string fastMode:"2"
    property bool reveal:false
    property bool touched:false
    property bool confirmed:false
    property string notice:""
    property var fileTarget:null
    property var fileReceipt:null
    property string fileKind:""
    property string fileOutput:""
    property string fileFrame:""
    property bool fileExited:false
    property bool fileOutputSeen:false
    property bool fileExitOk:false
    readonly property bool choosingFile:!!fileTarget
    readonly property bool dirty:touched&&(!wifiOuter||wifiEap)
    readonly property bool sameMethod:originalEnabled&&method===e?.method
    readonly property bool tunnel:["ttls","peap","fast"].includes(method)
    readonly property bool trust:method==="tls"||tunnel
    readonly property bool wifi:profile?.type==="wifi"
    readonly property var methods:[{id:"",label:"Select authentication"}].concat([
        {id:"md5",label:"MD5"},{id:"tls",label:"TLS"},{id:"pwd",label:"PWD"},{id:"fast",label:"FAST"},{id:"ttls",label:"Tunneled TLS (TTLS)"},{id:"peap",label:"Protected EAP (PEAP)"}
    ].filter(m=>(wifiSecurityTarget!=="wpa-eap"||m.id!=="md5")&&(e?.availableMethods?.includes(m.id)||wifiSecurityTarget==="dynamic-wep"&&m.id==="md5")))
    readonly property var innerRows:[{id:"",label:"Select inner authentication"}].concat((e?.phase2Options?.[method]?.auth??[]).map(v=>({id:"auth:"+v,label:v.toUpperCase()})),(e?.phase2Options?.[method]?.eap??[]).map(v=>({id:"eap:"+v,label:"EAP "+v.toUpperCase()})))
    spacing:5
    function cancelPicker(){if(CredenzaFilePicker.owns(root))CredenzaFilePicker.cancel(root,false);fileTarget=null;fileReceipt=null;fileOutput="";fileFrame="";fileDeadline.stop();if(filePicker.running)filePicker.running=false}
    function fileIdentity(){return profile?profile.id+"|"+profile.path+"|"+profile.version+"|"+profile.owner:null}
    function chooseFile(target,kind){
        if(!ready||choosingFile||filePicker.running||!visible)return false;
        const titles={ca:"SELECT CA CERTIFICATE",client:"SELECT CLIENT CERTIFICATE",key:"SELECT PRIVATE KEY",pac:"SELECT EAP-FAST PAC FILE"};
        if(!titles[kind])return false;
        fileTarget=target;fileKind=kind;fileReceipt=fileIdentity();fileOutput="";fileExited=false;fileOutputSeen=false;fileExitOk=false;fileDeadline.restart();
        const identity=fileReceipt;
        const admitted=CredenzaFilePicker.request(root,{mode:"file",title:titles[kind],extensions:[]},
            urls=>{
                if(fileTarget!==target||identity!==fileIdentity()||!visible||!target.visible||!ready){cancelPicker();return;}
                fileFrame=JSON.stringify({uri:urls[0]})+"\n";filePicker.running=true;
            },()=>{cancelPicker();notice="FILE SELECTION CANCELLED";});
        if(!admitted){cancelPicker();notice="FILE PICKER UNAVAILABLE";}
        return admitted;
    }
    function finishFile(){if(!choosingFile||!fileExited||!fileOutputSeen)return;const target=fileTarget,identity=fileReceipt;let result=null;try{result=JSON.parse(fileOutput)}catch(_){};const ok=fileExitOk;cancelPicker();if(!visible||identity!==fileIdentity()||!target.visible)return;if(!ok||result?.ok!==true){notice=result?.code==="CANCELLED"?"FILE SELECTION CANCELLED":"LOCAL FILE SELECTION REFUSED";return;}if(typeof result.path!=="string"||!result.path.startsWith("/")||result.path.length>4096){notice="LOCAL FILE REFUSED";return;}target.text=result.path;change();notice="LOCAL FILE SELECTED // REVIEW AND SAVE";}
    Timer{id:fileDeadline;interval:180000;repeat:false;onTriggered:{root.cancelPicker();root.notice="FILE SELECTION TIMED OUT"}}
    Process{id:filePicker;objectName:"networkEnterpriseSelectionWorker";command:["/usr/bin/python3","-B",Quickshell.shellPath("scripts/network/enterprise_file_picker.py"),root.fileKind,"--inspect-stdin"];stdinEnabled:true;onStarted:{if(root.fileFrame){write(root.fileFrame);root.fileFrame="";}else running=false;}stdout:StdioCollector{onStreamFinished:{if(root.choosingFile){root.fileOutput=text;root.fileOutputSeen=true;root.finishFile()}}}
        onExited:(code,status)=>{if(root.choosingFile){root.fileExitOk=code===0&&status===0;root.fileExited=true;root.finishFile()}}}
    function clearSecrets(){password.text="";keyPassword.text="";reveal=false;confirmed=false}
    function reset(){
        cancelPicker();wanted=macsec?(profile?.macsec?.mode===1||macsecUseEap):wifiOuter?wifiEap:originalEnabled;method=wifiModeChanged||macsecModeChanged?"":e?.method??"";inner=e?.phase2Auth?"auth:"+e.phase2Auth:e?.phase2Eap?"eap:"+e.phase2Eap:"";
        systemCa=e?.systemCaCerts===true;fastMode=e?.fastProvisioning==="0"?"0":"2";replacement="";
        username.text=e?.identity??"";anonymous.text=e?.anonymousIdentity??"";domain.text=e?.domainSuffixMatch??"";exactDomain.text=e?.domainMatch??"";
        ca.text="";cert.text="";key.text="";pac.text="";clearSecrets();touched=macsecModeChanged||wifiOuter&&wifiEap&&wifiModeChanged;notice="";
    }
    onProfileChanged:Qt.callLater(reset)
    onWifiSecurityTargetChanged:Qt.callLater(reset)
    onMacsecUseEapChanged:Qt.callLater(reset)
    onVisibleChanged:if(!visible){cancelPicker();if(!creating)clearSecrets();else reveal=false}
    Component.onDestruction:cancelPicker()
    Component.onCompleted:reset()
    function change(){touched=true;confirmed=false;notice=""}
    function chooseMethod(v){if(v===method)return;cancelPicker();method=v;inner="";ca.text="";cert.text="";key.text="";pac.text="";clearSecrets();change()}
    function request(){
        if(!ready||otherDraftDirty||!dirty||choosingFile)return null;
        if(!wanted){
            if(!originalEnabled)return null;
            let d={enabled:false,confirmDisable:true};
            if(wifi){if(!replacement)return null;d.replacementSecurity=replacement;if(["wpa-psk","sae"].includes(replacement)){if(!password.text.trim())return null;d.password=password.text}}
            return d
        }
        if(!method||!methods.some(m=>m.id===method)||!username.text.trim())return null;
        let d={enabled:true,method:method,identity:username.text.trim()};
        if(wifi&&!originalEnabled)d.confirmReplaceSecurity=true;
        if(macsecModeChanged){d.macsecUseEap=true;d.confirmReplaceSecurity=true;}
        if(method!=="tls"){
            if(!sameMethod&&!password.text.trim())return null;
            if(password.text.length)d.password=password.text;
        }
        if(trust){
            d.systemCaCerts=systemCa;
            if(ca.text.length)d.caCertPath=ca.text;
            if(!systemCa&&!d.caCertPath&&!(sameMethod&&e?.caCertConfigured))return null;
            if(!domain.text.trim()&&!exactDomain.text.trim())return null;
            d.domainSuffixMatch=domain.text.trim();d.domainMatch=exactDomain.text.trim();
        }
        if(tunnel){
            d.anonymousIdentity=anonymous.text.trim();
            if(!inner||!innerRows.some(r=>r.id===inner))return null;
            d.phase2Auth=inner.startsWith("auth:")?inner.slice(5):"";
            d.phase2Eap=inner.startsWith("eap:")?inner.slice(4):"";
        }
        if(method==="tls"){
            if(cert.text.length)d.clientCertPath=cert.text;
            if(key.text.length)d.privateKeyPath=key.text;
            if(keyPassword.text.length||d.privateKeyPath&&sameMethod)d.privateKeyPassword=keyPassword.text;
            if(!d.privateKeyPath&&!(sameMethod&&e?.privateKeyConfigured))return null;
            if(!d.clientCertPath&&!(sameMethod&&e?.clientCertConfigured)&&!(/\.(p12|pfx)$/i.test(key.text)))return null;
        }
        if(method==="fast"){
            d.fastProvisioning=fastMode;
            if(pac.text.length)d.pacFile=pac.text;
            if(fastMode==="0"&&!d.pacFile&&!(sameMethod&&e?.pacConfigured))return null;
        }
        return d
    }
    readonly property bool needsConfirmation:macsecModeChanged||(!wanted&&originalEnabled)||(wanted&&wifi&&!originalEnabled)
    function save(){
        const d=request();if(!d)return;
        if(needsConfirmation&&!confirmed){confirmed=true;return;}
        if((wifiOuter?owner.applyWifiSecurity(profile,{mode:wifiSecurityTarget,enterprise:d,confirmReplace:wifiModeChanged}):owner.applyEnterprise(profile,d))){clearSecrets();notice="SECURITY CHANGE SUBMITTED // AWAITING EXACT PROFILE READBACK";}
    }
    NetworkHashText {width:parent.width;visible:!root.supported;text:root.e?.reason||"802.1X editing is not supported for this profile. Existing settings are preserved.";font.pixelSize:10;color:Colors.cyan;wrapMode:Text.Wrap;textFormat:Text.PlainText}
    Toggle {visible:!root.wifiOuter&&!root.macsec;objectName:"networkEnterpriseMaster";width:parent.width;caption:"Use 802.1X security for this connection";checked:root.wanted;enabled:root.ready;onTriggered:{root.wanted=!root.wanted;root.clearSecrets();root.change()}}
    Column {
        width:parent.width;visible:root.wanted&&root.supported;spacing:5
        Choice {objectName:"networkEnterpriseMethod";width:parent.width;caption:"AUTHENTICATION";rows:root.methods;value:root.method;onChosen:v=>root.chooseMethod(v)}
        Field {id:username;objectName:"networkEnterpriseUsername";width:parent.width;caption:"USERNAME / IDENTITY";maxLength:256}
        Field {id:anonymous;objectName:"networkEnterpriseAnonymous";width:parent.width;visible:root.tunnel;caption:"ANONYMOUS IDENTITY (OPTIONAL)";maxLength:256}
        Choice {objectName:"networkEnterpriseInner";width:parent.width;visible:root.tunnel;caption:"INNER AUTHENTICATION";rows:root.innerRows;value:root.inner;onChosen:v=>{root.inner=v;root.change()}}
        Toggle {objectName:"networkEnterpriseSystemCA";width:parent.width;visible:root.trust;caption:"Use system CA certificates";checked:root.systemCa;onTriggered:{root.systemCa=!root.systemCa;root.change()}}
        Field {id:ca;fileKind:"ca";objectName:"networkEnterpriseCa";width:parent.width;visible:root.trust&&!root.systemCa;caption:"CA CERTIFICATE // LOCAL PATH"+(root.sameMethod&&root.e?.caCertConfigured?" (SAVED; BLANK KEEPS)":"");maxLength:4096}
        Field {id:domain;objectName:"networkEnterpriseDomain";width:parent.width;visible:root.trust;caption:"SERVER DOMAIN SUFFIX (FQDN)";maxLength:1024}
        Field {id:exactDomain;objectName:"networkEnterpriseExactDomain";width:parent.width;visible:root.trust;caption:"EXACT SERVER DOMAIN (OPTIONAL IF SUFFIX SET)";maxLength:1024}
        Field {id:cert;fileKind:"client";objectName:"networkEnterpriseClientCert";width:parent.width;visible:root.method==="tls";caption:"CLIENT CERTIFICATE // LOCAL PATH"+(root.sameMethod&&root.e?.clientCertConfigured?" (SAVED; BLANK KEEPS)":"");maxLength:4096}
        Field {id:key;fileKind:"key";objectName:"networkEnterprisePrivateKey";width:parent.width;visible:root.method==="tls";caption:"PRIVATE KEY // LOCAL PATH"+(root.sameMethod&&root.e?.privateKeyConfigured?" (SAVED; BLANK KEEPS)":"");maxLength:4096}
        Field {id:keyPassword;objectName:"networkEnterpriseKeyPassword";width:parent.width;visible:root.method==="tls";caption:"PRIVATE KEY PASSWORD (IF REQUIRED)";secret:true;maxLength:1024}
        Choice {objectName:"networkEnterpriseFast";width:parent.width;visible:root.method==="fast";caption:"FAST PROVISIONING";rows:[{id:"0",label:"Existing PAC file"},{id:"2",label:"Authenticated provisioning"}];value:root.fastMode;onChosen:v=>{root.fastMode=v;root.change()}}
        Field {id:pac;fileKind:"pac";objectName:"networkEnterpriseFastPac";width:parent.width;visible:root.method==="fast"&&root.fastMode==="0";caption:"PAC FILE // LOCAL PATH"+(root.sameMethod&&root.e?.pacConfigured?" (SAVED; BLANK KEEPS)":"");maxLength:4096}
    }
    Choice {objectName:"networkEnterpriseReplacement";width:parent.width;visible:!root.wifiOuter&&!root.wanted&&root.originalEnabled&&root.wifi;caption:"REPLACEMENT WI-FI SECURITY";rows:[{id:"",label:"Select security"},{id:"open",label:"Open (no security)"},{id:"owe",label:"Enhanced open (OWE)"},{id:"wpa-psk",label:"WPA Personal"},{id:"sae",label:"WPA3 Personal"}];value:root.replacement;onChosen:v=>{root.replacement=v;root.clearSecrets();root.change()}}
    Field {id:password;objectName:"networkEnterprisePassword";width:parent.width;visible:(root.wanted&&root.method!==""&&root.method!=="tls")||(!root.wanted&&["wpa-psk","sae"].includes(root.replacement));caption:root.wanted&&root.sameMethod?"NEW PASSWORD (BLANK KEEPS SAVED)":"PASSWORD";secret:true;maxLength:1024}
    Toggle {objectName:"networkEnterpriseShowPassword";width:parent.width;visible:password.visible||keyPassword.visible;caption:"Show Password";checked:root.reveal;onTriggered:root.reveal=!root.reveal}
    NetworkHashText {width:parent.width;visible:root.otherDraftDirty||root.confirmed||root.dirty;text:root.otherDraftDirty?"Save other profile changes first.":root.confirmed?(root.macsecModeChanged?"Confirm replacing this MACsec PSK with EAP.":root.wanted?"Confirm replacement of this Wi-Fi profile's current security.":"Confirm removing 802.1X security from this exact profile."):root.notice||"Security changes apply only when explicitly saved. No existing password is displayed.";font.pixelSize:10;color:root.confirmed?Colors.yellow:Colors.cyan;wrapMode:Text.Wrap}
    NetworkSettingsModeButton{objectName:"networkEnterpriseSave";width:parent.width;height:30;textOnly:true;bordered:true;visible:root.supported&&!root.creating;labelText:root.confirmed?"CONFIRM SECURITY CHANGE":root.wifiOuter?"SAVE WI-FI SECURITY":"SAVE 802.1X SECURITY";interactive:root.request()!==null;opacity:interactive?1:.45;onTriggered:root.save()}
    NetworkSettingsModeButton{objectName:"networkEnterpriseDiscard";width:parent.width;height:27;textOnly:true;bordered:true;visible:root.dirty;labelText:"DISCARD SECURITY DRAFT";interactive:!root.owner.busy;onTriggered:{if(root.macsecModeChanged)root.cancelMacsecMode();else root.reset();}}
    component Toggle:StarCheckModeButton {
        property string caption:""
        property bool checked:false
        height:28;textOnly:true;bordered:true;selected:checked;labelText:caption;labelFontSize:10;enabled:root.ready;interactive:enabled;opacity:enabled?1:.45
    }
    component Choice:Column {
        id:c
        property string caption:""
        property var rows:[]
        property string value:""
        signal chosen(string value)
        spacing:2
        NetworkHashText{width:parent.width;text:c.caption;font.pixelSize:9;color:Colors.cyan;wrapMode:Text.Wrap}
        SoulCanvasCombo{objectName:c.objectName+"Combo";width:parent.width;height:27;implicitWidth:parent.width;model:c.rows;textRole:"label";enabled:root.ready;currentIndex:c.rows.findIndex(r=>r.id===c.value);onActivated:i=>c.chosen(c.rows[i].id)}
    }
    component Field:Column {
        id:f
        property string caption:""
        property alias text:input.text
        property bool secret:false
        property string fileKind:""
        property int maxLength:1024
        spacing:2
        NetworkHashText{width:parent.width;text:f.caption;font.pixelSize:9;color:Colors.cyan;wrapMode:Text.Wrap}
        Row{width:parent.width;height:28;spacing:3
        Rectangle{width:parent.width-(f.fileKind?choose.width+3:0);height:28;color:Colors.black;border.width:1;border.color:input.activeFocus?Colors.magenta:Colors.rose
            ApolloTextInput{id:input;objectName:f.objectName+"Input";anchors.fill:parent;anchors.margins:4;clip:true;color:Colors.white;font.pixelSize:11;enabled:root.ready;selectByMouse:!f.secret;maximumLength:f.maxLength;echoMode:f.secret&&!root.reveal?TextInput.Password:TextInput.Normal;passwordCharacter:"✦";passwordMaskDelay:0;inputMethodHints:f.secret?Qt.ImhHiddenText|Qt.ImhSensitiveData|Qt.ImhNoPredictiveText:Qt.ImhNone;Accessible.name:f.caption;onTextEdited:root.change()}
        }
        NetworkSettingsModeButton{id:choose;objectName:f.objectName+"Choose";width:84;height:28;visible:!!f.fileKind;textOnly:true;bordered:true;labelText:root.fileTarget===f?"CHOOSING…":"CHOOSE FILE";preferredLabelFontSize:9;interactive:root.ready&&!root.choosingFile;opacity:interactive?1:.45;onTriggered:root.chooseFile(f,f.fileKind)}
        }
    }
}

