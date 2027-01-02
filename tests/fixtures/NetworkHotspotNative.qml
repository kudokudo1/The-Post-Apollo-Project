import QtQuick
import QtTest
import Quickshell
import "widgets"
import "components" as Components
ShellRoot{
    id:h
    property int stage:0
    property int ticks:0
    property int reads:0
    property int creates:0
    property int starts:0
    property int stops:0
    property var device:({path:"/org/freedesktop/NetworkManager/Devices/7",name:"wifi-fixture",permanentMac:"02:00:00:00:00:07",ready:true,hotspotCapable:true,active:false})
    property var bad:({path:"/org/freedesktop/NetworkManager/Devices/8",name:"wifi-no-ap",permanentMac:"02:00:00:00:00:08",ready:true,hotspotCapable:false,active:false})
    property var profile:({id:"01000000-0000-4000-8000-000000000001",owner:":1.23",path:"/org/freedesktop/NetworkManager/Settings/7",name:"Fixture AP",ssid:"Fixture AP",security:"wpa-psk",version:"1",active:false,state:"INACTIVE",adapters:[device.path]})
    QtObject{id:source;property var wifiActions:null;property var wifiObservedNetworks:[];property var wiredObservedDevices:[];property var wifiObservedActive:null;property bool wifiObservedEnabled:false;property real observedWifiLinkMbps:0;property bool ethernetSampleKnown:false;property string ethernetObservedName:"";property bool ethernetObservedConnected:false;property real ethernetObservedMbps:0}
    QtObject{id:fixture
        function submit(r,done){
            if(r.action==="hotspot-list"){h.reads++;done({ok:true,owner:":1.23",devices:[h.device,h.bad],profiles:h.creates?[h.profile]:[],notice:"HOTSPOT INVENTORY"});return;}
            if(r.action==="list"&&r.type==="wifi"){const gear=Object.assign({},h.profile,{type:"wifi",accessPoint:true,hidden:false,autoconnect:false,priority:0,passwordEditable:true,link:{type:"wifi",mode:"ap",interfaceName:h.device.name,ssid:h.profile.ssid,ssidEditable:true,band:"",channel:0,macAddress:h.device.permanentMac,mtu:0,editableFields:["ssid"]},general:{vpnEnabled:false,vpnEditable:true},securityDetails:{keyManagement:"wpa-psk",passwordEditable:true,applicable:true},proxy:{method:0,editable:true},ipv4:{method:"shared",addresses:[],gateway:"",dns:[],ignoreAutoDns:false,editable:true},ipv6:{method:"disabled",addresses:[],gateway:"",dns:[],ignoreAutoDns:false,editable:true}});done({ok:true,owner:":1.23",profiles:[gear],devices:[h.device],vpnProfiles:[],firewallZones:[]});return;}
            if(r.action==="hotspot-create"&&r.owner===":1.23"&&r.adapter.path===h.device.path&&r.adapter.permanentMac===h.device.permanentMac&&r.ssid==="Fixture AP"&&r.password==="fixture-only"&&r.security==="wpa-psk"){
                h.creates++;done({ok:true,profile:h.profile,devices:[h.device,h.bad],notice:"HOTSPOT SAVED // INACTIVE"});return;}
            if(r.action==="hotspot-start"&&r.id===h.profile.id&&r.path===h.profile.path&&r.version===h.profile.version&&r.adapter.path===h.device.path){
                h.starts++;h.profile=Object.assign({},h.profile,{active:true,state:"ACTIVE"});h.device=Object.assign({},h.device,{active:true});done({ok:true,profile:h.profile,devices:[h.device,h.bad],notice:"HOTSPOT // ACTIVE"});return;}
            if(r.action==="hotspot-stop"&&r.id===h.profile.id&&r.path===h.profile.path&&r.confirmed===true){
                h.stops++;h.profile=Object.assign({},h.profile,{active:false,state:"INACTIVE"});h.device=Object.assign({},h.device,{active:false});done({ok:true,profile:h.profile,devices:[h.device,h.bad],notice:"HOTSPOT // INACTIVE"});return;}
            h.check(false,"unexpected action "+r.action);done({ok:false,notice:"REFUSED"});
        }
    }
    NetworkW{id:window;screen:Quickshell.screens[0];networkSource:source;profileTransport:fixture;menuOpen:true}
    TestEvent{id:pointer}
    function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const x of i.children??[]){const r=find(x,n);if(r)return r;}return null}
    function get(n){return find(window.contentItem,n)}
    function reveal(i){const sc=get("networkHotspotScroll");if(!sc||!i)return;const p=i.mapToItem(sc.contentItem,0,0);sc.contentY=Math.max(0,Math.min(sc.contentHeight-sc.height,p.y-sc.height/2));}
    function click(i){if(!i)return false;if(i.objectName.startsWith("networkMode_")){const rail=get("networkModeRailView");if(rail)rail.reveal(i);}else reveal(i);return pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    function edit(i,t){if(!click(i))return false;i.forceActiveFocus();i.remove(0,i.text.length);i.insert(0,t);return true;}
    function check(ok,msg){if(!ok){console.error("NETWORK_HOTSPOT_FAIL",stage,msg);Qt.exit(1);}return ok}
    Timer{interval:240;repeat:true;running:true;onTriggered:{
        if(++h.ticks>70){h.check(false,"timeout");return;}
        if(h.stage===0){const mode=get("networkMode_hotspot"),wifi=get("networkMode_wifi"),eth=get("networkMode_ethernet");if(!mode||!wifi||!eth)return;if(!h.check(wifi.mapToItem(window.contentItem,0,0).y<mode.mapToItem(window.contentItem,0,0).y&&mode.mapToItem(window.contentItem,0,0).y<eth.mapToItem(window.contentItem,0,0).y&&h.click(mode),"exact rail order and pointer"))return;h.stage++;return;}
        if(h.stage===1){const add=get("networkHotspotAdd");if(!add)return;const icon=get("networkTypeGlyph_hotspot");if(!h.check(icon?.item?.hotspot&&Qt.colorEqual(icon.item.coreInk,Components.Colors.magenta)&&Qt.colorEqual(icon.item.innerWaveInk,Components.Colors.white)&&Qt.colorEqual(get("networkTypeLabel_hotspot").color,Components.Colors.white),"selected Hotspot magenta cross and white inner waves/label"))return;
            const refresh=get("networkHotspotRefresh");if(!h.check(refresh?.label==="REFRESH"&&refresh.repeatArtwork&&find(refresh,"repeatLoadingOuroborosArtwork")?.phase==="success"&&Qt.colorEqual(refresh.idleForegroundColor,Components.Colors.yellow)&&Qt.colorEqual(refresh.idleBorderColor,Components.Colors.yellow)&&Qt.colorEqual(refresh.idleContentGlowColor,Components.Colors.yellow)&&h.reads===1&&h.click(refresh),"actual yellow Hotspot refresh, passive read"))return;h.stage=101;return;}
        if(h.stage===101){const add=get("networkHotspotAdd");if(!add)return;if(!h.check(window.selectedMode==="hotspot"&&h.reads===2&&h.creates===0&&h.starts===0&&h.click(add),"passive explicit refresh then add"))return;h.stage=2;return;}
        if(h.stage===2){const a=get("networkHotspotAdapter_0");if(!a)return;if(!h.check(!get("networkHotspotAdapter_1")&&h.click(a)&&h.edit(get("networkHotspotSsid"),"Fixture AP")&&h.edit(get("networkHotspotPassword"),"fixture-only")&&h.click(get("networkHotspotCancel")),"capability choice, masked draft and cancel"))return;h.stage++;return;}
        if(h.stage===3){const a=get("networkHotspotAdd");if(!a)return;if(!h.check(h.creates===0&&h.starts===0&&h.click(a),"cancel no write or activation"))return;h.stage++;return;}
        if(h.stage===4){const a=get("networkHotspotAdapter_0"),s=get("networkHotspotSsid"),p=get("networkHotspotPassword");if(!a||!s||!p)return;if(!h.check(s.text===""&&p.text===""&&h.click(a)&&h.edit(s,"Fixture AP")&&h.edit(p,"fixture-only"),"fresh input"))return;h.stage++;return;}
        if(h.stage===5){const save=get("networkHotspotSave");if(!save)return;if(!h.check(save.available&&h.click(save),"canonical SD Save"))return;h.stage++;return;}
        if(h.stage===6){const gear=get("networkHotspotGear_0");if(!gear)return;if(!h.check(h.creates===1&&h.starts===0&&h.click(gear),"actual saved AP gear pointer"))return;h.stage=60;return;}
        if(h.stage===60){const name=get("networkWifiProfileHeaderName");if(!name)return;if(!h.check(window.savedProfilesMode&&name.text==="Fixture AP"&&!get("networkProfileConnect")&&h.click(get("networkProfilesBack")),"real Gear exact identity, no ordinary Connect"))return;h.stage=61;return;}
        if(h.stage===61){const start=get("networkHotspotStart_0_0");if(!start)return;if(!h.check(h.creates===1&&h.starts===0&&h.profile.state==="INACTIVE"&&get("networkHotspotGear_0")&&h.click(start),"verified inactive receipt, separate start"))return;h.stage=7;return;}
        if(h.stage===7){const stop=get("networkHotspotStop_0");if(!stop)return;if(!h.check(h.starts===1&&h.profile.state==="ACTIVE"&&h.click(stop),"actual start receipt, explicit stop"))return;h.stage++;return;}
        if(h.stage===8){if(!get("networkHotspotStart_0_0"))return;if(!h.check(h.stops===1&&h.profile.state==="INACTIVE"&&h.click(get("networkMode_wifi")),"stop, Wi-Fi remains separate"))return;h.stage++;return;}
        if(h.stage===9){if(!h.check(window.selectedMode==="wifi"&&!get("networkHotspotAdd")&&h.creates===1&&h.starts===1&&h.stops===1,"no incidental actions"))return;console.info("NETWORK_HOTSPOT_PASS");Qt.quit();}
    }}
}
