import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot{
    id:h
    property int stage:0
    property int ticks:0
    property int writes:0
    property int memberWrites:0
    property string memberId:"01000000-0000-4000-8000-000000000092"
    property string memberPath:"/org/freedesktop/NetworkManager/Settings/92"
    property string memberMac:"02:11:22:33:44:55"
    property var lastDraft:null
    property var ip:({method:"auto",addresses:[],gateway:"",dns:[],ignoreAutoDns:false,editable:true})
    property var ipo:({editable:true,neverDefault:false,mayFail:true,ignoreAutoRoutes:false,routeMetric:-1})
    property var profile:({id:"01000000-0000-4000-8000-000000000091",version:"91",owner:":1.23",path:"/org/freedesktop/NetworkManager/Settings/91",name:"Exact Bond",type:"bond",members:[],ssid:"",security:"none",active:false,autoconnect:true,priority:0,general:{allUsers:true,allUsersEditable:true,vpnEnabled:false,vpnId:"",vpnEditable:true,zone:"",metered:0},
        link:{type:"bond",interfaceName:"bond0",mode:"active-backup",monitoring:"mii",frequency:100,upDelay:200,downDelay:300,arpTargets:[],primary:"",mtu:1500,advancedOptions:["use_carrier"],editableFields:["interfaceName","mode","monitoring","frequency","upDelay","downDelay","arpTargets","primary","mtu"]},securityDetails:{keyManagement:"none",enterpriseConfigured:false,applicable:false},proxy:{method:0,browserOnly:false,pacUrl:"",editable:true},dcb:{applicable:false,editable:false},ipv4:ip,ipv6:ip,ipv4Options:ipo,ipv6Options:ipo})
    QtObject{id:source;property var wifiActions:null;property var wifiObservedNetworks:[];property var wiredObservedDevices:[];property var wifiObservedActive:null;property bool wifiObservedEnabled:false;property real observedWifiLinkMbps:0;property bool ethernetSampleKnown:false;property string ethernetObservedName:"";property bool ethernetObservedConnected:false;property real ethernetObservedMbps:0}
    property int prepares:0
    QtObject{id:fixture
        function submit(r,done){
            if(r.action==="read-type"){done({ok:true,type:r.type,devices:[],savedProfiles:[],notice:"READ ONLY"});return;}
            if(r.action==="prepare-create"&&r.type==="bond"){
                h.prepares++;const template=Object.assign({},h.profile,{newDraft:true,name:"Bond 1",autoconnect:false,priority:0});delete template.id;delete template.path;delete template.version;
                done({ok:true,type:"bond",owner:":1.23",template:template,devices:[],vpnProfiles:[],firewallZones:[],notice:"NEW DRAFT"});return;
            }
            if(r.action==="create-profile"&&r.type==="bond"&&r.owner===":1.23"&&r.draft.name==="Bond 1"&&r.draft.autoconnect===false&&r.draft.link.interfaceName==="bond9"){
                h.writes++;h.lastDraft=r.draft;h.profile=Object.assign({},h.profile,{name:r.draft.name,autoconnect:false,link:Object.assign({},h.profile.link,r.draft.link),version:"1"});
                done({ok:true,profile:h.profile,notice:"PROFILE SAVED // INACTIVE"});return;
            }
            done({ok:false,notice:"UNEXPECTED REQUEST"});
        }
    }
    NetworkW{id:window;screen:Quickshell.screens[0];networkSource:source;profileTransport:fixture;menuOpen:true}
    TestEvent{id:pointer}
    function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const x of i.children??[]){const r=find(x,n);if(r)return r;}return null}
    function get(n){return find(window.contentItem,n)}
    function option(name,i){const c=get(name);return !c?null:find(c.popup?.contentItem,name+"Option_"+i)??find(c.popup?.contentItem?.contentItem,name+"Option_"+i)??get(name+"Option_"+i)}
    function click(i){return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    function reveal(i){const sc=get("networkProfileEditor");if(!sc||!i)return false;const p=i.mapToItem(sc.contentItem,0,0);sc.contentY=Math.max(0,Math.min(sc.contentHeight-sc.height,p.y-sc.height/2));return true}
    function edit(i,t){if(!i)return false;reveal(i);i.forceActiveFocus();i.remove(0,i.text.length);i.insert(0,t);return true}
    function check(ok,why){if(!ok){console.error("NETWORK_BOND_UI_FAIL",stage,why);Qt.exit(1)}return ok}
    Timer{interval:220;repeat:true;running:true;onTriggered:{
        if(++h.ticks>55){h.check(false,"timeout "+h.stage);return;}
        const pane=get("networkSavedProfilePane"),add=get("networkAddProfile"),save=get("networkProfileSave")
        if(h.stage===0){const mode=get("networkMode_bond");if(!mode)return;get("networkModeRailView").reveal(mode);if(!h.check(h.click(mode),"Bond mode"))return;h.stage++;return;}
        if(h.stage===1){if(!add||!add.interactive)return;if(!h.check(h.click(add),"actual Add Network"))return;h.stage++;return;}
        if(h.stage===2){if(!pane?.selected)return;if(!h.check(pane.creatingProfile&&pane.selected.newDraft&&!pane.selected.id&&!pane.autoconnect&&h.prepares===1&&h.writes===0,"draft only"))return;h.click(get("networkProfilesBack"));h.stage++;return;}
        if(h.stage===3){if(!add||!add.interactive)return;if(!h.check(h.writes===0&&h.click(add),"cancel and reopen"))return;h.stage++;return;}
        if(h.stage===4){if(!pane?.selected)return;h.click(get("networkProfileTab_link"));h.stage++;return;}
        if(h.stage===5){const input=get("networkBondInterfaceInput");if(!input)return;if(!h.check(h.edit(input,"bond9"),"edit new interface"))return;h.reveal(save);h.stage++;return;}
        if(h.stage===6){if(!h.check(h.click(save)&&h.writes===1,"actual SD save"))return;h.stage++;return;}
        if(h.stage===7){if(!h.check(!pane.creatingProfile&&pane.selected?.id===h.profile.id&&!pane.selected.active&&!pane.selected.autoconnect&&save.saved&&h.prepares===2&&h.writes===1,"new saved exact receipt"))return;console.info("NETWORK_CREATE_UI_PASS");Qt.quit();}
    }}
}
