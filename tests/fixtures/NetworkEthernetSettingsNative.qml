import QtQuick
import QtTest
import Quickshell
import qs.components as Components
import "widgets"
ShellRoot{
    id:h
    property int stage:0
    property int ticks:0
    property int writes:0
    property bool capturing:false
    property var lastDraft:null
    property bool deferSave:false
    property var finishSave:null
    property string exactId:"01000000-0000-4000-8000-000000000001"
    property string otherId:"02000000-0000-4000-8000-000000000002"
    property bool listVpns:false
    property string vpnId:"03000000-0000-4000-8000-000000000003"
    property string otherVpnId:"03000000-0000-4000-8000-000000000004"
    property string wiredId:"04000000-0000-4000-8000-000000000004"
    property var ip:({method:"auto",addresses:[],gateway:"",dns:[],ignoreAutoDns:false,editable:true})
    property var ipo:({editable:true,neverDefault:false,mayFail:true,ignoreAutoRoutes:false,routeMetric:-1})
    property var profile:({id:exactId,version:"42",owner:":1.23",path:"/org/freedesktop/NetworkManager/Settings/23",name:"Exact profile",type:"wifi",ssid:"Same SSID",security:"wpa-psk",passwordEditable:true,active:true,hidden:false,autoconnect:true,priority:0,
        general:{allUsers:false,allUsersEditable:true,vpnEnabled:false,vpnId:"",vpnEditable:true,zone:"",metered:0},
        link:{mode:"infrastructure",band:"",channel:0,bssid:"",macAddress:"",hidden:false,mtu:0,editableFields:["hidden","mtu"]},
        securityDetails:{keyManagement:"wpa-psk",passwordEditable:true,enterpriseConfigured:false,applicable:true},
        proxy:{method:0,browserOnly:false,pacUrl:"",editable:true},dcb:{applicable:false,editable:false},ipv4:ip,ipv6:ip,ipv4Options:ipo,ipv6Options:ipo})
    property var wireProfile:({id:wiredId,version:"10",owner:":1.23",path:"/org/freedesktop/NetworkManager/Settings/24",name:"Exact wired",type:"ethernet",ssid:"",security:"none",active:true,autoconnect:true,priority:0,general:{allUsers:true,allUsersEditable:true,vpnEnabled:false,vpnId:"",vpnEditable:true,zone:"",metered:0},
        link:{interfaceName:"",mtu:0,autoNegotiate:true,speed:0,duplex:"",macAddress:"02:AA:BB:CC:DD:91",deviceDenyMacs:[],clonedMac:"",wakeOnLan:1,wakePasswordConfigured:false,editableFields:["interfaceName","clonedMac","mtu","wakeOnLan","wakePassword","autoNegotiate","speed","duplex"]},
        securityDetails:{keyManagement:"none",enterpriseConfigured:false,applicable:true},proxy:{method:0,browserOnly:false,pacUrl:"",editable:true},dcb:{applicable:true,editable:true,configured:false,fields:{"app-fcoe-flags":0,"app-fip-flags":0,"app-iscsi-flags":0,"app-fcoe-priority":-1,"app-fip-priority":-1,"app-iscsi-priority":-1,"priority-flow-control-flags":0,"priority-group-flags":0,"app-fcoe-mode":"fabric"}},ipv4:ip,ipv6:ip,ipv4Options:ipo,ipv6Options:ipo})
    QtObject{id:wifi;property string name:"Same SSID";property bool known:true;property bool connected:true;property bool stateChanging:false;property real signalStrength:.75;property var nmSettings:[{uuid:h.exactId}]}
    QtObject{id:wireNetwork;property var nmSettings:[{uuid:h.wiredId}]}
    QtObject{id:wire;property string name:"fixture0";property bool connected:true;property bool hasLink:true;property var network:wireNetwork}
    QtObject{
        id:source;property var wifiActions:null;property var wifiObservedDevice:({name:"fixturewifi"});property var wifiObservedNetworks:[wifi];property bool wifiObservedEnabled:true;property var wifiObservedActive:wifi;property real observedWifiLinkMbps:144;property var wiredObservedDevices:[wire];property bool ethernetSampleKnown:true;property bool ethernetObservedConnected:true;property string ethernetObservedName:"fixture0";property real ethernetObservedMbps:1000;property bool connectionEditorBusy:false;property string connectionEditorNotice:""
        function requestConnectionManager(){return false}
    }
    QtObject{
        id:fixture
        function submit(r,done){
            if(r.action==="list"){
                const same=Object.assign({},h.profile,{id:h.otherId,name:"WRONG SAME SSID",path:"/org/freedesktop/NetworkManager/Settings/25",active:false});
                done({ok:true,owner:":1.23",profiles:r.type==="ethernet"?[h.wireProfile]:[same,h.profile],vpnProfiles:h.listVpns?[{id:h.otherVpnId,name:"Fixture VPN"},{id:h.vpnId,name:"Fixture VPN"}]:[],firewallZones:["home","public"],devices:r.type==="ethernet"?[{name:"fixture-eth",path:"/org/freedesktop/NetworkManager/Devices/9",ready:true,permanentMac:"02:AA:BB:CC:DD:91"},{name:"fixture-other",path:"/org/freedesktop/NetworkManager/Devices/10",ready:true,permanentMac:"02:BB:BB:CC:DD:92"}]:[]});return
            }
            if(r.action==="edit"&&r.id===h.wiredId&&r.owner===":1.23"&&r.path===h.wireProfile.path&&r.version===h.wireProfile.version){
                h.lastDraft=r.draft;h.writes++;
                const l=Object.assign({},h.wireProfile.link,r.draft.link??{});
                if(r.draft.link?.wakePassword!==undefined)l.wakePasswordConfigured=!!r.draft.link.wakePassword;
                delete l.wakePassword;delete l.devicePath;delete l.deviceMac;
                h.wireProfile=Object.assign({},h.wireProfile,{link:l,version:String(Number(h.wireProfile.version)+1)});
                done({ok:true,profile:h.wireProfile,notice:"SAVED EXACT PROFILE"});return
            }
            if(r.action==="edit"&&r.id===h.exactId&&r.owner===":1.23"&&r.path===h.profile.path&&r.version===h.profile.version){
                h.lastDraft=r.draft;h.writes++;
                const next=Object.assign({},h.profile,r.draft,{version:"43"});for(const g of ["general","link","proxy","ipv4Options","ipv6Options"])if(r.draft[g])next[g]=Object.assign({},h.profile[g],r.draft[g]);if(r.draft.general?.vpnId!==undefined)next.general.vpnEnabled=!!r.draft.general.vpnId;
                if(h.deferSave){h.finishSave=()=>{h.profile=next;done({ok:true,profile:next,notice:"SAVED EXACT PROFILE"});};return;}h.profile=next;done({ok:true,profile:next,notice:"SAVED EXACT PROFILE"});return
            }
            done({ok:false,notice:"REFUSED"})
        }
    }
    NetworkW{id:window;screen:Quickshell.screens[0];networkSource:source;profileTransport:fixture;menuOpen:true}
    TestEvent{id:pointer}
    function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const x of i.children??[]){const r=find(x,n);if(r)return r;}return null}
    function get(n){return find(window.contentItem,n)}
    function option(comboName,i){const c=get(comboName);if(!c)return null;const name=comboName+"Option_"+i;return find(c.popup?.contentItem,name)??find(c.popup?.contentItem?.contentItem,name)??get(name)}
    function click(i){return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    function reveal(i){const sc=get("networkProfileEditor");if(!sc||!i)return false;const pos=i.mapToItem(sc.contentItem,0,0);sc.contentY=Math.max(0,Math.min(sc.contentHeight-sc.height,pos.y-sc.height/2));return true}
    function tabsFit(){const strip=get("networkProfileModeStrip"),tabs=["general","link","security","dcb","proxy","ipv4","ipv6"].map(id=>get("networkProfileTab_"+id));return !!strip&&tabs.every(t=>t&&t.visible&&t.width>=23&&t.height>=26&&t.y===tabs[0].y&&t.x>=0&&t.x+t.width<=strip.width+0.1&&t.documentLabelItem.contentWidth<=t.width-2)&&tabs[5].labelText==="IPv4"&&tabs[6].labelText==="IPv6";}
    function fail(msg){console.error("NETWORK_ETHERNET_UI_FAIL",stage,msg);Qt.exit(1)}
    function check(ok,msg){if(!ok)fail(msg);return ok}
    function edit(item,txt){if(!item)return false;item.forceActiveFocus();item.remove(0,item.text.length);item.insert(0,txt);return true}
    Timer{interval:230;repeat:true;running:true;onTriggered:{
        if(++h.ticks>140){h.fail("timeout");return}
        const e=get("networkEthernetSettings"),save=get("networkProfileSave")
        if(h.stage===0){if(!h.check(h.click(get("networkMode_ethernet")),"Ethernet mode"))return;h.stage++;return;}
        if(h.stage===1){const g=get("networkDeviceGear_0");if(!g)return;if(!h.check(h.click(g),"actual Ethernet gear opens exact wired profile"))return;h.stage++;return;}
        if(h.stage===2){if(!get("networkProfileName"))return;if(!h.check(get("networkProfileName").text==="Exact wired"&&h.click(get("networkProfileTab_link")),"actual wired link tab"))return;h.stage++;return;}
        if(h.stage===3){if(!e)return;if(!h.check(e.deviceChoices.length===2&&e.deviceChoices[1].id==="fixture-eth"&&h.click(get("networkEthernetDevice")),"compatible actual device selection only"))return;h.stage++;return;}
        if(h.stage===4){const row=option("networkEthernetDevice",1);if(!row)return;if(!h.check(h.click(row)&&e.interfaceName==="fixture-eth","exact device pointer and receipt"))return;h.stage++;return;}
        if(h.stage===5){if(!h.check(h.click(get("networkEthernetClonePolicy")),"cloned MAC dropdown"))return;h.stage++;return;}
        if(h.stage===6){const row=option("networkEthernetClonePolicy",4);if(!row)return;if(!h.check(h.click(row)&&e.cloneValue==="stable","actual Stable clone policy"))return;h.stage++;return;}
        if(h.stage===7){h.reveal(get("networkEthernetMtuCustom"));if(!h.check(h.click(get("networkEthernetMtuCustom")),"custom MTU toggle"))return;h.stage++;return;}
        if(h.stage===8){const i=get("networkEthernetMtuInput");if(!i)return;h.reveal(i);h.edit(i,"9000");if(!h.check(e.draft.mtu===9000,"numeric MTU actual field binding"))return;h.stage++;return;}
        if(h.stage>=9&&h.stage<=14){const bits=[2,4,8,16,32,64],i=get("networkEthernetWake_"+bits[h.stage-9]);h.reveal(i);if(!h.check(h.click(i),"real Wake flag pointer"))return;h.stage++;return;}
        if(h.stage===15){const i=get("networkEthernetWakePassword");h.reveal(i);if(!h.check(e.wakeFlags===126&&i.echoMode===TextInput.Password&&h.edit(i,"11:22:33:44:55:66")&&e.passwordTouched&&!Object.prototype.hasOwnProperty.call(e.draft,"wakePassword"),"combined flags and masked transient password, not ordinary draft"))return;h.stage++;return;}
        if(h.stage===16){const c=get("networkEthernetNegotiation");h.reveal(c);if(!h.check(h.click(c),"negotiation dropdown"))return;h.stage++;return;}
        if(h.stage===17){const row=option("networkEthernetNegotiation",2);if(!row)return;if(!h.check(h.click(row)&&e.negotiation==="manual","manual negotiation choice"))return;h.stage++;return;}
        if(h.stage===18){const i=get("networkEthernetSpeedInput");h.reveal(i);h.edit(i,"100");if(!h.check(e.draft.speed===100,"actual speed field"))return;h.stage++;return;}
        if(h.stage===19){const i=get("networkEthernetDuplex");h.reveal(i);if(!h.check(h.click(i),"duplex dropdown"))return;h.stage++;return;}
        if(h.stage===20){const row=option("networkEthernetDuplex",1);if(!row)return;if(!h.check(h.click(row)&&e.valid&&e.duplex==="half","actual half duplex, valid draft"))return;h.reveal(save);h.stage++;return;}
        if(h.stage===21){if(!h.check(h.click(save)&&h.writes===1,"actual Save control"))return;const d=h.lastDraft.link;if(!h.check(d.interfaceName==="fixture-eth"&&d.devicePath.endsWith("/9")&&d.deviceMac==="02:AA:BB:CC:DD:91"&&d.clonedMac==="stable"&&d.mtu===9000&&d.wakeOnLan===126&&d.wakePassword==="11:22:33:44:55:66"&&d.autoNegotiate===false&&d.speed===100&&d.duplex==="half","typed exact saved profile draft"))return;h.stage++;return;}
        if(h.stage===22){if(!h.check(h.wireProfile.version==="11"&&e.profile.version==="11"&&e.profile.link.wakePasswordConfigured&&get("networkEthernetWakePassword").text===""&&!e.passwordTouched,"masked exact readback and no residual draft"))return;const i=get("networkEthernetWake_32768");h.reveal(i);if(!h.check(h.click(i)&&e.wakeFlags===32768&&!e.valid,"Ignore exclusive requires explicit password clear"))return;h.stage++;return;}
        if(h.stage===23){const i=get("networkEthernetWakePasswordClear");h.reveal(i);if(!h.check(h.click(i)&&e.valid&&e.clearPassword,"explicit clear secure password"))return;h.reveal(save);h.stage++;return;}
        if(h.stage===24){if(!h.check(h.click(save)&&h.writes===2&&h.lastDraft.link.wakeOnLan===32768&&h.lastDraft.link.wakePassword===""&&!h.wireProfile.link.wakePasswordConfigured,"actual second save clears only requested fields"))return;console.info("NETWORK_ETHERNET_UI_PASS");Qt.quit();}
    }}
}
