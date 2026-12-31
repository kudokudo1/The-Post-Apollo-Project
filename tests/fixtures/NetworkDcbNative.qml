import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot{
    id:h
    property int stage:0
    property int ticks:0
    property int saves:0
    property var receipts:[]
    property string uuid:"04000000-0000-4000-8000-000000000004"
    function z(){return [0,0,0,0,0,0,0,0]}
    property var defaults:({"app-fcoe-flags":0,"app-iscsi-flags":0,"app-fip-flags":0,"app-fcoe-priority":-1,"app-iscsi-priority":-1,"app-fip-priority":-1,"priority-flow-control-flags":0,"priority-group-flags":0,"priority-flow-control":z(),"priority-group-id":z(),"priority-group-bandwidth":z(),"priority-bandwidth":z(),"priority-strict-bandwidth":z(),"priority-traffic-class":z(),"app-fcoe-mode":"fabric"})
    property var ip:({method:"auto",addresses:[],gateway:"",dns:[],ignoreAutoDns:false,editable:true})
    property var profile:({id:uuid,path:"/org/freedesktop/NetworkManager/Settings/4",owner:":1.23",version:"7",name:"Fictional wired",type:"ethernet",ssid:"",security:"none",active:false,autoconnect:true,priority:0,ipv4:ip,ipv6:ip,
        general:{allUsers:true,allUsersEditable:true,vpnEnabled:false,vpnId:"",vpnEditable:true,zone:"",metered:0},link:{mtu:0,autoNegotiate:true,speed:0,duplex:"",editableFields:["mtu","autoNegotiate","speed","duplex"]},
        dcb:{applicable:true,editable:true,configured:false,enabled:false,fields:defaults},proxy:{method:0,browserOnly:false,pacUrl:"",editable:true}})
    QtObject{id:wireNetwork;property var nmSettings:[{uuid:h.uuid}]}
    QtObject{id:wire;property string name:"fixture0";property bool connected:false;property bool hasLink:true;property real linkSpeed:1000;property var network:wireNetwork}
    QtObject{id:source;property var wifiActions:null;property var wifiObservedDevice:null;property var wifiObservedNetworks:[];property bool wifiObservedEnabled:false;property var wifiObservedActive:null;property real observedWifiLinkMbps:-1;property var wiredObservedDevices:[wire];property bool ethernetSampleKnown:true;property bool ethernetObservedConnected:false;property string ethernetObservedName:"fixture0";property real ethernetObservedMbps:1000}
    QtObject{id:fixture
        function submit(r,done){
            if(r.action==="list"){done({ok:true,profiles:[h.profile],owner:":1.23",devices:[]});return;}
            if(r.action==="edit"&&r.id===h.uuid&&r.path===h.profile.path&&r.owner===h.profile.owner&&r.version===h.profile.version&&r.draft.dcb){
                h.saves++;const d=r.draft.dcb;h.receipts=h.receipts.concat([d]);
                const on=d.enabled===true, fields=on?Object.assign({},h.profile.dcb.fields,d):Object.assign({},h.defaults);delete fields.enabled;
                h.profile=Object.assign({},h.profile,{version:String(7+h.saves),dcb:{applicable:true,editable:true,configured:on,enabled:on,fields:fields}});
                done({ok:true,profile:h.profile,notice:"VERIFIED DCB PROFILE"});return;
            }
            done({ok:false,notice:"REFUSED"});
        }
    }
    NetworkW{id:network;screen:Quickshell.screens[0];networkSource:source;profileTransport:fixture;menuOpen:true;selectedMode:"ethernet"}
    TestEvent{id:pointer}
    function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const x of i.children??[]){const a=find(x,n);if(a)return a;}return null}
    function get(n){return find(network.contentItem,n)}
    function option(combo,i){const box=get(combo);if(!box)return null;return find(box.popup?.contentItem,combo+"Option_"+i)??find(box.popup?.contentItem?.contentItem,combo+"Option_"+i)}
    function click(i){return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    function check(ok,msg){if(!ok){console.error("NETWORK_DCB_NATIVE_FAIL",stage,msg);Qt.exit(1)}return ok}
    function reveal(i){const sc=get("networkProfileEditor");if(!sc||!i)return false;const pt=i.mapToItem(sc.contentItem,0,0);sc.contentY=Math.max(0,Math.min(sc.contentHeight-sc.height,pt.y-sc.height/2));return true}
    function enter(input,text){input.forceActiveFocus();input.clear();input.insert(0,text)}
    Timer{interval:180;repeat:true;running:true;onTriggered:{
        if(++h.ticks>160){h.check(false,"timeout");return;}
        const master=get("networkDcbMaster"),save=get("networkProfileSave");
        if(h.stage===0){const gear=get("networkDeviceGear_0");if(!gear)return;if(!h.check(h.click(gear),"actual Ethernet gear"))return;h.stage++;return;}
        if(h.stage===1){const tab=get("networkProfileTab_dcb");if(!tab)return;if(!h.check(h.get("networkProfileTab_security").labelText==="802.1X"&&h.click(tab),"Ethernet retains 802.1X and actual DCB tab"))return;h.stage++;return;}
        if(h.stage===2){if(!master)return;
            const enable=get("networkDcbFlag_fcoe_1"),advertise=get("networkDcbFlag_fcoe_2"),will=get("networkDcbFlag_fcoe_4");
            if(!h.check(!master.selected&&!enable.interactive&&!advertise.interactive&&!will.interactive&&h.click(master)&&master.selected&&enable.interactive&&!advertise.interactive,"real master and flag dependencies"))return;
            if(!h.check(h.click(enable)&&advertise.interactive&&will.interactive&&h.click(advertise)&&h.click(will)&&enable.selected&&advertise.selected&&will.selected,"FCoE three native bit flags"))return;
            if(!h.check(h.click(get("networkDcbPriority_fcoe")),"app Priority dropdown"))return;h.stage++;return;}
        if(h.stage===3){const o=h.option("networkDcbPriority_fcoe",4);if(!o)return;if(!h.check(h.click(o),"FCoE priority 3"))return;if(!h.check(h.click(get("networkDcbFcoeMode")),"actual FCoE options dropdown"))return;h.stage++;return;}
        if(h.stage===4){const o=h.option("networkDcbFcoeMode",1);if(!o)return;if(!h.check(h.click(o),"VN2VN dropdown select"))return;
            if(!h.check(h.click(get("networkDcbFlag_iscsi_1"))&&h.click(get("networkDcbFlag_fip_1"))&&h.click(get("networkDcbFlag_flow_1"))&&h.click(get("networkDcbOptions_flow")),"actual iSCSI/FIP/flow row and Options"))return;h.stage++;return;}
        if(h.stage===5){const f=get("networkDcbFlow_3");if(!f)return;if(!h.check(h.click(f)&&f.selected&&h.click(get("networkDcbFlag_groups_1"))&&h.click(get("networkDcbOptions_groups")),"flow priority 3 and real Priority Groups Options"))return;h.stage++;return;}
        if(h.stage===6){const g=get("networkDcbGroupId_1");if(!g)return;h.reveal(g);h.stage++;return;}
        if(h.stage===7){if(!h.check(h.click(get("networkDcbGroupId_1")),"priority group selector"))return;h.stage++;return;}
        if(h.stage===8){const o=h.option("networkDcbGroupId_1",1);if(!o)return;if(!h.check(h.click(o),"group 1 dropdown"))return;const b=get("networkDcbPriorityBandwidth_1Input");h.reveal(b);h.stage++;return;}
        if(h.stage===9){const b=get("networkDcbPriorityBandwidth_1Input");if(!b)return;h.enter(b,"100");const g=get("networkDcbGroupBandwidth_0Input");h.reveal(g);h.stage++;return;}
        if(h.stage===10){const g=get("networkDcbGroupBandwidth_0Input");if(!g)return;h.enter(g,"90");if(!h.check(!get("networkDcbSettings").valid&&!save.interactive,"invalid group total disables save"))return;h.enter(get("networkDcbGroupBandwidth_1Input"),"10");if(!h.check(get("networkDcbSettings").valid&&save.interactive,"100% group total valid"))return;h.reveal(save);h.stage++;return;}
        if(h.stage===11){if(!h.check(h.click(save)&&h.saves===1&&h.profile.dcb.enabled,"actual typed save"))return;
            const r=h.receipts[0];if(!h.check(r.enabled&&r["app-fcoe-flags"]===7&&r["app-fcoe-priority"]===3&&r["app-fcoe-mode"]==="vn2vn"&&r["app-iscsi-flags"]===1&&r["app-fip-flags"]===1&&r["priority-flow-control"][3]===1&&r["priority-group-id"][1]===1&&r["priority-bandwidth"][1]===100&&r["priority-group-bandwidth"].join(",")==="90,10,0,0,0,0,0,0","exact DCB flags/mode/arrays in receipt"))return;
            h.reveal(master);h.stage++;return;}
        if(h.stage===12){const enable=h.get("networkDcbFlag_fcoe_1");if(!h.check(h.click(enable)&&!enable.selected&&!h.get("networkDcbFlag_fcoe_2").interactive&&h.get("networkDcbSettings").field("app-fcoe-priority",-1)===-1,"disable application clears only dependent priority and flags"))return;h.reveal(master);h.stage=120;return;}
        if(h.stage===120){if(!h.check(h.click(master)&&!master.selected,"explicit master off"))return;h.reveal(save);h.stage=13;return;}
        if(h.stage===13){if(!h.check(h.click(save)&&h.saves===2&&Object.keys(h.receipts[1]).length===1&&h.receipts[1].enabled===false&&!h.profile.dcb.enabled,"master disable only typed setting, no unrelated delete"))return;console.info("NETWORK_DCB_NATIVE_PASS");Qt.quit();}
    }}
}
