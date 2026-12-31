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
    property var ip:({method:"auto",addresses:[],gateway:"",dns:[],ignoreAutoDns:false,editable:true})
    property var ipo:({editable:true,neverDefault:false,mayFail:true,ignoreAutoRoutes:false,routeMetric:-1})
    property var base:({owner:":1.23",active:false,autoconnect:true,priority:0,general:{allUsers:true,allUsersEditable:true,vpnEnabled:false,vpnId:"",vpnEditable:true,zone:"",metered:0},securityDetails:{applicable:false},proxy:{method:0,editable:true},dcb:{applicable:false,editable:false},ipv4:ip,ipv6:ip,ipv4Options:ipo,ipv6Options:ipo})
    property string parentId:"01000000-0000-4000-8000-000000000033"
    property var tunnel:Object.assign({},base,{id:"01000000-0000-4000-8000-000000000031",version:"9",path:"/org/freedesktop/NetworkManager/Settings/31",name:"Fixture Tunnel",type:"ip-tunnel",link:{interfaceName:"tunnel0",parent:"",mode:2,local:"192.0.2.1",remote:"192.0.2.2",inputKey:"",outputKey:"",mtu:0,editableFields:["interfaceName","parent","mode","local","remote","inputKey","outputKey","mtu"]}})
    property var vlan:Object.assign({},base,{id:"01000000-0000-4000-8000-000000000032",version:"10",path:"/org/freedesktop/NetworkManager/Settings/32",name:"Fixture VLAN",type:"vlan",link:{interfaceName:"vlan0",parent:"eth-fixture",id:100,flags:1,clonedMac:"",mtu:1400,editableFields:["interfaceName","parent","id","flags","clonedMac","mtu"]}})
    property var parents:[{id:"eth-fixture",label:"eth-fixture // device",kind:"device",path:"/org/freedesktop/NetworkManager/Devices/9",nativeType:"802-3-ethernet",version:""},{id:parentId,label:"Fixture wired // profile",kind:"profile",path:"/org/freedesktop/NetworkManager/Settings/33",nativeType:"802-3-ethernet",version:"11"},{id:"wg-fixture",label:"WireGuard parent",kind:"device",path:"/org/freedesktop/NetworkManager/Devices/10",nativeType:"wireguard",version:""}]
    QtObject{id:source;property var wifiActions:null;property var wifiObservedNetworks:[];property var wiredObservedDevices:[];property var wifiObservedActive:null;property bool wifiObservedEnabled:false;property real observedWifiLinkMbps:0;property bool ethernetSampleKnown:false;property string ethernetObservedName:"";property bool ethernetObservedConnected:false;property real ethernetObservedMbps:0}
    QtObject{id:fixture
        function submit(r,done){
            const row=r.type==="ip-tunnel"?h.tunnel:r.type==="vlan"?h.vlan:null;
            if(r.action==="read-type"&&row){done({ok:true,type:r.type,devices:[],savedProfiles:[{id:row.id,name:row.name,nativeType:row.type,active:false}]});return}
            if(r.action==="list"&&row){done({ok:true,owner:":1.23",profiles:[row],parentChoices:h.parents,devices:[],vpnProfiles:[],firewallZones:[]});return}
            if(r.action==="edit"){
                const found=r.id===h.tunnel.id?h.tunnel:r.id===h.vlan.id?h.vlan:null;
                if(found&&r.owner===found.owner&&r.path===found.path&&r.version===found.version){
                    h.lastDraft=r.draft;h.writes++;const link=Object.assign({},found.link,r.draft.link??{});delete link.parentPath;delete link.parentKind;delete link.parentVersion;
                    const saved=Object.assign({},found,{version:String(Number(found.version)+1),link:link});if(found.type==="ip-tunnel")h.tunnel=saved;else h.vlan=saved;
                    done({ok:true,profile:saved,notice:"SAVED EXACT LINK"});return}}
            done({ok:false,notice:"no live operation"})
        }}
    NetworkW{id:window;screen:Quickshell.screens[0];networkSource:source;profileTransport:fixture;menuOpen:true}
    TestEvent{id:pointer}
    function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const x of i.children??[]){const r=find(x,n);if(r)return r;}return null}
    function get(n){return find(window.contentItem,n)}
    function option(name,i){const c=get(name);return !c?null:find(c.popup?.contentItem,name+"Option_"+i)??find(c.popup?.contentItem?.contentItem,name+"Option_"+i)??get(name+"Option_"+i)}
    function click(i){return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    function reveal(i){const sc=get("networkProfileEditor");if(!sc||!i)return false;const pos=i.mapToItem(sc.contentItem,0,0);sc.contentY=Math.max(0,Math.min(sc.contentHeight-sc.height,pos.y-sc.height/2));return true}
    function edit(item,txt){if(!item)return false;item.forceActiveFocus();item.remove(0,item.text.length);item.insert(0,txt);return true}
    function check(ok,why){if(!ok){console.error("NETWORK_VIRTUAL_LINK_UI_FAIL",stage,why);Qt.exit(1)}return ok}
    Timer{interval:200;repeat:true;running:true;onTriggered:{
        if(++h.ticks>150){h.check(false,"timeout");return}
        const ed=get("networkVirtualLinkSettings"),save=get("networkProfileSave");
        if(stage===0){const b=get("networkMode_ip-tunnel");get("networkModeRailView").reveal(b);stage++;return}
        if(stage===1){if(!check(click(get("networkMode_ip-tunnel")),"IP Tunnel rail pointer"))return;stage++;return}
        if(stage===2){const gear=get("networkExtraProfileGear_0");if(!gear)return;if(!check(click(gear),"exact tunnel Gear"))return;stage++;return}
        if(stage===3){const tab=get("networkProfileTab_link");if(!tab)return;if(!check(tab.labelText==="IP Tunnel"&&!get("networkProfileTab_security")&&!get("networkProfileTab_dcb")&&click(tab),"appropriate tunnel tabs"))return;stage++;return}
        if(stage===4){if(!ed)return;if(!check(edit(get("networkVirtualInterfaceInput"),"tunnel7")&&get("networkVirtualParentCombo").model.length===4&&click(get("networkVirtualParentCombo")),"device name and actual compatible parents"))return;stage++;return}
        if(stage===5){const r=option("networkVirtualParentCombo",2);if(!r)return;if(!check(click(r)&&ed.option("parent")===h.parentId&&click(get("networkTunnelMode")),"exact saved parent and mode menu"))return;stage++;return}
        if(stage===6){const r=option("networkTunnelMode",7);if(!r)return;if(!check(click(r)&&ed.mode===8&&ed.v6&&!ed.valid,"IP6GRE requires IPv6 endpoints"))return;h.reveal(get("networkTunnelLocalInput"));stage++;return}
        if(stage===7){if(!check(edit(get("networkTunnelLocalInput"),"2001:db8::1")&&edit(get("networkTunnelRemoteInput"),"2001:db8::2")&&ed.valid,"actual local/remote fields"))return;h.reveal(get("networkTunnelInputKeyInput"));stage++;return}
        if(stage===8){if(!check(edit(get("networkTunnelInputKeyInput"),"42")&&edit(get("networkTunnelOutputKeyInput"),"43")&&edit(get("networkVirtualMtuInput"),"1400"),"keys and MTU"))return;h.reveal(save);stage++;return}
        if(stage===9){if(!check(save.available&&click(save)&&h.writes===1,"actual SD save"))return;const d=h.lastDraft.link;if(!check(d.parent===h.parentId&&d.parentKind==="profile"&&d.parentVersion==="11"&&d.interfaceName==="tunnel7"&&d.mode===8&&d.remote==="2001:db8::2"&&d.inputKey==="42"&&d.outputKey==="43"&&d.mtu===1400,"exact tunnel draft"))return;stage++;return}
        if(stage===10){if(!check(h.tunnel.version==="10"&&ed.mode===8&&click(get("networkProfilesBack")),"cold tunnel receipt"))return;const b=get("networkMode_vlan");get("networkModeRailView").reveal(b);stage++;return}
        if(stage===11){if(!check(click(get("networkMode_vlan")),"VLAN rail pointer"))return;stage++;return}
        if(stage===12){const gear=get("networkExtraProfileGear_0");if(!gear)return;if(!check(click(gear),"exact VLAN gear"))return;stage++;return}
        if(stage===13){const tab=get("networkProfileTab_link");if(!tab)return;if(!check(tab.labelText==="VLAN"&&click(tab),"appropriate VLAN tab"))return;stage++;return}
        if(stage===14){if(!ed)return;if(!check(get("networkVirtualParentCombo").model.length===3&&edit(get("networkVirtualInterfaceInput"),"vlan4094")&&click(get("networkVirtualParentCombo")),"VLAN excludes incompatible WireGuard parent"))return;stage++;return}
        if(stage===15){const r=option("networkVirtualParentCombo",2);if(!r)return;if(!check(click(r)&&edit(get("networkVlanIdInput"),"4095")&&!ed.valid,"VLAN rejects reserved ID"))return;if(!check(edit(get("networkVlanIdInput"),"4094")&&ed.valid&&click(get("networkVlanClonePolicy")),"VLAN valid ID and MAC picker"))return;stage++;return}
        if(stage===16){const r=option("networkVlanClonePolicy",5);if(!r)return;if(!check(click(r)&&ed.clonePolicy==="custom","custom MAC"))return;h.reveal(get("networkVlanCloneMacInput"));stage++;return}
        if(stage===17){if(!check(edit(get("networkVlanCloneMacInput"),"02:01:02:03:04:05")&&edit(get("networkVirtualMtuInput"),"1600"),"VLAN custom MAC and MTU"))return;h.reveal(get("networkVlanFlag_2"));stage++;return}
        if(stage===18){if(!check(click(get("networkVlanFlag_2")),"GVRP"))return;h.reveal(get("networkVlanFlag_4"));stage++;return}
        if(stage===19){if(!check(click(get("networkVlanFlag_4")),"loose binding"))return;h.reveal(get("networkVlanFlag_8"));stage++;return}
        if(stage===20){if(!check(click(get("networkVlanFlag_8")),"MVRP"))return;h.reveal(save);stage++;return}
        if(stage===21){if(!check(save.available&&click(save)&&h.writes===2,"actual VLAN Save"))return;const d=h.lastDraft.link;if(!check(d.id===4094&&d.flags===15&&d.clonedMac==="02:01:02:03:04:05"&&d.mtu===1600&&d.parent===h.parentId&&d.interfaceName==="vlan4094","exact VLAN draft"))return;stage++;return}
        if(stage===22){if(!check(h.vlan.version==="11"&&ed.option("id")===4094&&ed.option("flags")===15,"saved VLAN receipt"))return;console.info("NETWORK_VIRTUAL_LINK_UI_PASS");Qt.quit()}
    }}
}
