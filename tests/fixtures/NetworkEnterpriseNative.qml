import QtQuick
import QtTest
import Quickshell
import "widgets"
import "components"
ShellRoot{
    id:h
    QtObject{id:fixturePicker;property var lease:null;property int count:0
        function ownsGeneralPicker(owner){return lease&&lease.owner===owner}
        function cancelGeneralPick(owner,notify){if(!ownsGeneralPicker(owner))return false;const q=lease;lease=null;if(notify)q.canceled();return true}
        function beginGeneralPick(owner,spec,accepted,canceled){if(lease)return false;const q={owner:owner,accepted:accepted,canceled:canceled};lease=q;const n=count++;Qt.callLater(()=>{if(lease!==q)return;lease=null;if(n===1){q.canceled();return;}const path=Quickshell.env("PA_NETWORK_PICKER_ROOT")+"/"+(n===0?"synthetic-ca.pem":"synthetic-ca.pem");q.accepted(["file://"+path.split("/").map(encodeURIComponent).join("/")]);});return true}
    }
    Component.onCompleted:CredenzaFilePicker.endpoint=fixturePicker

    property int stage:0
    property int ticks:0
    property int reads:0
    property int saves:0
    readonly property string uuid:"01000000-0000-4000-8000-000000000001"
    readonly property string imported:"function FindProxyForURL(url, host) {\n  return \"DIRECT\";\n}\n// synthetic π\n"
    property string savedScript:"function FindProxyForURL(url, host) { return \"DIRECT\"; } // existing"
    property var lastDraft:null
    property var ip:({method:"auto",addresses:[],gateway:"",dns:[],ignoreAutoDns:false,editable:true})
    property var profile:({id:uuid,path:"/org/freedesktop/NetworkManager/Settings/1",owner:":1.23",version:"7",name:"Fixture Security",type:"wifi",ssid:"Fixture",active:false,autoconnect:true,priority:0,security:"wpa-psk",ipv4:ip,ipv6:ip,securityDetails:{wifi:{mode:"wpa-psk",editable:true,identity:""},enterprise:{enabled:false,editable:true,method:"",availableMethods:["tls","pwd","fast","ttls","peap"],phase2Options:{peap:{auth:["mschapv2","gtc"],eap:[]}}}}})
    QtObject{id:row;property string name:"Fixture";property bool connected:false;property bool known:true;property bool stateChanging:false;property real signalStrength:.74;property var nmSettings:[{uuid:h.uuid}]}
    QtObject{id:source;property var wifiActions:null;property var wifiObservedDevice:({name:"fixturewifi"});property var wifiObservedNetworks:[row];property bool wifiObservedEnabled:true;property var wifiObservedActive:null;property real observedWifiLinkMbps:-1;property var wiredObservedDevices:[];property bool ethernetSampleKnown:true;property bool ethernetObservedConnected:false;property string ethernetObservedName:"";property real ethernetObservedMbps:-1}
    QtObject{id:transport
        function submit(r,done){
            if(r.action==="list"){done({ok:true,profiles:[h.profile],owner:":1.23",devices:[]});return;}
            if(r.id!==h.uuid||r.path!==h.profile.path||r.owner!==h.profile.owner||r.version!==h.profile.version){done({ok:false,notice:"STALE"});return;}
            if(r.action==="wifi-security"){
                h.saves++;const outer=r.draft,d=outer.enterprise??{};
                h.lastDraft={mode:outer.mode,confirmReplace:outer.confirmReplace,enabled:d.enabled??false,method:d.method,identity:d.identity,confirmReplaceSecurity:d.confirmReplaceSecurity,secretExact:d.password==="synthetic-new-secret"};
                const e=Object.assign({},h.profile.securityDetails.enterprise,{enabled:d.enabled??false,method:d.method??"",identity:d.identity??""});
                h.profile=Object.assign({},h.profile,{version:String(7+h.saves),securityDetails:{wifi:{mode:outer.mode,editable:true,identity:""},enterprise:e}});done({ok:true,profile:h.profile,notice:"EXACT SECURITY SAVED"});return;
            }
            done({ok:false,notice:"REFUSED"});
        }
    }
    NetworkW{id:network;screen:Quickshell.screens[0];networkSource:source;profileTransport:transport;menuOpen:true}
    TestEvent{id:pointer}
    function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const x of i.children??[]){const v=find(x,n);if(v)return v;}return null}
    function get(n){return find(network.contentItem,n)}
    function option(c,i){const box=get(c);return box?find(box.popup?.contentItem,c+"Option_"+i)??find(box.popup?.contentItem?.contentItem,c+"Option_"+i):null}
    function click(i){return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    function reveal(i){const sc=get("networkProfileEditor");if(!sc||!i)return false;const pt=i.mapToItem(sc.contentItem,0,0);sc.contentY=Math.max(0,Math.min(sc.contentHeight-sc.height,pt.y-sc.height/2));return true}
    function check(ok,msg){if(!ok){console.error("NETWORK_ENTERPRISE_NATIVE_FAIL",stage,msg);Qt.exit(1);}return ok}
    function put(i,t){if(!click(i))return false;i.clear();i.insert(0,t);return true}
    Timer{interval:180;repeat:true;running:true;onTriggered:{
        if(++h.ticks>160){h.check(false,"timeout");return;}
        const editor=get("networkEnterpriseSettings"),master=get("networkEnterpriseMaster"),combo=get("networkEnterpriseMethodCombo"),user=get("networkEnterpriseUsernameInput"),pass=get("networkEnterprisePasswordInput"),save=get("networkEnterpriseSave");
        if(h.stage===0){if(!get("networkDeviceGear_0"))return;if(!h.check(h.click(get("networkDeviceGear_0")),"exact gear"))return;h.stage++;return;}
        if(h.stage===1){const tab=get("networkProfileTab_security");if(!tab)return;if(!h.check(h.click(tab),"security tab"))return;h.stage++;return;}
        if(h.stage===2){const outer=get("networkWifiSecurityTypeCombo");if(!outer)return;if(!h.check(!get("networkProfileTab_dcb")&&h.saves===0&&h.click(outer)&&outer.model.length===7,"seven actual Wi-Fi security choices, no DCB"))return;h.stage=201;return;}
        if(h.stage===201){const n=h.option("networkWifiSecurityTypeCombo",4);if(!n)return;if(!h.check(h.click(n)&&h.saves===0,"select Enterprise draft"))return;h.stage=3;return;}
        if(h.stage===3){if(!combo)return;if(!h.check(h.click(combo),"auth dropdown"))return;h.stage++;return;}
        if(h.stage===4){const n=h.option("networkEnterpriseMethodCombo",2);if(!n)return;if(!h.check(h.click(n)&&editor.method==="pwd","PWD actual option"))return;h.stage++;return;}
        if(h.stage===5){if(!user||!pass)return;if(!h.check(h.put(user,"fixture-user")&&h.put(pass,"synthetic-new-secret")&&pass.echoMode===TextInput.Password&&pass.passwordCharacter==="✦"&&pass.displayText==="✦".repeat(pass.text.length),"actual star masked entry"))return;h.reveal(get("networkEnterpriseShowPassword"));h.stage++;return;}
        if(h.stage===6){if(!h.check(h.click(get("networkEnterpriseShowPassword"))&&pass.echoMode===TextInput.Normal,"explicit show password"))return;h.reveal(save);h.stage++;return;}
        if(h.stage===7){if(!h.check(save.interactive&&h.click(save)&&editor.confirmed&&h.saves===0,"conversion confirmation without activation"))return;h.stage++;return;}
        if(h.stage===8){if(!h.check(h.click(save)&&h.saves===1&&h.lastDraft.method==="pwd"&&h.lastDraft.secretExact&&h.lastDraft.confirmReplaceSecurity&&pass.text==="","exact scoped save and secret cleared"))return;h.stage++;return;}
        if(h.stage===9){if(!editor.originalEnabled)return;if(!h.check(editor.wanted&&editor.method==="pwd"&&pass.text==="","receipt readback with no password"))return;h.reveal(get("networkWifiSecurityTypeCombo"));h.stage++;return;}
        if(h.stage===10){if(!h.check(h.click(get("networkWifiSecurityTypeCombo")),"actual security replacement dropdown"))return;h.stage++;return;}
        if(h.stage===11){const n=h.option("networkWifiSecurityTypeCombo",6);if(!n)return;if(!h.check(h.click(n)&&h.saves===1,"explicit OWE replacement"))return;h.stage++;return;}
        if(h.stage===12){const b=get("networkWifiSecuritySave");if(!b)return;h.reveal(b);if(!h.check(!get("networkWifiSecurityPassword")&&b.interactive,"OWE does not use password"))return;h.stage++;return;}
        if(h.stage===13){const b=get("networkWifiSecuritySave");if(!h.check(h.click(b)&&h.saves===1&&b.labelText.includes("CONFIRM"),"security replacement review"))return;h.stage++;return;}
        if(h.stage===14){const b=get("networkWifiSecuritySave");if(!h.check(h.click(b)&&h.saves===2&&h.lastDraft.mode==="owe"&&h.lastDraft.confirmReplace,"exact OWE save receipt"))return;h.reveal(get("networkWifiSecurityTypeCombo"));h.stage++;return;}
        if(h.stage===15){if(!h.check(h.click(get("networkWifiSecurityTypeCombo")),"new security mode"))return;h.stage=151;return;}
        if(h.stage===151){const n=h.option("networkWifiSecurityTypeCombo",4);if(!n)return;if(!h.check(h.click(n),"select Enterprise again"))return;h.stage=16;return;}
        if(h.stage===16){if(!h.check(h.click(combo),"TLS auth dropdown"))return;h.stage++;return;}
        if(h.stage===17){const n=h.option("networkEnterpriseMethodCombo",1);if(!n)return;if(!h.check(h.click(n)&&editor.method==="tls"&&!pass&&!!get("networkEnterprisePrivateKeyInput")&&!!get("networkEnterpriseCaInput"),"TLS conditional controls, no plaintext password field"))return;h.reveal(get("networkEnterpriseCaChoose"));h.stage++;return;}
        if(h.stage===18){if(!h.check(h.click(get("networkEnterpriseCaChoose"))&&editor.choosingFile&&h.saves===2,"real explicit local CA chooser"))return;h.stage++;return;}
        if(h.stage===19){if(editor.choosingFile)return;const ca=get("networkEnterpriseCaInput");if(!h.check(ca.text.endsWith("/synthetic-ca.pem")&&h.saves===2&&!save.interactive,"selected local path draft only"))return;h.reveal(get("networkEnterpriseCaChoose"));h.stage++;return;}
        if(h.stage===20){if(!h.check(h.click(get("networkEnterpriseCaChoose"))&&editor.choosingFile,"second explicit chooser"))return;h.stage++;return;}
        if(h.stage===21){if(editor.choosingFile)return;if(!h.check(get("networkEnterpriseCaInput").text.endsWith("/synthetic-ca.pem")&&editor.notice.includes("CANCELLED")&&h.saves===2,"cancel retains selected path"))return;h.reveal(combo);h.stage++;return;}
        if(h.stage===22){if(!h.check(h.click(combo),"PEAP auth dropdown"))return;h.stage++;return;}
        if(h.stage===23){const n=h.option("networkEnterpriseMethodCombo",5);if(!n)return;if(!h.check(h.click(n)&&editor.method==="peap"&&!!get("networkEnterpriseInnerCombo")&&!get("networkEnterprisePrivateKeyInput"),"PEAP actual inner control, no TLS client-key field"))return;h.reveal(get("networkEnterpriseInnerCombo"));h.stage++;return;}
        if(h.stage===24){if(!h.check(h.click(get("networkEnterpriseInnerCombo")),"inner dropdown"))return;h.stage++;return;}
        if(h.stage===25){const n=h.option("networkEnterpriseInnerCombo",1);if(!n)return;if(!h.check(h.click(n)&&editor.inner==="auth:mschapv2"&&h.saves===2,"actual inner selection without auto write"))return;console.info("NETWORK_ENTERPRISE_NATIVE_PASS");Qt.quit()}

    }}
}

