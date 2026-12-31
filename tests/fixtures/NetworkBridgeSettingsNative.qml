import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot{
    id:h
    property int stage:0
    property int ticks:0
    property int writes:0
    property int membersWritten:0
    property var lastDraft:null
    property var ip:({method:"auto",addresses:[],gateway:"",dns:[],ignoreAutoDns:false,editable:true})
    property var ipo:({editable:true,neverDefault:false,mayFail:true,ignoreAutoRoutes:false,routeMetric:-1})
    property var device:({path:"/org/freedesktop/NetworkManager/Devices/9",name:"fixture-eth",ready:true,active:false,permanentMac:"02:AA:BB:CC:DD:91"})
    property var port:({id:"02000000-0000-4000-8000-000000000002",version:"1",owner:":1.23",path:"/org/freedesktop/NetworkManager/Settings/24",name:"Fixture port",active:false,type:"802-3-ethernet",interfaceName:"fixture-eth",mtu:0,association:"uuid",editable:true})
    property var profile:({id:"01000000-0000-4000-8000-000000000001",version:"42",owner:":1.23",path:"/org/freedesktop/NetworkManager/Settings/23",name:"Exact Bridge",type:"bridge",ssid:"",security:"none",active:false,autoconnect:true,priority:0,general:{allUsers:true,allUsersEditable:true,vpnEnabled:false,vpnId:"",vpnEditable:true,zone:"",metered:0},link:{type:"bridge",interfaceName:"br-fixture",ageingTime:300,multicastSnooping:true,stp:true,priority:32768,forwardDelay:15,helloTime:2,maxAge:20,groupForwardMask:0,editableFields:["interfaceName","ageingTime","multicastSnooping","stp","priority","forwardDelay","helloTime","maxAge","groupForwardMask"],ranges:{ageingTime:[0,1000000],priority:[0,65535],forwardDelay:[0,30],helloTime:[0,10],maxAge:[0,40],groupForwardMask:[0,65535]}},members:[],securityDetails:{keyManagement:"none",enterpriseConfigured:false,applicable:false},proxy:{method:0,browserOnly:false,pacUrl:"",editable:true},dcb:{applicable:false,editable:false},ipv4:ip,ipv6:ip,ipv4Options:ipo,ipv6Options:ipo})
    QtObject{id:source;property var wifiActions:null;property var wifiObservedNetworks:[];property var wiredObservedDevices:[];property var wifiObservedActive:null;property bool wifiObservedEnabled:false;property real observedWifiLinkMbps:0;property bool ethernetSampleKnown:false;property string ethernetObservedName:"";property bool ethernetObservedConnected:false;property real ethernetObservedMbps:0}
    QtObject{
        id:fixture
        function submit(r,done){
            if(r.action==="read-type"&&r.type==="bridge"){done({ok:true,type:"bridge",devices:[],savedProfiles:[{id:h.profile.id,name:h.profile.name,nativeType:"bridge",active:false}],notice:"READ ONLY"});return;}
            if(r.action==="list"&&r.type==="bridge"){done({ok:true,owner:":1.23",profiles:[h.profile],vpnProfiles:[],firewallZones:[],devices:[h.device]});return;}
            if(r.id!==h.profile.id||r.owner!==h.profile.owner||r.path!==h.profile.path||r.version!==h.profile.version){done({ok:false,notice:"STALE"});return;}
            if(r.action==="edit"){h.lastDraft=r.draft;h.writes++;h.profile=Object.assign({},h.profile,{link:Object.assign({},h.profile.link,r.draft.link??{}),version:String(Number(h.profile.version)+1)});done({ok:true,profile:h.profile,notice:"SAVED EXACT PROFILE"});return;}
            if(r.action==="controller-member"){
                let member=h.port,rows=h.profile.members;
                if(r.operation==="add"&&rows.length===0&&r.draft.devicePath===h.device.path&&r.draft.deviceName===h.device.name&&r.draft.deviceMac===h.device.permanentMac){member=Object.assign({},h.port,{name:r.draft.name,mtu:r.draft.mtu});rows=[member];}
                else if(r.member?.id===member.id&&r.member?.version===member.version&&r.member?.owner===member.owner&&r.member?.path===member.path&&rows.length===1){if(r.operation==="edit"){member=Object.assign({},member,{version:"2",name:r.draft.name,mtu:r.draft.mtu});rows=[member];}else if(r.operation==="detach"&&r.draft.confirmed===true){member=Object.assign({},member,{version:"3"});rows=[];}else{done({ok:false});return;}}
                else{done({ok:false});return;}
                h.membersWritten++;h.port=member;h.profile=Object.assign({},h.profile,{members:rows});done({ok:true,member:member,profile:h.profile,notice:"EXACT MEMBER SETTLED"});return;
            }
            done({ok:false,notice:"NO LIVE OPERATIONS"})
        }
    }
    NetworkW{id:window;screen:Quickshell.screens[0];networkSource:source;profileTransport:fixture;menuOpen:true}
    TestEvent{id:pointer}
    function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const x of i.children??[]){const r=find(x,n);if(r)return r;}return null}
    function get(n){return find(window.contentItem,n)}
    function click(i){return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    function reveal(i){const sc=get("networkProfileEditor");if(!sc||!i)return false;const p=i.mapToItem(sc.contentItem,0,0);sc.contentY=Math.max(0,Math.min(sc.contentHeight-sc.height,p.y-sc.height/2));return true}
    function showClick(name){const item=get(name);return item&&reveal(item)&&click(item)}
    function check(ok,why){if(!ok){console.error("NETWORK_BRIDGE_UI_FAIL",stage,why);Qt.exit(1)}return ok}
    Timer{interval:200;repeat:true;running:true;onTriggered:{
        if(++h.ticks>100){h.check(false,"timeout");return;}
        const bridge=get("networkBridgeSettings"),members=get("networkBridgeMembers"),save=get("networkProfileSave")
        if(h.stage===0){const mode=get("networkMode_bridge"),rail=get("networkModeRailView");if(!mode||!rail)return;rail.reveal(mode);h.stage++;return;}
        if(h.stage===1){if(!h.check(h.click(get("networkMode_bridge")),"actual Bridge rail pointer"))return;h.stage++;return;}
        if(h.stage===2){const gear=get("networkExtraProfileGear_0");if(!gear)return;if(!h.check(h.click(gear),"exact Bridge gear"))return;h.stage++;return;}
        if(h.stage===3){const ids=["general","link","proxy","ipv4","ipv6"],tabs=ids.map(x=>get("networkProfileTab_"+x));if(!tabs[0])return;if(!h.check(tabs.every(x=>x&&x.visible)&&tabs[1].labelText==="Bridge"&&!get("networkProfileTab_security")&&!get("networkProfileTab_dcb")&&h.click(tabs[1]),"five exact tabs"))return;h.stage++;return;}
        if(h.stage===4){if(!bridge||!members)return;if(!h.check(bridge.stp&&members.members.length===0&&h.showClick("networkBridge_ageingTimeUp"),"actual ageing step"))return;h.stage++;return;}
        if(h.stage===5){if(!h.check(bridge.option("ageingTime",0)===301&&h.showClick("networkBridgeStp"),"STP toggle"))return;h.stage++;return;}
        if(h.stage===6){if(!h.check(!bridge.stp&&!get("networkBridge_forwardDelayUp").available&&!get("networkBridge_priorityDown").available&&h.showClick("networkBridgeMulticastSnooping"),"STP dependent controls disabled; IGMP separate"))return;h.stage++;return;}
        if(h.stage===7){if(!h.check(h.showClick("networkBridge_groupForwardMaskUp")&&bridge.option("groupForwardMask",0)===1,"plain mask is independently editable"))return;h.stage++;return;}
        if(h.stage===8){if(!h.check(!get("networkControllerMemberAdd").interactive&&h.showClick("networkProfileSave")&&h.writes===1&&h.lastDraft.link.ageingTime===301&&h.lastDraft.link.stp===false&&h.lastDraft.link.multicastSnooping===false&&h.lastDraft.link.groupForwardMask===1,"SD parent Save exact fields; disallow child while parent dirty"))return;h.stage++;return;}
        if(h.stage===9){if(!bridge||!members)return;if(!h.check(!bridge.stp&&h.showClick("networkControllerMemberAdd"),"actual Add opens separate port transaction"))return;h.stage++;return;}
        if(h.stage===10){if(!h.check(members.operation==="add"&&h.membersWritten===0&&h.showClick("networkControllerPortCancel")&&members.operation===""&&h.membersWritten===0,"nested Cancel writes nothing"))return;h.stage++;return;}
        if(h.stage===11){if(!h.check(h.showClick("networkControllerMemberAdd"),"open member again"))return;h.stage++;return;}
        if(h.stage===12){if(!h.check(h.showClick("networkControllerPortSave")&&h.membersWritten===1,"exact member SD Save"))return;h.stage++;return;}
        if(h.stage===13){if(!members||members.members.length!==1)return;if(!h.check(h.showClick("networkControllerMember_0"),"actual selected port row"))return;h.stage++;return;}
        if(h.stage===14){if(!h.check(h.showClick("networkControllerMemberEdit")&&members.operation==="edit","actual Edit exact port"))return;h.stage++;return;}
        if(h.stage===15){const input=get("networkControllerPortMtu");h.reveal(input);input.forceActiveFocus();input.remove(0,input.text.length);input.insert(0,"1600");if(!h.check(members.memberMtu==="1600"&&h.showClick("networkControllerPortSave")&&h.membersWritten===2&&h.port.mtu===1600,"exact port edit"))return;h.stage++;return;}
        if(h.stage===16){if(!h.check(h.showClick("networkControllerMember_0")&&h.showClick("networkControllerMemberDelete")&&members.operation==="detach"&&h.membersWritten===2,"Delete opens separate confirm, no mutation"))return;h.stage++;return;}
        if(h.stage===17){if(!h.check(h.showClick("networkControllerPortConfirmDetach")&&h.membersWritten===3&&h.profile.members.length===0,"explicit detach exact port"))return;h.stage++;return;}
        if(h.stage===18){if(!h.check(h.profile.version==="43"&&h.writes===1&&h.port.version==="3"&&h.click(get("networkProfilesBack")),"parent version unchanged by port transactions"))return;h.stage++;return;}
        if(h.stage===19){const gear=get("networkExtraProfileGear_0");if(!gear)return;if(!h.check(h.click(gear),"reopen cold gear"))return;h.stage++;return;}
        if(h.stage===20){const tab=get("networkProfileTab_link");if(!tab)return;h.click(tab);h.stage++;return;}
        if(h.stage===21){if(!bridge||!members)return;if(!h.check(!bridge.stp&&bridge.option("ageingTime",0)===301&&members.members.length===0&&h.writes===1&&h.membersWritten===3,"cold exact parent + detached membership readback"))return;console.info("NETWORK_BRIDGE_UI_PASS");Qt.quit();}
    }}
}
