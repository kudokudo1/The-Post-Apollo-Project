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
    property var profile:({id:"01000000-0000-4000-8000-000000000091",version:"91",owner:":1.23",path:"/org/freedesktop/NetworkManager/Settings/91",name:"Exact WireGuard",type:"wireguard",ssid:"",security:"none",active:false,autoconnect:true,priority:0,general:{allUsers:true,allUsersEditable:true,vpnEnabled:false,vpnId:"",vpnEditable:true,zone:"",metered:0},
        link:{type:"wireguard",applicable:true,interfaceName:"fixture-wg",privateKeyEditable:true,privateKeyFlags:0,listenPort:0,fwmark:0,mtu:1420,peerRoutes:true,peers:[]},securityDetails:{keyManagement:"none",enterpriseConfigured:false,applicable:false},proxy:{method:0,browserOnly:false,pacUrl:"",editable:true},dcb:{applicable:false,editable:false},ipv4:ip,ipv6:ip,ipv4Options:ipo,ipv6Options:ipo})
    QtObject{id:source;property var wifiActions:null;property var wifiObservedNetworks:[];property var wiredObservedDevices:[];property var wifiObservedActive:null;property bool wifiObservedEnabled:false;property real observedWifiLinkMbps:0;property bool ethernetSampleKnown:false;property string ethernetObservedName:"";property bool ethernetObservedConnected:false;property real ethernetObservedMbps:0}
    QtObject{
        id:fixture
        function submit(r,done){
            if(r.action==="read-type"&&r.type==="wireguard"){
                done({ok:true,type:"wireguard",devices:[{name:"fixture-wg",path:"/org/freedesktop/NetworkManager/Devices/9",managed:true,activated:false}],savedProfiles:[{id:h.profile.id,name:h.profile.name,nativeType:"wireguard",active:false}],notice:"READ ONLY"});return;
            }
            if(r.action==="list"&&r.type==="wireguard"){
                done({ok:true,owner:":1.23",profiles:[h.profile],vpnProfiles:[],firewallZones:[],devices:[]});return;
            }
            if(r.action==="edit"&&r.id===h.profile.id&&r.owner===h.profile.owner&&r.path===h.profile.path&&r.version===h.profile.version){
                h.lastDraft=r.draft;h.writes++;
                const link=Object.assign({},h.profile.link,r.draft.link??{});delete link.privateKey;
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
    function check(ok,why){if(!ok){console.error("NETWORK_WIREGUARD_UI_FAIL",stage,why);Qt.exit(1)}return ok}
    Timer{interval:200;repeat:true;running:true;onTriggered:{
        if(++h.ticks>90){h.check(false,"timeout");return;}
        const wg=get("networkWireGuardSettings"),save=get("networkProfileSave")
        if(h.stage===0){if(!h.check(h.click(get("networkMode_wireguard")),"actual WireGuard mode pointer"))return;h.stage++;return}
        if(h.stage===1){const gear=get("networkExtraProfileGear_0");if(!gear)return;if(!h.check(h.click(gear),"exact saved WireGuard gear pointer"))return;h.stage++;return}
        if(h.stage===2){const tab=get("networkProfileTab_link");if(!tab)return;if(!h.check(tab.labelText==="WireGuard"&&h.click(tab),"actual WireGuard tab"))return;h.stage++;return}
        if(h.stage===3){if(!wg)return;const routes=get("networkWireGuardPeerRoutes");if(!routes)return;h.reveal(routes);h.stage++;return}
        if(h.stage===4){const routes=get("networkWireGuardPeerRoutes");if(!h.check(h.click(routes)&&wg.option("peerRoutes")===false,"actual peer routes toggle"))return;h.reveal(save);h.stage++;return}
        if(h.stage===5){if(!h.check(h.click(save)&&h.writes===1&&h.lastDraft.link.peerRoutes===false&&!h.lastDraft.link.privateKey,"actual Gear Save exact receipt, no secret request"))return;h.stage++;return}
        if(h.stage===6){if(!h.check(wg.profile.version==="92"&&wg.option("peerRoutes")===false,"exact saved readback"))return;if(!h.check(h.click(get("networkProfilesBack")),"leave exact gear"))return;h.stage++;return}
        if(h.stage===7){const gear=get("networkExtraProfileGear_0");if(!gear)return;if(!h.check(h.click(gear),"reopen exact saved WireGuard profile"))return;h.stage++;return}
        if(h.stage===8){const tab=get("networkProfileTab_link");if(!tab)return;h.click(tab);h.stage++;return}
        if(h.stage===9){if(!wg)return;if(!h.check(wg.option("peerRoutes")===false&&h.writes===1&&get("networkWireGuardPrivateKey").text==="","cold Gear readback, stored key never shown"))return;console.info("NETWORK_WIREGUARD_UI_PASS");Qt.quit();}
    }}
}
