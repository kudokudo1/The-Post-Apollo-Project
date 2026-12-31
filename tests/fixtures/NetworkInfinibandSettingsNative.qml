import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot{
    id:h
    property int stage:0
    property int ticks:0
    property int writes:0
    property var lastDraft:null
    property string mac:"80:00:00:6D:FE:80:00:00:00:00:00:00:00:02:55:00:70:33:CF:01"
    property var ip:({method:"auto",addresses:[],gateway:"",dns:[],ignoreAutoDns:false,editable:true})
    property var ipo:({editable:true,neverDefault:false,mayFail:true,ignoreAutoRoutes:false,routeMetric:-1})
    property var profile:({id:"01000000-0000-4000-8000-000000000091",version:"91",owner:":1.23",path:"/org/freedesktop/NetworkManager/Settings/91",name:"Exact InfiniBand",type:"infiniband",ssid:"",security:"none",active:false,autoconnect:true,priority:0,general:{allUsers:true,allUsersEditable:true,vpnEnabled:false,vpnId:"",vpnEditable:true,zone:"",metered:0},
        link:{type:"infiniband",interfaceName:"",macAddress:"",transportMode:"datagram",mtu:2044,partitionKey:-1,parent:"",editableFields:["transportMode","interfaceName","mtu"]},securityDetails:{keyManagement:"none",enterpriseConfigured:false,applicable:false},proxy:{method:0,browserOnly:false,pacUrl:"",editable:true},dcb:{applicable:false,editable:false},ipv4:ip,ipv6:ip,ipv4Options:ipo,ipv6Options:ipo})
    QtObject{id:source;property var wifiActions:null;property var wifiObservedNetworks:[];property var wiredObservedDevices:[];property var wifiObservedActive:null;property bool wifiObservedEnabled:false;property real observedWifiLinkMbps:0;property bool ethernetSampleKnown:false;property string ethernetObservedName:"";property bool ethernetObservedConnected:false;property real ethernetObservedMbps:0}
    QtObject{
        id:fixture
        function submit(r,done){
            if(r.action==="read-type"&&r.type==="infiniband"){
                done({ok:true,type:"infiniband",devices:[{name:"fixture-ib",path:"/org/freedesktop/NetworkManager/Devices/9",managed:true,activated:false}],savedProfiles:[{id:h.profile.id,name:h.profile.name,nativeType:"infiniband",active:false}],notice:"READ ONLY"});return;
            }
            if(r.action==="list"&&r.type==="infiniband"){
                done({ok:true,owner:":1.23",profiles:[h.profile],vpnProfiles:[],firewallZones:[],devices:[{type:"infiniband",name:"fixture-ib",path:"/org/freedesktop/NetworkManager/Devices/9",ready:true,permanentMac:h.mac},{type:"ethernet",name:"wrong-type",path:"/org/freedesktop/NetworkManager/Devices/10",ready:true,permanentMac:h.mac}]});return;
            }
            if(r.action==="edit"&&r.id===h.profile.id&&r.owner===h.profile.owner&&r.path===h.profile.path&&r.version===h.profile.version){
                h.lastDraft=r.draft;h.writes++;
                const link=Object.assign({},h.profile.link,r.draft.link??{});if(r.draft.link?.interfaceName!==undefined)link.macAddress=r.draft.link.deviceMac;
                delete link.devicePath;delete link.deviceMac;
                h.profile=Object.assign({},h.profile,{link:link,version:String(Number(h.profile.version)+1)});
                done({ok:true,profile:h.profile,notice:"SAVED EXACT PROFILE"});return;
            }
            done({ok:false,notice:"NO LIVE OPERATIONS"})
        }
    }
    NetworkW{id:window;screen:Quickshell.screens[0];networkSource:source;profileTransport:fixture;menuOpen:true}
    TestEvent{id:pointer}
    function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const x of i.children??[]){const r=find(x,n);if(r)return r;}return null}
    function get(n){return find(window.contentItem,n)}
    function option(name,i){const c=get(name);return !c?null:find(c.popup?.contentItem,name+"Option_"+i)??find(c.popup?.contentItem?.contentItem,name+"Option_"+i)??get(name+"Option_"+i)}
    function click(i){return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    function reveal(i){const sc=get("networkProfileEditor");if(!sc||!i)return false;const p=i.mapToItem(sc.contentItem,0,0);sc.contentY=Math.max(0,Math.min(sc.contentHeight-sc.height,p.y-sc.height/2));return true}
    function check(ok,why){if(!ok){console.error("NETWORK_INFINIBAND_UI_FAIL",stage,why);Qt.exit(1)}return ok}
    Timer{interval:200;repeat:true;running:true;onTriggered:{
        if(++h.ticks>90){h.check(false,"timeout");return;}
        const ib=get("networkInfinibandSettings"),save=get("networkProfileSave")
        if(h.stage===0){if(!h.check(h.click(get("networkMode_infiniband")),"real mode pointer"))return;h.stage++;return}
        if(h.stage===1){const gear=get("networkExtraProfileGear_0");if(!gear)return;if(!h.check(h.click(gear),"exact saved gear pointer"))return;h.stage++;return}
        if(h.stage===2){const ids=["general","link","proxy","ipv4","ipv6"],tabs=ids.map(x=>get("networkProfileTab_"+x));if(!tabs[0])return;if(!h.check(tabs.every(x=>x&&x.visible&&x.y===tabs[0].y)&&tabs[1].labelText==="InfiniBand"&&!get("networkProfileTab_security")&&!get("networkProfileTab_dcb")&&h.click(tabs[1]),"five actual tabs and no inapplicable controls"))return;h.stage++;return}
        if(h.stage===3){if(!ib)return;if(!h.check(ib.choiceRows.length===2&&ib.mode==="datagram"&&ib.mtu===2044&&h.click(get("networkInfinibandTransport")),"actual observed single compatible device and initial settings"))return;h.stage++;return}
        if(h.stage===4){const x=option("networkInfinibandTransport",1);if(!x)return;if(!h.check(h.click(x)&&ib.mode==="connected"&&h.click(get("networkInfinibandDevice")),"native transport selection, open device"))return;h.stage++;return}
        if(h.stage===5){const x=option("networkInfinibandDevice",1);if(!x)return;if(!h.check(h.click(x)&&ib.name==="fixture-ib","native device selected"))return;h.stage++;return}
        if(h.stage===6){const i=get("networkInfinibandMtu");h.reveal(i);i.forceActiveFocus();i.remove(0,i.text.length);i.insert(0,"4092");if(!h.check(ib.mtu===4092&&h.click(get("networkInfinibandMtuUp"))&&ib.mtu===4093&&h.click(get("networkInfinibandMtuDown"))&&ib.mtu===4092,"editable bytes and physical arrow steps"))return;h.reveal(save);h.stage++;return}
        if(h.stage===7){if(!h.check(h.click(save)&&h.writes===1&&h.lastDraft.link.transportMode==="connected"&&h.lastDraft.link.interfaceName==="fixture-ib"&&h.lastDraft.link.devicePath.endsWith("/9")&&h.lastDraft.link.deviceMac===h.mac&&h.lastDraft.link.mtu===4092,"actual SD Save exact receipt"))return;h.stage++;return}
        if(h.stage===8){if(!h.check(h.profile.version==="92"&&ib.profile.version==="92"&&ib.mtu===4092&&ib.mode==="connected","saved readback"))return;const i=get("networkInfinibandMtu");h.reveal(i);h.click(get("networkInfinibandMtuUp"));if(!h.check(ib.mtu===4093&&h.click(get("networkProfilesBack"))&&h.writes===1&&!window.savedProfilesMode,"cancel draft without additional write"))return;h.stage++;return}
        if(h.stage===9){const gear=get("networkExtraProfileGear_0");if(!gear)return;if(!h.check(h.click(gear),"reopen exact profile"))return;h.stage++;return}
        if(h.stage===10){const tab=get("networkProfileTab_link");if(!tab)return;h.click(tab);h.stage++;return}
        if(h.stage===11){if(!ib)return;if(!h.check(ib.mtu===4092&&ib.mode==="connected"&&ib.name==="fixture-ib"&&h.writes===1,"cold UI readback and discard intact"))return;console.info("NETWORK_INFINIBAND_UI_PASS");Qt.quit();}
    }}
}

