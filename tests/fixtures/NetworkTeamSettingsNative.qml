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
        function beginGeneralPick(owner,spec,accepted,canceled){if(lease)return false;const q={owner:owner,accepted:accepted,canceled:canceled};lease=q;const n=count++;Qt.callLater(()=>{if(lease!==q)return;lease=null;if(n===1){q.canceled();return;}const path=Quickshell.env("PA_NETWORK_PICKER_ROOT")+"/"+(n===0?"selected.json":"invalid.json");q.accepted(["file://"+path.split("/").map(encodeURIComponent).join("/")]);});return true}
    }
    Component.onCompleted:CredenzaFilePicker.endpoint=fixturePicker

    property int stage:0
    property int ticks:0
    property int writes:0
    property int membersWritten:0
    property int reads:0
    property var lastDraft:null
    property var ip:({method:"auto",addresses:[],gateway:"",dns:[],ignoreAutoDns:false,editable:true})
    property var ipo:({editable:true,neverDefault:false,mayFail:true,ignoreAutoRoutes:false,routeMetric:-1})
    property var device:({path:"/org/freedesktop/NetworkManager/Devices/9",name:"fixture-eth",ready:true,active:false,permanentMac:"02:AA:BB:CC:DD:91"})
    property var port:({id:"02000000-0000-4000-8000-000000000002",version:"1",owner:":1.23",path:"/org/freedesktop/NetworkManager/Settings/24",name:"Fixture port",active:false,type:"802-3-ethernet",interfaceName:"fixture-eth",mtu:0,association:"uuid",editable:true})
    property var rawConfig:"{\"runner\":{\"name\":\"lacp\"},\"extra\":{\"keep\":true}}"
    property var profile:({id:"01000000-0000-4000-8000-000000000001",version:"42",owner:":1.23",path:"/org/freedesktop/NetworkManager/Settings/23",name:"Exact Team",type:"team",ssid:"",security:"none",active:false,autoconnect:true,priority:0,general:{allUsers:true,allUsersEditable:true,vpnEnabled:false,vpnId:"",vpnEditable:true,zone:"",metered:0},link:{type:"team",interfaceName:"team-fixture",mtu:1500,legacy:true,rawAvailable:true,structuredEditable:true,watcherEditable:true,watcher:{name:"ethtool",delay_up:0,delay_down:0},notifyPeersCount:0,notifyPeersInterval:-1,mcastRejoinCount:-1,mcastRejoinInterval:-1,hwaddr:"",runner:"lacp",hwaddrPolicy:"",active:true,fastRate:false,sysPrio:-1,minPorts:-1,aggPolicy:"",txHash:[],txBalancer:"",txBalancerInterval:-1,editableFields:["interfaceName","mtu","notifyPeersCount","notifyPeersInterval","mcastRejoinCount","mcastRejoinInterval","hwaddr","runner","hwaddrPolicy","active","fastRate","sysPrio","minPorts","aggPolicy","txHash","txBalancer","txBalancerInterval","watcher","rawConfig"]},members:[],securityDetails:{keyManagement:"none",enterpriseConfigured:false,applicable:false},proxy:{method:0,browserOnly:false,pacUrl:"",editable:true},dcb:{applicable:false,editable:false},ipv4:ip,ipv6:ip,ipv4Options:ipo,ipv6Options:ipo})
    QtObject{id:source;property var wifiActions:null;property var wifiObservedNetworks:[];property var wiredObservedDevices:[];property var wifiObservedActive:null;property bool wifiObservedEnabled:false;property real observedWifiLinkMbps:0;property bool ethernetSampleKnown:false;property string ethernetObservedName:"";property bool ethernetObservedConnected:false;property real ethernetObservedMbps:0}
    QtObject{
        id:fixture
        function submit(r,done){
            if(r.action==="read-type"&&r.type==="team"){done({ok:true,type:"team",devices:[],savedProfiles:[{id:h.profile.id,name:h.profile.name,nativeType:"team",active:false}],notice:"READ ONLY"});return;}
            if(r.action==="list"&&r.type==="team"){done({ok:true,owner:":1.23",profiles:[h.profile],vpnProfiles:[],firewallZones:[],devices:[h.device]});return;}
            if(r.id!==h.profile.id||r.owner!==h.profile.owner||r.path!==h.profile.path||r.version!==h.profile.version){done({ok:false,notice:"STALE"});return;}
            if(r.action==="read-team-config"){h.reads++;done({ok:true,teamConfig:{id:r.id,path:r.path,owner:r.owner,version:r.version,raw:h.rawConfig}});return;}
            if(r.action==="edit"){if(r.draft.link?.rawConfig!==undefined)h.rawConfig=r.draft.link.rawConfig;h.lastDraft=r.draft;h.writes++;h.profile=Object.assign({},h.profile,{link:Object.assign({},h.profile.link,r.draft.link??{}),version:String(Number(h.profile.version)+1)});done({ok:true,profile:h.profile,notice:"SAVED EXACT PROFILE"});return;}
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
    function check(ok,why){if(!ok){console.error("NETWORK_TEAM_UI_FAIL",stage,why);Qt.exit(1)}return ok}
    Timer{interval:200;repeat:true;running:true;onTriggered:{
        if(++h.ticks>100){h.check(false,"timeout");return;}
        const team=get("networkTeamSettings"),members=get("networkTeamMembers"),save=get("networkProfileSave")
        if(h.stage===0){const mode=get("networkMode_team"),rail=get("networkModeRailView");if(!mode||!rail)return;rail.reveal(mode);h.stage++;return;}
        if(h.stage===1){if(!h.check(h.click(get("networkMode_team")),"actual Team rail pointer"))return;h.stage++;return;}
        if(h.stage===2){const gear=get("networkExtraProfileGear_0");if(!gear)return;if(!h.check(h.click(gear),"exact Team gear"))return;h.stage++;return;}
        if(h.stage===3){const ids=["general","link","proxy","ipv4","ipv6"],tabs=ids.map(x=>get("networkProfileTab_"+x));if(!tabs[0])return;if(!h.check(tabs.every(x=>x&&x.visible)&&tabs[1].labelText==="Team"&&!get("networkProfileTab_security")&&!get("networkProfileTab_dcb")&&h.click(tabs[1]),"five exact tabs"))return;h.stage++;return;}
        if(h.stage===4){if(!team||!members)return;if(!h.check(h.showClick("networkTeam_mtuUp")&&team.option("mtu",0)===1501&&h.showClick("networkTeamAdvanced"),"actual MTU step and advanced button"))return;h.stage++;return;}
        if(h.stage===5){if(!h.check(h.showClick("networkTeam_notifyPeersCountUp")&&team.option("notifyPeersCount",0)===1&&h.showClick("networkTeamAdvanced_runner"),"actual General count and Runner tab"))return;h.stage++;return;}
        if(h.stage===6){if(!h.check(h.showClick("networkTeam_fastRate")&&team.option("fastRate",false)&&h.showClick("networkTeamHash_eth")&&team.option("txHash",[]).includes("eth")&&h.showClick("networkTeamAdvanced_watcher"),"actual LACP fast-rate and TX hash"))return;h.stage++;return;}
        if(h.stage===7){if(!h.check(h.showClick("networkTeam_delay_upUp")&&team.watcher.delay_up===1,"actual Ethernet watcher delay"))return;h.stage++;return;}
        if(h.stage===8){if(!h.check(!get("networkControllerMemberAdd").interactive&&h.showClick("networkProfileSave")&&h.writes===1&&h.lastDraft.link.mtu===1501&&h.lastDraft.link.notifyPeersCount===1&&h.lastDraft.link.fastRate===true&&h.lastDraft.link.txHash.includes("eth")&&h.lastDraft.link.watcher.delay_up===1,"SD parent Save exact advanced fields, not member draft"))return;h.stage++;return;}
        if(h.stage===9){if(!team||!members)return;if(!h.check(h.showClick("networkControllerMemberAdd"),"actual Add opens separate port transaction"))return;h.stage++;return;}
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
        if(h.stage===21){if(!team||!members)return;if(!h.check(team.option("mtu",0)===1501&&members.members.length===0&&h.writes===1&&h.membersWritten===3,"cold exact parent + detached membership readback"))return;h.showClick("networkTeamAdvanced");h.stage++;return;}
        if(h.stage===22){if(!h.check(h.showClick("networkTeamAdvanced_raw"),"actual raw JSON tab"))return;h.stage++;return;}
        if(h.stage===23){const load=get("networkTeamLoadRaw");if(!load)return;h.reveal(load);h.stage++;return;}
        if(h.stage===24){if(!h.check(h.click(get("networkTeamLoadRaw"))&&h.reads===1,"actual raw JSON explicit load"))return;h.stage++;return;}
        if(h.stage===25){const raw=get("networkTeamRawJson");if(!raw)return;if(!h.check(raw.text===h.rawConfig&&!raw.readOnly,"exact raw source visible "+JSON.stringify([raw.text,raw.readOnly,team.loadedReceipt,team.notice,team.rawText,h.rawConfig,team.structuredDirty,team.rawDraft])))return;raw.forceActiveFocus();raw.remove(0,raw.text.length);raw.insert(0,'{"runner":{"name":"broadcast"},"extra":{"keep":true}}');if(!h.check(team.rawDraft&&h.showClick("networkProfileSave")&&h.writes===2&&h.rawConfig.includes("broadcast"),"raw JSON edited and separately saved"))return;if(Quickshell.env("PA_TEAM_IMPORT_FIXTURE")==="1"){h.stage++;return;}console.info("NETWORK_TEAM_UI_PASS");Qt.quit();}
        if(h.stage===26){if(!team)return;h.reveal(get("networkTeamImportRaw"));h.stage++;return;}
        if(h.stage===27){if(!h.check(h.click(get("networkTeamImportRaw")),"actual Credenza import button"))return;h.stage++;return;}
        if(h.stage===28){if(team.pickerPending)return;if(!h.check(team.rawDraft&&team.rawText.includes('"imported":true')&&h.writes===2,"actual selected local JSON populates unsaved draft"))return;h.showClick("networkTeamImportRaw");h.stage++;return;}
        if(h.stage===29){if(team.pickerPending)return;if(!h.check(team.rawText.includes('"imported":true')&&team.notice.includes("CANCELLED"),"actual Credenza Cancel preserves prior staged JSON"))return;h.showClick("networkTeamImportRaw");h.stage++;return;}
        if(h.stage===30){if(team.pickerPending)return;if(!h.check(team.rawText.includes('"imported":true')&&team.notice.includes("REFUSED")&&h.writes===2,"duplicate-key import refusal preserves draft"))return;h.showClick("networkProfileSave");h.stage++;return;}
        if(h.stage===31){if(!h.check(h.writes===3&&h.rawConfig.includes('"imported":true'),"explicit SD Save after verified import"))return;console.info("NETWORK_TEAM_UI_PASS");Qt.quit();}
    }}
}
