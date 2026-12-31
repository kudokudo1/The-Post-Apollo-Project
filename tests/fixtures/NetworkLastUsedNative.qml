import QtQuick
import QtTest
import Quickshell
import "widgets"
import "services/hub/ApolloHubTimePolicy.js" as LocalTime
ShellRoot{
    id:h
    property int stage:0
    property int ticks:0
    property int reads:0
    property int lists:0
    property string exactId:"01000000-0000-4000-8000-000000000001"
    property string wiredId:"04000000-0000-4000-8000-000000000004"
    property real stamp:1760000000
    property var ip:({method:"auto",addresses:[],gateway:"",dns:[],ignoreAutoDns:false,editable:true})
    property var ipo:({editable:true,neverDefault:false,mayFail:true,ignoreAutoRoutes:false,routeMetric:-1})
    property var profile:({id:exactId,version:"42",owner:":1.23",path:"/org/freedesktop/NetworkManager/Settings/23",name:"Exact profile",type:"wifi",ssid:"Same SSID",security:"wpa-psk",passwordEditable:true,active:true,hidden:false,autoconnect:true,priority:0,
        general:{allUsers:false,allUsersEditable:true,vpnEnabled:false,vpnId:"",vpnEditable:true,zone:"",metered:0},
        link:{mode:"infrastructure",band:"",channel:0,bssid:"",macAddress:"",hidden:false,mtu:0,editableFields:["hidden","mtu"]},
        securityDetails:{keyManagement:"wpa-psk",passwordEditable:true,enterpriseConfigured:false,applicable:true},
        proxy:{method:0,browserOnly:false,pacUrl:"",editable:true},dcb:{applicable:false,editable:false},ipv4:ip,ipv6:ip,ipv4Options:ipo,ipv6Options:ipo})
    property var wireProfile:({id:wiredId,version:"10",owner:":1.23",path:"/org/freedesktop/NetworkManager/Settings/24",name:"Exact wired",type:"ethernet",ssid:"",security:"none",active:true,autoconnect:true,priority:0,general:{allUsers:true,allUsersEditable:true,vpnEnabled:false,vpnId:"",vpnEditable:true,zone:"",metered:0},
        link:{mtu:0,autoNegotiate:true,speed:0,duplex:"",editableFields:["mtu","autoNegotiate","speed","duplex"]},
        securityDetails:{keyManagement:"none",enterpriseConfigured:false,applicable:true},proxy:{method:0,browserOnly:false,pacUrl:"",editable:true},dcb:{applicable:true,editable:true,configured:false,fields:{"app-fcoe-flags":0,"app-fip-flags":0,"app-iscsi-flags":0,"app-fcoe-priority":-1,"app-fip-priority":-1,"app-iscsi-priority":-1,"priority-flow-control-flags":0,"priority-group-flags":0,"app-fcoe-mode":"fabric"}},ipv4:ip,ipv6:ip,ipv4Options:ipo,ipv6Options:ipo})

    QtObject{id:source;property var wifiActions:null;property var wifiObservedDevice:null;property var wifiObservedNetworks:[];property bool wifiObservedEnabled:true;property var wifiObservedActive:null;property real observedWifiLinkMbps:0;property var wiredObservedDevices:[];property bool ethernetSampleKnown:false;property bool ethernetObservedConnected:false;property string ethernetObservedName:"";property real ethernetObservedMbps:0;property bool connectionEditorBusy:false;property string connectionEditorNotice:""}
    QtObject{id:fixture
        function submit(r,done){
            if(r.action==="read-type"&&r.type==="last-used"){
                h.reads++;done({ok:true,type:r.type,devices:[],savedProfiles:[
                    {id:h.wiredId,path:h.wireProfile.path,owner:h.wireProfile.owner,version:"10",name:"Exact wired",modeId:"ethernet",nativeType:"802-3-ethernet",profileType:"ethernet",timestamp:h.stamp,editable:true,active:true},
                    {id:h.exactId,path:h.profile.path,owner:h.profile.owner,version:"42",name:"VPN fixture",modeId:"vpn-gp",nativeType:"vpn",profileType:"",timestamp:h.stamp-30,editable:true,active:false}
                ],trashExcludedCount:2,unavailableTimeCount:3});return;
            }
            if(r.action==="list"&&r.type==="ethernet"){
                h.lists++;const other=Object.assign({},h.wireProfile,{path:"/org/freedesktop/NetworkManager/Settings/99",name:"WRONG PATH"});done({ok:true,owner:":1.23",profiles:[other,h.wireProfile],vpnProfiles:[],firewallZones:[],devices:[]});return;
            }
            h.fail("unexpected action "+r.action+" "+r.type);
        }
    }
    NetworkW{id:window;screen:Quickshell.screens[0];networkSource:source;profileTransport:fixture;menuOpen:true}
    TestEvent{id:pointer}
    function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const x of i.children??[]){const r=find(x,n);if(r)return r;}return null}
    function get(n){return find(window.contentItem,n)}
    function click(i){return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    function fail(msg){console.error("NETWORK_LAST_USED_FAIL",stage,msg);Qt.exit(1)}
    function check(ok,msg){if(!ok)fail(msg);return ok}
    Timer{interval:220;repeat:true;running:true;onTriggered:{
        if(++h.ticks>100){h.fail("timeout");return;}
        if(h.stage===0){const b=get("networkMode_last-used"),bt=get("networkMode_bluetooth");if(!b||!bt)return;if(!h.check(b.mapToItem(window.contentItem,0,0).y<bt.mapToItem(window.contentItem,0,0).y&&b.labelText==="Memory"&&h.click(b),"first rail pointer"))return;h.stage=1;return;}
        if(h.stage===1){const a=get("networkExtraProfile_0"),b=get("networkExtraProfile_1"),gear=get("networkExtraProfileGear_0");if(!a||!b||!gear)return;const read=LocalTime.snapshot(h.stamp*1000,false);
            if(!h.check(window.selectedMode==="last-used"&&a.text.includes("ACTIVE CONNECTION")&&a.text.includes(read.displayTime)&&b.text.includes("GlobalProtect")&&b.text.includes("SAVED")&&!!get("networkExtraProfileGear_1")&&get("networkRecentExcluded").text==="3 WITHOUT USE TIME // 2 QUARANTINED EXCLUDED"&&!get("networkSavedProfiles"),"actual recents labels, status, exact supported VPN gear"))return;
            window.use24Hour=true;h.stage=2;return;}
        if(h.stage===2){const a=get("networkExtraProfile_0"),read=LocalTime.snapshot(h.stamp*1000,true);if(!h.check(a.text.includes(read.displayTime)&&a.text.includes(read.localDate)&&window.recentTime(0)==="TIME UNAVAILABLE"&&h.click(get("networkExtraProfileGear_0")),"Clock preference and actual pointer gear"))return;h.stage=3;return;}
        if(h.stage===3){const name=get("networkProfileName"),link=get("networkProfileTab_link");if(!name||!link)return;
            if(!h.check(window.selectedMode==="last-used"&&window.currentGearProfileType==="ethernet"&&name.text==="Exact wired"&&link.labelText==="Ethernet"&&h.lists===1&&h.click(get("networkProfilesBack")),"actual exact receipt filters wrong path and correct editor"))return;h.stage=4;return;}
        if(h.stage===4){if(!get("networkExtraProfile_0")||h.reads<2)return;
            if(!h.check(window.selectedMode==="last-used"&&!window.savedProfilesMode&&window.profileContext===null&&window.recentGearType===""&&h.reads===2&&h.lists===1,"return to refreshed exact recents"))return;console.info("NETWORK_LAST_USED_PASS");Qt.quit();}
    }}
}
