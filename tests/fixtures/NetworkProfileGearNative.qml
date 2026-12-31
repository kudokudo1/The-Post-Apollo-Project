import QtQuick
import QtTest
import Quickshell
import qs.components as Components
import "modules/NetworkReadPolicy.js" as ReadPolicy
import "widgets"
ShellRoot{
    id:h
    property int stage:0
    property int ticks:0
    property int writes:0
    property int disconnects:0
    property real dashboardDisconnectWidth:0
    property bool capturing:false
    property var lastDraft:null
    property bool deferSave:false
    property var finishSave:null
    property string exactId:"01000000-0000-4000-8000-000000000001"
    property string otherId:"02000000-0000-4000-8000-000000000002"
    property bool listVpns:false
    property string vpnId:"03000000-0000-4000-8000-000000000003"
    property string otherVpnId:"03000000-0000-4000-8000-000000000004"
    property string wiredId:"04000000-0000-4000-8000-000000000004"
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
    property string btId:"05000000-0000-4000-8000-000000000005"
    property var btProfile:({id:btId,version:"5",owner:":1.23",path:"/org/freedesktop/NetworkManager/Settings/26",name:"Exact Bluetooth",type:"bluetooth",active:false,autoconnect:true,priority:3,
        general:wireProfile.general,link:{type:"bluetooth",deviceAddress:"02:01:02:03:04:05",networkType:"panu",interfaceName:"preserved-fixture",editableFields:[]},securityDetails:{applicable:false},dcb:{applicable:false,editable:false},
        proxy:{method:0,browserOnly:false,pacUrl:"",editable:true},ipv4:ip,ipv6:ip,ipv4Options:ipo,ipv6Options:ipo})
    QtObject{id:bt;property string name:"Paired Fixture";property string address:"02:01:02:03:04:05";property bool paired:true;property bool blocked:false;property bool pairing:false;property bool connected:false}
    QtObject{id:wrongBt;property string name:"Wrong Fixture";property string address:"02:01:02:03:04:06";property bool paired:true;property bool blocked:false;property bool pairing:false;property bool connected:false}
    QtObject{id:btAdapter;property string name:"Fixture adapter";property bool enabled:true;property var devices:({values:[bt,wrongBt]})}
    QtObject{id:blue;property var defaultAdapter:btAdapter}
    QtObject{id:wifi;property string name:"Same SSID";property bool known:true;property bool connected:true;property bool stateChanging:false;property real signalStrength:.75;property var nmSettings:[{uuid:h.exactId}]}
    QtObject{id:wireNetwork;property var nmSettings:[{uuid:h.wiredId}]}
    QtObject{id:wire;property string name:"fixture0";property bool connected:true;property bool hasLink:true;property var network:wireNetwork}
    QtObject{
        id:source;property var wifiActions:null;property var wifiObservedDevice:({name:"fixturewifi"});property var wifiObservedNetworks:[wifi];property bool wifiObservedEnabled:true;property var wifiObservedActive:wifi;property real observedWifiLinkMbps:144;property var wiredObservedDevices:[wire];property bool ethernetSampleKnown:true;property bool ethernetObservedConnected:true;property string ethernetObservedName:"fixture0";property real ethernetObservedMbps:1000;property bool connectionEditorBusy:false;property string connectionEditorNotice:""
        function requestConnectionManager(){return false}
    }
    QtObject{
        id:fixture
        function submit(r,done){
            if(r.action==="list"){
                const same=Object.assign({},h.profile,{id:h.otherId,name:"WRONG SAME SSID",path:"/org/freedesktop/NetworkManager/Settings/25",active:false});
                done({ok:true,owner:":1.23",profiles:r.type==="ethernet"?[h.wireProfile]:r.type==="bluetooth"?[h.btProfile]:[same,h.profile],vpnProfiles:h.listVpns?[{id:h.otherVpnId,name:"Fixture VPN"},{id:h.vpnId,name:"Fixture VPN"}]:[],firewallZones:["home","public"],devices:[]});return
            }
            if(r.action==="edit"&&r.id===h.exactId&&r.owner===":1.23"&&r.path===h.profile.path&&r.version===h.profile.version){
                h.lastDraft=r.draft;h.writes++;
                const next=Object.assign({},h.profile,r.draft,{version:"43"});for(const g of ["general","link","proxy","ipv4Options","ipv6Options"])if(r.draft[g])next[g]=Object.assign({},h.profile[g],r.draft[g]);if(r.draft.general?.vpnId!==undefined)next.general.vpnEnabled=!!r.draft.general.vpnId;
                if(h.deferSave){h.finishSave=()=>{h.profile=next;done({ok:true,profile:next,notice:"SAVED EXACT PROFILE"});};return;}h.profile=next;done({ok:true,profile:next,notice:"SAVED EXACT PROFILE"});return
            }
            if(r.action==="disconnect"&&r.confirmed===true&&r.id===h.exactId&&r.owner===h.profile.owner&&r.path===h.profile.path&&r.version===h.profile.version&&h.profile.active){h.disconnects++;h.profile=Object.assign({},h.profile,{active:false});wifi.connected=false;done({ok:true,profile:h.profile,notice:"PROFILE NO LONGER ACTIVE"});return;}
            done({ok:false,notice:"REFUSED"})
        }
    }
    NetworkW{id:window;screen:Quickshell.screens[0];networkSource:source;profileTransport:fixture;bluetoothSource:blue;menuOpen:true}
    TestEvent{id:pointer}
    function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const x of i.children??[]){const r=find(x,n);if(r)return r;}return null}
    function get(n){return find(window.contentItem,n)}
    function option(comboName,i){const c=get(comboName);if(!c)return null;const name=comboName+"Option_"+i;return find(c.popup?.contentItem,name)??find(c.popup?.contentItem?.contentItem,name)??get(name)}
    function click(i){return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    function reveal(i){const sc=get("networkProfileEditor");if(!sc||!i)return false;const pos=i.mapToItem(sc.contentItem,0,0);sc.contentY=Math.max(0,Math.min(sc.contentHeight-sc.height,pos.y-sc.height/2));return true}
    function tabsFit(){const strip=get("networkProfileModeStrip"),type=get("networkProfileTab_link")?.labelText,wifi=type==="Wi-Fi",bt=type==="Bluetooth",ids=bt?["general","link","proxy","ipv4","ipv6"]:wifi?["general","link","security","proxy","ipv4","ipv6"]:["general","link","security","dcb","proxy","ipv4","ipv6"],tabs=ids.map(id=>get("networkProfileTab_"+id));return !!strip&&(!(wifi||bt)||!get("networkProfileTab_dcb"))&&(!bt?tabs[2]?.labelText===(wifi?"Security":"802.1X"):!get("networkProfileTab_security"))&&tabs.every(t=>t&&t.visible&&t.width>=23&&t.height>=26&&t.y===tabs[0].y&&t.x>=0&&t.x+t.width<=strip.width+0.1&&t.documentLabelItem.contentWidth<=t.width-2)&&tabs[tabs.length-2].labelText==="IPv4"&&tabs[tabs.length-1].labelText==="IPv6";}
    function fail(msg){console.error("NETWORK_PROFILE_GEAR_FAIL",stage,msg);Qt.exit(1)}
    Timer{interval:180;repeat:true;running:true;onTriggered:{
        if(h.capturing)return;if(++h.ticks>180){h.fail("timeout");return}
        const tab=id=>h.get("networkProfileTab_"+id);
        if(h.stage===0){const g=h.get("networkDeviceGear_0");if(!g)return;h.dashboardDisconnectWidth=h.get("networkDeviceAction_0")?.width??0;if(!g.interactive||!h.click(g)){h.fail("exact row gear pointer");return}h.stage=90;return;}
        if(h.stage===90){const toggle=h.get("networkProfileAutoVpn"),notice=h.get("networkVpnAvailabilityNotice");if(!toggle||!notice)return;if(toggle.interactive||toggle.selected||!notice.text.includes("NO SAVED NETWORKMANAGER VPN PROFILES")||h.writes!==0){h.fail("no VPN honest unavailable state");return;}h.listVpns=true;if(!h.click(h.get("networkProfilesRefresh"))){h.fail("refresh saved VPN inventory");return;}h.stage=91;return;}
        if(h.stage===91){const toggle=h.get("networkProfileAutoVpn");if(!toggle)return;if(!toggle.interactive||toggle.selected||h.get("networkVpnAvailabilityNotice")||h.writes!==0){h.fail("real saved VPNs enable option without write");return;}h.stage=1;return;}
        if(h.stage===1){const name=h.get("networkWifiProfileHeaderName");if(!name)return;if(h.get("networkProfileName")){h.fail("redundant Wi-Fi Profile Name field remains visible");return;}const ssid=h.get("networkProfileSsidCaption");if(!ssid||ssid.face.documentSelectionValue!=="SSID // Same SSID"||!ssid.face.text.includes('<font color="'+String(Components.Colors.white)+'">//</font>')||ssid.runs(true)!=='<font color="'+String(Components.Colors.cyan)+'">SSID // Same SSID</font>'){h.fail("exact gear slash white and cyan hash");return;}const field=h.get("networkWifiProfileHeaderNameInput");if(!field||!field.font.underline||!h.click(field)||!field.activeFocus){h.fail("editable underlined title pointer");return;}field.selectAll();field.remove(field.selectionStart,field.selectionEnd);field.insert(0,"wifi");h.stage=101;return;}
        if(h.stage===101){const name=h.get("networkWifiProfileHeaderName"),field=h.get("networkWifiProfileHeaderNameInput");if(name.text!=="wifi"||!h.tabsFit()||!tab("general")?.selected||!h.click(h.get("networkProfileAutoconnect"))){h.fail("exact UUID not same SSID and actual general tab "+JSON.stringify([name.text,h.tabsFit(),tab("general")?.selected,field.activeFocus,field.Window.active]));return}h.reveal(h.get("networkPriorityUp"));h.capturing=true;h.get("networkWindowFrame").grabToImage(img=>{if(!img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/network-hash-gear.png")){h.fail("profile hash capture");return;}h.capturing=false;h.stage=2;});return;}
        if(h.stage===2){const up=h.get("networkPriorityUp"),down=h.get("networkPriorityDown"),field=h.get("networkProfilePriorityInput"),toggle=h.get("networkProfileAutoconnect");if(!up||!down||!field||!toggle)return;if(up.available||down.available||field.enabled||up.parent.opacity>=1||field.text!=="0"){h.fail("unchecked makes the whole priority row unavailable");return;}h.click(up);h.click(down);h.click(field);if(field.text!=="0"||field.activeFocus||h.writes!==0){h.fail("disabled controls mutated draft or took focus");return;}if(!h.click(toggle)){h.fail("re-enable auto-connect");return;}h.stage=201;return;}
        if(h.stage===201){const up=h.get("networkPriorityUp"),down=h.get("networkPriorityDown"),field=h.get("networkProfilePriorityInput"),toggle=h.get("networkProfileAutoconnect");if(!up.available||!down.available||!field.enabled||up.parent.opacity!==1||!h.click(up)||field.text!=="1"){h.fail("enabled controls restore and change priority");return;}if(!h.click(toggle)){h.fail("disable again");return;}h.stage=202;return;}
        if(h.stage===202){const up=h.get("networkPriorityUp"),field=h.get("networkProfilePriorityInput");h.click(up);pointer.mouseWheel(field,field.width/2,field.height/2,Qt.NoButton,Qt.NoModifier,0,120,0);if(up.available||field.enabled||field.text!=="1"||h.writes!==0){h.fail("disabled priority retained exactly until save");return;}h.reveal(h.get("networkProfileAllUsers"));h.stage=3;return;}
        if(h.stage===3){if(!h.click(h.get("networkProfileAllUsers"))){h.fail("all users");return}h.reveal(h.get("networkProfileAutoVpn"));h.stage++;return;}
        if(h.stage===4){if(!h.click(h.get("networkProfileAutoVpn"))||h.get("networkProfileSave").available){h.fail("VPN selection required before Save");return}h.reveal(h.get("networkProfileVpnCombo"));h.stage++;return;}
        if(h.stage===5){const c=h.get("networkProfileVpnCombo");if(!h.click(c)){h.fail("VPN dropdown");return}h.stage++;return;}
        if(h.stage===6){const row=h.option("networkProfileVpnCombo",2);if(!row)return;if(!h.click(row)||h.get("networkProfileVpnCombo").currentIndex!==2){h.fail("actual second identical-name VPN row");return}h.reveal(h.get("networkProfileFirewallCombo"));h.stage++;return;}
        if(h.stage===7){if(!h.click(h.get("networkProfileFirewallCombo"))){h.fail("zone dropdown");return}h.stage++;return;}
        if(h.stage===8){const row=h.option("networkProfileFirewallCombo",1);if(!row)return;if(!h.click(row)){h.fail("actual firewall zone");return}h.reveal(h.get("networkProfileMeteredCombo"));h.stage++;return;}
        if(h.stage===9){if(!h.click(h.get("networkProfileMeteredCombo"))){h.fail("metered dropdown");return}h.stage++;return;}
        if(h.stage===10){const row=h.option("networkProfileMeteredCombo",1);if(!row)return;if(!h.click(row)){h.fail("actual metered Yes");return}if(!h.click(tab("proxy"))){h.fail("proxy tab");return}h.stage++;return;}
        if(h.stage===11){if(!h.click(h.get("networkProfileProxyMethodCombo"))){h.fail("proxy method dropdown");return}h.stage++;return;}
        if(h.stage===12){const row=h.option("networkProfileProxyMethodCombo",1);if(!row)return;if(!h.click(row)){h.fail("automatic PAC");return}h.stage++;return;}
        if(h.stage===13){const field=h.get("networkProfilePacUrlInput");if(!field)return;field.forceActiveFocus();field.insert(0,"https://example.invalid/proxy.pac");h.reveal(h.get("networkProfileSave"));h.stage++;return;}
        if(h.stage===14){const sd=h.get("networkProfileSave");if(!sd.available||sd.saved||sd.cardRotation!==0||!Qt.colorEqual(sd.idleBorderColor,Components.Colors.blue)){h.fail("upright blue SD Save before acknowledgement");return;}h.deferSave=true;if(!h.click(sd)||h.writes!==1||sd.saved||sd.cardRotation!==0||sd.available||!h.finishSave){h.fail("pending save stays upright and unavailable");return;}h.stage=140;return;}
        if(h.stage===140){const sd=h.get("networkProfileSave");h.finishSave();h.finishSave=null;h.deferSave=false;if(!sd.saved||sd.cardRotation!==180||!Qt.colorEqual(sd.idleFillColor,Components.Colors.yellow)||sd.available){h.fail("exact acknowledged yellow inverted Save");return;}const d=h.lastDraft;if(d.name!=="wifi"||h.profile.name!=="wifi"||d.autoconnect!==false||d.priority!==1||d.general?.allUsers!==true||d.general?.vpnId!==h.vpnId||!h.profile.general.vpnEnabled||d.general?.zone!=="home"||d.general?.metered!==1||d.proxy?.method!==1||d.proxy?.pacUrl!=="https://example.invalid/proxy.pac"){h.fail("typed draft readback mismatch "+JSON.stringify(d));return}h.stage=15;return;}
        if(h.stage===15){const button=h.get("networkProfileDisconnect"),icon=h.get("networkProfileDisconnectSatellite");if(!button||!icon)return;if(!tab("proxy")?.selected||button.width!==h.dashboardDisconnectWidth||icon.stateName!==ReadPolicy.signalTier(wifi.signalStrength)||icon.mutedObservation||!Qt.colorEqual(icon.foregroundOverride,Components.Colors[ReadPolicy.signalInkName(wifi.signalStrength)])||h.disconnects!==0){h.fail("exact dashboard satellite and admitted current active signal");return}h.reveal(button);h.stage=151;return;}
        if(h.stage===151){const button=h.get("networkProfileDisconnect");pointer.mouseMove(button,button.width/2,button.height/2,0,Qt.NoButton,Qt.NoModifier);h.stage=152;return;}
        if(h.stage===152){const button=h.get("networkProfileDisconnect"),icon=h.get("networkProfileDisconnectSatellite");if(!button.disconnectHovered||!Qt.colorEqual(icon.foregroundOverride,Components.Colors.red)||!Qt.colorEqual(button.color,Components.Colors.yellow)||!h.click(button)||h.disconnects!==0||button.labelText!=="CONFIRM DISCONNECT THIS PROFILE"){h.fail("real hover and first click only confirms exact saved profile");return}h.stage=153;return;}
        if(h.stage===153){if(!h.click(h.get("networkProfileDisconnect"))||h.disconnects!==1||h.profile.active||h.get("networkProfileDisconnect")){h.fail("second click settles exact disconnected profile");return}h.stage=154;return;}
        if(h.stage===154){if(!tab("proxy")?.selected||!h.click(h.get("networkProfilesBack"))||window.savedProfilesMode){h.fail("back to source list");return}if(!h.click(h.get("networkMode_ethernet"))){h.fail("Ethernet mode");return}h.stage=16;return;}
        if(h.stage===16){const g=h.get("networkDeviceGear_0");if(!g)return;if(!h.click(g)){h.fail("wired gear");return}h.stage++;return;}
        if(h.stage===17){if(!h.get("networkProfileName"))return;if(h.get("networkProfileName").text!=="Exact wired"||!h.click(tab("dcb"))){h.fail("exact wired profile and DCB tab");return}h.stage++;return;}
        if(h.stage===18){if(!tab("dcb").selected||!h.tabsFit()||!window.requestChassisLevel("expanded")){h.fail("DCB selection and compact single row");return}h.stage++;return;}
        if(h.stage===19){if(window.width!==window.implicitWidth)return;if(!h.tabsFit()||!h.click(tab("ipv6"))||!tab("ipv6").selected){h.fail("expanded seven tabs single row and actual IPv6 pointer");return}h.stage=20;return;}
        if(h.stage===20){const a=h.get("networkIp6Addresses"),gw=h.get("networkIp6GatewayCell_0"),dns=h.get("networkIp6Dns"),method=h.get("networkIp6MethodCombo");if(!a||!gw||!dns||!method)return;if(!a.visible||!gw.visible||!dns.visible||method.currentIndex!==0||!h.click(method)){h.fail("IPv6 dropdown and direct table");return;}h.stage=203;return;}
        if(h.stage===203){const row=h.option("networkIp6MethodCombo",1);if(!row)return;if(!h.click(row)){h.fail("IPv6 manual actual dropdown");return;}h.reveal(h.get("networkIp6AddAddress"));h.stage=204;return;}
        if(h.stage===204){const add=h.get("networkIp6AddAddress");if(!add||!h.click(add)){h.fail("add address row");return;}h.stage=205;return;}
        if(h.stage===205){const a=h.get("networkIp6Address_1Input");if(!a)return;h.reveal(a);h.stage=206;return;}
        if(h.stage===206){const a=h.get("networkIp6Address_1Input");if(!h.click(a)||!a.activeFocus){h.fail("editable added row");return;}a.insert(0,"2");if(a.text!=="2"||h.get("networkProfileIpv6").draft().addresses[0]!=="2/"){h.fail("actual address typing "+JSON.stringify([a.text,h.get("networkProfileIpv6").draft()]));return;}h.reveal(h.get("networkIp6DeleteAddress"));h.stage=207;return;}
        if(h.stage===207){if(!h.click(h.get("networkIp6DeleteAddress"))||h.get("networkIp6Address_1Input")){h.fail("delete selected row");return;}h.reveal(h.get("networkIp6Required"));h.stage=208;return;}
        if(h.stage===208){const need=h.get("networkIp6Required");if(!h.click(need)||!need.selected){h.fail("require IPv6 addressing");return;}h.reveal(h.get("networkIp6Privacy"));h.stage=209;return;}
        if(h.stage===209){if(!h.click(h.get("networkIp6Privacy"))){h.fail("privacy menu");return;}h.stage=210;return;}
        if(h.stage===210){const row=h.option("networkIp6Privacy",3);if(!row)return;if(!h.click(row)){h.fail("prefer temporary addresses");return;}h.reveal(h.get("networkIp6Generation"));h.stage=211;return;}
        if(h.stage===211){if(!h.click(h.get("networkIp6Generation"))){h.fail("generation menu");return;}h.stage=212;return;}
        if(h.stage===212){const row=h.option("networkIp6Generation",1);if(!row)return;if(!h.click(row)){h.fail("stable privacy mode");return;}h.reveal(h.get("networkIp6Routes"));h.stage=213;return;}
        if(h.stage===213){if(!h.click(h.get("networkIp6Routes"))){h.fail("open routes");return;}h.stage=2131;return;}
        if(h.stage===2131){h.reveal(h.get("networkIp6AddRoute"));h.stage=214;return;}
        if(h.stage===214){if(!h.click(h.get("networkIp6AddRoute"))){h.fail("add route");return;}h.stage=2141;return;}
        if(h.stage===2141){h.reveal(h.get("networkIp6Route_0_destInput"));h.stage=215;return;}
        if(h.stage===215){const r=h.get("networkIp6Route_0_destInput"),ed=h.get("networkProfileIpv6");if(!r||!h.click(r)||!r.activeFocus){h.fail("route destination actual entry");return;}r.insert(0,"2001:db8:2::");if(r.text!=="2001:db8:2::"||ed.draft().routes!==undefined||h.get("networkIp6SaveRoutes").available){h.fail("uncommitted route must remain in nested draft");return;}h.reveal(h.get("networkIp6DeleteRoute"));h.stage=216;return;}
        if(h.stage===216){if(!h.click(h.get("networkIp6DeleteRoute"))||h.get("networkIp6Route_0_destInput")){h.fail("delete working route");return;}h.reveal(h.get("networkIp6IgnoreRoutes"));h.stage=217;return;}
        if(h.stage===217){const c=h.get("networkIp6IgnoreRoutes");if(!h.click(c)||!c.selected){h.fail("working automatic-route star");return;}h.reveal(h.get("networkIp6CancelRoutes"));h.stage=218;return;}
        if(h.stage===218){const pane=h.get("networkSavedProfilePane"),ed=h.get("networkProfileIpv6");if(!h.click(h.get("networkIp6CancelRoutes"))||ed.routesOpen||ed.draft().routes!==undefined||pane.extraDraft.ipv6Options?.ignoreAutoRoutes!==undefined){h.fail("cancel discards only working rows and flags");return;}h.reveal(h.get("networkIp6Routes"));h.stage=219;return;}
        if(h.stage===219){if(!h.click(h.get("networkIp6Routes"))){h.fail("reopen routes");return;}h.stage=220;return;}
        if(h.stage===220){const c=h.get("networkIp6IgnoreRoutes");if(c.selected){h.fail("cancelled flag resurrected");return;}h.reveal(h.get("networkIp6AddRoute"));h.stage=221;return;}
        if(h.stage===221){if(!h.click(h.get("networkIp6AddRoute"))){h.fail("add committed route");return;}h.stage=222;return;}
        if(h.stage===222){h.reveal(h.get("networkIp6Route_0_destInput"));h.stage=223;return;}
        if(h.stage===223){const r=h.get("networkIp6Route_0_destInput"),p=h.get("networkIp6Route_0_prefixInput"),g=h.get("networkIp6Route_0_nextHopInput");if(!h.click(r)||!r.activeFocus){h.fail("route focus");return;}r.insert(0,"2001:db8:2::");if(!h.click(p)||!p.activeFocus){h.fail("prefix focus");return;}p.insert(0,"64");if(!h.click(g)||!g.activeFocus){h.fail("gateway focus");return;}g.insert(0,"2001:db8::1");h.reveal(h.get("networkIp6IgnoreRoutes"));h.stage=224;return;}
        if(h.stage===224){const c=h.get("networkIp6IgnoreRoutes");if(!h.click(c)||!c.selected){h.fail("select ignore routes");return;}h.reveal(h.get("networkIp6NeverDefault"));h.stage=225;return;}
        if(h.stage===225){const c=h.get("networkIp6NeverDefault");if(!h.click(c)||!c.selected){h.fail("select local-only route");return;}h.reveal(h.get("networkIp6SaveRoutes"));h.stage=226;return;}
        if(h.stage===226){const pane=h.get("networkSavedProfilePane"),ed=h.get("networkProfileIpv6"),sd=h.get("networkIp6SaveRoutes");if(!sd.available||sd.saved||pane.draft()!==null||ed.draft().routes!==undefined||!h.click(sd)){h.fail("nested SD save guard");return;}const d=pane.draft();if(ed.routesOpen||d.ipv6.routes.length!==1||d.ipv6.routes[0].dest!=="2001:db8:2::"||d.ipv6.routes[0].prefix!=="64"||d.ipv6.routes[0].nextHop!=="2001:db8::1"||!d.ipv6Options.ignoreAutoRoutes||!d.ipv6Options.neverDefault||d.ipv6Options.mayFail!==false||d.ipv6.privacy!==2||d.ipv6.addrGenMode!==1){h.fail("saved nested route and flags "+JSON.stringify(d));return;}if(!h.click(tab("ipv4"))){h.fail("IPv4 tab");return;}h.stage=21;return;}
        if(h.stage===21){const a=h.get("networkIp4Addresses"),gw=h.get("networkIp4GatewayCell_0"),dns=h.get("networkIp4Dns"),method=h.get("networkIp4MethodCombo");if(!a||!gw||!dns||!method)return;if(!a.visible||!gw.visible||!dns.visible||method.currentIndex!==0){h.fail("IPv4 direct settings without disclosure");return;}h.reveal(h.get("networkIp4Routes"));h.stage=230;return;}
        if(h.stage===230){if(!h.click(h.get("networkIp4Routes"))){h.fail("IPv4 routes open");return;}h.stage=231;return;}
        if(h.stage===231){h.reveal(h.get("networkIp4NeverDefault"));h.stage=232;return;}
        if(h.stage===232){const c=h.get("networkIp4NeverDefault");if(!h.click(c)||!c.selected){h.fail("IPv4 local-only working flag");return;}h.reveal(h.get("networkIp4CancelRoutes"));h.stage=233;return;}
        if(h.stage===233){const pane=h.get("networkSavedProfilePane");if(!h.click(h.get("networkIp4CancelRoutes"))||pane.draft().ipv4Options!==undefined||!pane.draft().ipv6Options.neverDefault){h.fail("IPv4 cancel cannot alter IPv6 committed routes");return;}if(!h.click(h.get("networkProfilesBack"))||!h.click(h.get("networkMode_bluetooth"))){h.fail("Bluetooth mode pointer");return;}h.stage=22;return;}
        if(h.stage===22){const g=h.get("networkDeviceGear_0");if(!g)return;if(!g.interactive||!h.click(g)){h.fail("Bluetooth exact row gear");return;}h.stage=23;return;}
        if(h.stage===23){if(!h.get("networkProfileName"))return;if(h.get("networkProfileName").text!=="Exact Bluetooth"||!h.tabsFit()||!tab("general")?.selected||!h.get("networkProfileAllUsers")||!h.get("networkProfileAutoVpn")||!h.click(tab("link"))){h.fail("Bluetooth exact five tabs and shared General");return;}h.stage=24;return;}
        if(h.stage===24){const d=h.get("networkBluetoothProfileDevice");if(!d)return;if(d.text!=="Paired Fixture // 02:01:02:03:04:05"||h.get("networkEthernetSettings")||h.get("networkWifiLinkSettings")||h.writes!==1){h.fail("exact saved Bluetooth device without irrelevant controls "+d.text);return;}bt.paired=false;h.stage=25;return;}
        if(h.stage===25){const d=h.get("networkBluetoothProfileDevice");if(d?.text!=="02:01:02:03:04:05"||!h.click(tab("proxy"))){h.fail("unobserved paired name not invented");return;}h.stage=26;return;}
        if(h.stage===26){const c=h.get("networkProfileProxyMethodCombo");if(!c)return;if(c.model.length!==2||c.model[0].label!=="None"||c.model[1].label!=="Automatic"||h.get("networkProxyPacDetails")||!h.click(c)){h.fail("Bluetooth compact None");return;}h.stage=27;return;}
        if(h.stage===27){const row=h.option("networkProfileProxyMethodCombo",1);if(!row)return;if(!h.click(row)){h.fail("Bluetooth Automatic pointer");return;}h.stage=28;return;}
        if(h.stage===28){if(!h.get("networkProfilePacUrlInput")||!h.get("networkProfilePacScript")||!h.get("networkProfileProxyBrowser")||!h.click(tab("ipv4"))||!h.get("networkProfileIpv4")||!h.click(tab("ipv6"))||!h.get("networkProfileIpv6")||h.writes!==1){h.fail("Bluetooth real PAC and both IP settings, draft only");return;}console.info("NETWORK_PROFILE_GEAR_PASS");Qt.quit();}

    }}
}
