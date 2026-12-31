import QtQuick
import QtTest
import Quickshell
import Quickshell.Networking as NM
import "widgets"
import "modules" as Modules
ShellRoot{
    id:h
    property int step:0;property int ticks:0;property int plans:0;property int prepares:0;property int connects:0;property int hiddenWrites:0;property int nativeCalls:0
    property var pending:null
    property string devicePath:"/org/freedesktop/NetworkManager/Devices/7"
    property string apPath:"/org/freedesktop/NetworkManager/AccessPoint/2"
    property var template:({type:"wifi",id:"new",path:"",owner:":1.23",version:"0",securityDetails:{wifi:{mode:"none",editable:true},enterprise:{enabled:false,editable:true,availableMethods:["tls","pwd","fast","ttls","peap"],phase2Options:{peap:{auth:["mschapv2"],eap:[]}}}}})
    QtObject{id:backend;property bool wifiEnabled:true;property bool wifiHardwareEnabled:true}
    QtObject{id:device;property string name:"fixture-wlan";property bool scannerEnabled:false}
    component FakeNetwork:QtObject{
        required property string name
        property var device:h.dev;property int security:NM.WifiSecurityType.Open;property bool known:false;property bool connected:false;property bool stateChanging:false
        signal connectionFailed(int reason)
        function connect(){h.nativeCalls++}
        function disconnect(){h.nativeCalls++}
        function connectWithPsk(value){h.nativeCalls++}
    }
    readonly property var dev:device
    FakeNetwork{id:old;name:"Current link";known:true;connected:true}
    FakeNetwork{id:enterprise;name:"Enterprise fixture";security:NM.WifiSecurityType.Wpa2Eap}
    FakeNetwork{id:other;name:"Other enterprise";security:NM.WifiSecurityType.Wpa2Eap}
    QtObject{id:transport
        function submit(r,done){
            if(r.action==="plan-wifi-connect"){h.plans++;done({ok:true,route:"native"});return;}
            if(r.action==="prepare-enterprise"){h.prepares++;done({ok:true,owner:":1.23",device:h.devicePath,template:h.template,accessPoints:[{path:h.apPath,bssid:"02:00:00:00:00:02"}]});return;}
            if(r.action==="connect-enterprise"){
                if(!h.check(r.ssid===enterprise.name&&r.security==="wpa2-eap"&&r.device===h.devicePath&&r.ap===h.apPath&&r.enterprise.method==="pwd"&&r.enterprise.identity==="fixture-user"&&r.enterprise.password==="fictional-secret"&&old.connected&&h.nativeCalls===0,"exact visible EAP and old link preserved"))return;
                h.connects++;h.pending=()=>done({ok:false,notice:"SYNTHETIC REFUSED"});return;
            }
            h.check(false,"unexpected action");
        }
    }
    Modules.NetworkWifiActions{id:owner;backend:backend;device:device;networks:source.wifiObservedNetworks;requireProfileAdmission:true;admissionTransport:transport;contextActive:window.menuOpen&&window.selectedMode==="wifi"}
    QtObject{id:source;property var wifiActions:owner;property var wifiObservedDevice:device;property var wifiObservedNetworks:[old,enterprise,other];property var wifiObservedActive:old;property bool wifiObservedEnabled:true;property real observedWifiLinkMbps:144;property var wiredObservedDevices:[];property bool ethernetSampleKnown:true;property string ethernetObservedName:"";property bool ethernetObservedConnected:false;property real ethernetObservedMbps:0;property bool connectionEditorBusy:false;property string connectionEditorNotice:"";function requestWifiNetwork(n){return owner.request(n)}}
    QtObject{id:profileTransport
        function submit(r,done){
            if(r.action==="list"){done({ok:true,owner:":1.23",profiles:[],devices:[{path:h.devicePath,name:"fixture-wlan",ready:true,active:true}],enterpriseTemplate:h.template});return;}
            if(r.action==="create-hidden"){if(!h.check(r.ssid==="Hidden fixture"&&r.security==="wpa-eap"&&r.enterprise.password==="fictional-secret"&&r.enterprise.identity==="fixture-user"&&r.connect===true&&r.device===h.devicePath,"exact hidden EAP submit"))return;h.hiddenWrites++;done({ok:true,profile:{id:"01000000-0000-4000-8000-000000000001",type:"wifi",path:"/org/freedesktop/NetworkManager/Settings/23",owner:":1.23",version:"1",name:r.ssid,hidden:true,active:true,autoconnect:false,priority:0,securityDetails:h.template.securityDetails}});return;}
            h.check(false,"unexpected profile action");
        }
    }
    NetworkW{id:window;screen:Quickshell.screens[0];networkSource:source;profileTransport:profileTransport;menuOpen:true;selectedMode:"wifi"}
    TestEvent{id:pointer}
    function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const c of i.children??[]){const r=find(c,n);if(r)return r;}return null}
    function get(n){return find(window.contentItem,n)}
    function click(i){return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    function check(ok,msg){if(!ok){console.error("NETWORK_ENTERPRISE_ONBOARDING_FAIL",step,msg);Qt.exit(1);}return ok;}
    function reveal(i){if(!i)return false;const sc=get("networkHiddenScroll")??get("networkDeviceList");if(!sc)return false;const p=i.mapToItem(sc.contentItem,0,0);sc.contentY=Math.max(0,Math.min(sc.contentHeight-sc.height,p.y-sc.height/2));return true;}
    function option(c,i){const n=c.objectName+"Option_"+i;return find(c.popup?.contentItem,n)??get(n)}
    function put(i,value){return !!i&&click(i)&&i.activeFocus&&(i.clear(),i.insert(0,value),i.text===value)}
    Timer{interval:240;repeat:true;running:true;onTriggered:{
        if(++h.ticks>120){h.check(false,"timeout "+owner.phase);return;}
        if(h.step===0){const a=get("networkDeviceAction_1");if(!a)return;if(!check(click(a)&&h.nativeCalls===0,"actual first Connect pointer"))return;h.step=1;return;}
        if(h.step===1){const c=get("networkFirstEnterpriseSettings");if(!c)return;if(!check(owner.needsEnterprise&&h.connects===0&&old.connected,"EAP editor before activation"))return;
            const b=get("networkFirstEnterpriseCancel");reveal(b);h.step=2;return;}
        if(h.step===2){if(!check(click(get("networkFirstEnterpriseCancel"))&&h.connects===0&&!owner.needsEnterprise,"actual cancel no mutation"))return;reveal(get("networkDeviceAction_1"));h.step=3;return;}
        if(h.step===3){if(!check(click(get("networkDeviceAction_1")),"reopen"))return;h.step=4;return;}
        if(h.step===4||h.step===20){const c=get("networkEnterpriseMethodCombo");if(!c)return;reveal(c);h.step++;return;}
        if(h.step===5||h.step===21){const c=get("networkEnterpriseMethodCombo");if(!check(click(c),"method dropdown pointer"))return;h.step++;return;}
        if(h.step===6||h.step===22){const c=get("networkEnterpriseMethodCombo"),o=option(c,c.model.findIndex(r=>r.id==="pwd"));if(!o)return;if(!check(click(o),"actual PWD choice"))return;reveal(get("networkEnterpriseUsernameInput"));h.step++;return;}
        if(h.step===7||h.step===23){const u=get("networkEnterpriseUsernameInput");if(!check(put(u,"fixture-user"),"type EAP username"))return;reveal(get("networkEnterprisePasswordInput"));h.step++;return;}
        if(h.step===8||h.step===24){const p=get("networkEnterprisePasswordInput");if(!check(put(p,"fictional-secret")&&p.echoMode===TextInput.Password&&p.passwordCharacter==="✦","masked real EAP password"))return;reveal(get(h.step===8?"networkFirstEnterpriseConnect":"networkHiddenConnect"));h.step++;return;}
        if(h.step===9){const b=get("networkFirstEnterpriseConnect");if(!check(b.interactive&&click(b)&&h.connects===1&&old.connected&&owner.admissionRequest?.enterprise===undefined,"explicit Connect only, scrub submitted credentials"))return;h.step++;return;}
        if(h.step===10){h.pending();if(!check(h.connects===1&&owner.phase==="idle"&&old.connected&&owner.status==="SYNTHETIC REFUSED","failure no implicit retry/disconnect"))return;h.step=11;return;}
        if(h.step===11){reveal(get("networkDeviceAction_1"));h.step++;return;}
        if(h.step===12){if(!check(click(get("networkDeviceAction_1")),"open after refusal"))return;h.step++;return;}
        if(h.step===13){if(!owner.needsEnterprise)return;reveal(get("networkDeviceAction_2"));h.step++;return;}
        if(h.step===14){if(!check(click(get("networkDeviceAction_2"))&&h.connects===1,"supersede before dispatch"))return;h.step++;return;}
        if(h.step===15){if(!owner.needsEnterprise)return;if(!check(owner.pendingTarget===other&&get("networkEnterpriseUsernameInput").text===""&&get("networkEnterprisePasswordInput")===null&&h.connects===1,"new intent has clean EAP state"))return;reveal(get("networkFirstEnterpriseCancel"));h.step++;return;}
        if(h.step===16){if(!check(click(get("networkFirstEnterpriseCancel")),"cancel second intent"))return;h.step++;return;}
        if(h.step===17){if(!check(click(get("networkSavedProfiles")),"saved profile owner"))return;h.step++;return;}
        if(h.step===18){const b=get("networkNewHiddenProfile");if(!b)return;if(!check(click(b),"hidden actual entry"))return;h.step++;return;}
        if(h.step===19){const s=get("networkHiddenSsid"),b=get("networkHiddenSecurity_wpa-eap");if(!s||!b)return;if(!check(put(s,"Hidden fixture")&&b.interactive&&click(b),"real hidden enterprise choice"))return;h.step=20;return;}
        if(h.step===25){const b=get("networkHiddenConnect");if(!check(b.interactive&&click(b)&&h.hiddenWrites===0&&b.labelText.includes("CONFIRM"),"existing active-link confirmation"))return;h.step++;return;}
        if(h.step===26){if(!check(click(get("networkHiddenConnect"))&&h.hiddenWrites===1&&old.connected&&h.nativeCalls===0,"hidden explicit second connect only"))return;console.info("NETWORK_ENTERPRISE_ONBOARDING_PASS");Qt.quit();}
    }}
}
