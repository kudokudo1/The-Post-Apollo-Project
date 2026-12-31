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
    QtObject{
        id:fixture
        function submit(r,done){
            if(r.action==="read-type"&&r.type==="bond"){
                done({ok:true,type:"bond",devices:[{name:"bond0",path:"/org/freedesktop/NetworkManager/Devices/9",managed:true,activated:false}],savedProfiles:[{id:h.profile.id,name:h.profile.name,nativeType:"bond",active:false}],notice:"READ ONLY"});return;
            }
            if(r.action==="list"&&r.type==="bond"){
                done({ok:true,owner:":1.23",profiles:[h.profile],vpnProfiles:[],firewallZones:[],devices:[{name:"fixture-eth",path:"/org/freedesktop/NetworkManager/Devices/10",ready:true,active:false,permanentMac:h.memberMac}]});return;
            }
            if(r.action==="controller-member"&&r.id===h.profile.id&&r.owner===h.profile.owner&&r.path===h.profile.path&&r.version===h.profile.version){
                const old=h.profile.members[0];let member=null;
                if(r.operation==="add"&&!old&&r.draft.deviceMac===h.memberMac&&r.draft.devicePath.endsWith("/10")){
                    member={id:h.memberId,path:h.memberPath,owner:h.profile.owner,version:"1",name:r.draft.name,interfaceName:r.draft.deviceName,mtu:r.draft.mtu,active:false,editable:true};
                }else if(r.operation==="edit"&&old&&r.member?.id===old.id&&r.member.version===old.version){
                    member=Object.assign({},old,{name:r.draft.name,mtu:r.draft.mtu,version:"2"});
                }else if(r.operation==="detach"&&old&&r.member?.id===old.id&&r.member.version===old.version&&r.draft.confirmed){
                    member=Object.assign({},old,{version:"3"});
                }else {done({ok:false,notice:"MEMBER RECEIPT REFUSED"});return;}
                h.memberWrites++;h.profile=Object.assign({},h.profile,{members:r.operation==="detach"?[]:[member]});
                done({ok:true,profile:h.profile,member:member,notice:"EXACT PORT SAVED"});return;
            }
            if(r.action==="edit"&&r.id===h.profile.id&&r.owner===h.profile.owner&&r.path===h.profile.path&&r.version===h.profile.version){
                h.lastDraft=r.draft;h.writes++;const link=Object.assign({},h.profile.link,r.draft.link??{});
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
    function edit(i,t){if(!i)return false;reveal(i);i.forceActiveFocus();i.remove(0,i.text.length);i.insert(0,t);return true}
    function check(ok,why){if(!ok){console.error("NETWORK_BOND_UI_FAIL",stage,why);Qt.exit(1)}return ok}
    Timer{interval:220;repeat:true;running:true;onTriggered:{
        if(++h.ticks>110){h.check(false,"timeout");return;}
        const b=get("networkBondSettings"),save=get("networkProfileSave")
        if(h.stage===0){const mode=get("networkMode_bond");if(!mode)return;get("networkModeRailView").reveal(mode);if(!h.check(h.click(mode),"real Bond mode pointer"))return;h.stage++;return}
        if(h.stage===1){const gear=get("networkExtraProfileGear_0");if(!gear)return;if(!h.check(h.click(gear),"exact saved gear pointer"))return;h.stage++;return}
        if(h.stage===2){const ids=["general","link","proxy","ipv4","ipv6"],tabs=ids.map(x=>get("networkProfileTab_"+x));if(!tabs[0])return;if(!h.check(tabs.every(x=>x&&x.visible&&x.y===tabs[0].y)&&tabs[1].labelText==="Bond"&&!get("networkProfileTab_security")&&!get("networkProfileTab_dcb")&&h.click(tabs[1]),"five actual tabs and no inapplicable controls"))return;h.stage++;return}
        if(h.stage===3){if(!b)return;if(!h.check(b.mode==="active-backup"&&b.monitor==="mii"&&b.freq===100&&h.edit(get("networkBondInterfaceInput"),"bond9")&&b.draft.interfaceName==="bond9","native interface name"))return;const c=get("networkBondMode");h.reveal(c);if(!h.check(h.click(c),"open mode"))return;h.stage++;return}
        if(h.stage===4){const x=option("networkBondMode",2);if(!x)return;if(!h.check(h.click(x)&&b.mode==="balance-xor","XOR actual mode"))return;const c=get("networkBondMonitor");h.reveal(c);if(!h.check(h.click(c),"open monitor"))return;h.stage++;return}
        if(h.stage===5){const x=option("networkBondMonitor",1);if(!x)return;if(!h.check(h.click(x)&&b.monitor==="arp"&&!b.valid,"ARP requires target, no invalid save"))return;h.stage++;return}
        if(h.stage===6){const input=get("networkBondArpTargetsInput");h.edit(input,"192.0.2.1");input.insert(input.text.length,",");if(!h.check(input.text.endsWith(","),"incremental typing keeps comma"))return;input.insert(input.text.length," 192.0.2.2");if(!h.check(b.valid&&b.targets.length===2,"native ARP target entry"))return;const arrow=get("networkBondFrequencyUp");h.reveal(arrow);if(!h.check(h.click(arrow)&&b.freq===1001&&h.click(get("networkBondFrequencyDown"))&&b.freq===1000,"actual millisecond steppers"))return;h.stage++;return}
        if(h.stage===7){if(!h.check(h.edit(get("networkBondMtuInput"),"9000")&&b.draft.mtu===9000&&b.valid,"native bytes field"))return;h.reveal(save);h.stage++;return}
        if(h.stage===8){if(!h.check(h.click(save)&&h.writes===1&&h.lastDraft.link.mode==="balance-xor"&&h.lastDraft.link.interfaceName==="bond9"&&h.lastDraft.link.monitoring==="arp"&&h.lastDraft.link.frequency===1000&&h.lastDraft.link.arpTargets.length===2&&h.lastDraft.link.mtu===9000,"actual SD Save exact controller draft"))return;h.stage++;return}
        if(h.stage===9){if(!h.check(h.profile.version==="92"&&b.profile.version==="92"&&b.monitor==="arp","readback"))return;const c=get("networkBondMode");h.reveal(c);h.click(c);h.stage++;return}
        if(h.stage===10){const x=option("networkBondMode",4);if(!x)return;if(!h.check(h.click(x)&&b.mode==="802.3ad"&&b.monitor==="mii","unsupported ARP mode switches draft MII"))return;h.stage++;return}
        if(h.stage===11){if(!h.check(h.edit(get("networkBondUpDelayInput"),"200")&&h.edit(get("networkBondDownDelayInput"),"300")&&b.valid,"native delay values"))return;h.reveal(get("networkProfileSave"));h.stage++;return}
        if(h.stage===12){if(!h.check(h.click(get("networkProfilesBack"))&&h.writes===1&&!window.savedProfilesMode,"Cancel discards mode and delay without write"))return;h.stage++;return}
        if(h.stage===13){const gear=get("networkExtraProfileGear_0");if(!gear)return;if(!h.check(h.click(gear),"reopen exact profile"))return;h.stage++;return}
        if(h.stage===14){const tab=get("networkProfileTab_link");if(!tab)return;h.click(tab);h.stage++;return}
        if(h.stage===15){if(!b)return;if(!h.check(b.mode==="balance-xor"&&b.monitor==="arp"&&b.draft.interfaceName===undefined&&b.profile.link.mtu===9000&&h.writes===1,"cold exact readback and cancel intact"))return;h.stage++;return;}
        if(h.stage===16){const add=get("networkControllerMemberAdd");if(!add)return;h.reveal(add);if(!h.check(h.click(add),"actual controller Add"))return;h.stage++;return;}
        if(h.stage===17){const savePort=get("networkControllerPortSave");if(!savePort)return;h.edit(get("networkControllerPortName"),"New exact port");h.edit(get("networkControllerPortMtu"),"1500");h.reveal(savePort);if(!h.check(h.click(savePort)&&h.memberWrites===1&&h.profile.members[0]?.name==="New exact port","actual new inactive member Save"))return;h.stage++;return;}
        if(h.stage===18){const i=get("networkControllerMember_0"),e=get("networkControllerMemberEdit");if(!i||!e)return;h.reveal(i);if(!h.check(h.click(i)&&h.click(e),"actual selected port Edit"))return;h.stage++;return;}
        if(h.stage===19){const savePort=get("networkControllerPortSave");if(!savePort)return;h.edit(get("networkControllerPortName"),"Edited exact port");h.edit(get("networkControllerPortMtu"),"1600");h.reveal(savePort);if(!h.check(h.click(savePort)&&h.memberWrites===2&&h.profile.members[0]?.mtu===1600&&h.profile.members[0]?.version==="2","actual member edit, parent version unchanged"))return;h.stage++;return;}
        if(h.stage===20){const i=get("networkControllerMember_0"),d=get("networkControllerMemberDelete");if(!i||!d)return;h.reveal(i);if(!h.check(h.click(i)&&h.click(d),"actual selected member detach choice"))return;h.stage++;return;}
        if(h.stage===21){const x=get("networkControllerPortConfirmDetach");if(!x)return;h.reveal(x);if(!h.check(h.click(x)&&h.memberWrites===3&&h.profile.members.length===0&&h.writes===1&&h.profile.version==="92","exact detach retains controller saved version"))return;console.info("NETWORK_BOND_UI_PASS");Qt.quit();}
    }}
}

