import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot{
    id:h
    property int stage:0
    property int ticks:0
    property int writes:0
    property string exactId:"01000000-0000-4000-8000-000000000023"
    property var lastDraft:null
    property var ip:({method:"auto",addresses:[],gateway:"",dns:[],ignoreAutoDns:false,editable:true})
    property var ipo:({editable:true,mayFail:true,neverDefault:false,ignoreAutoRoutes:false,routeMetric:-1})
    property var record:({id:exactId,version:"9",owner:":1.23",path:"/org/freedesktop/NetworkManager/Settings/23",name:"Fixture PPPoE",type:"dsl",active:false,autoconnect:true,priority:0,
        general:{allUsers:true,allUsersEditable:true,vpnEnabled:false,vpnId:"",vpnEditable:true,zone:"",metered:0},link:{interfaceName:"ppp0",editableFields:[]},securityDetails:{applicable:false},dcb:{applicable:false,editable:false},proxy:{method:0,editable:true},ipv4:ip,ipv6:ip,ipv4Options:ipo,ipv6Options:ipo,
        dsl:{applicable:true,parent:"",interfaceName:"ppp0",username:"old-user",service:"",parentEditable:true,interfaceEditable:true,passwordEditable:true,passwordFlags:0},
        ppp:{applicable:true,fields:{"refuse-pap":false,"lcp-echo-interval":0,"lcp-echo-failure":0,"require-mppe":false}}})
    QtObject{id:source;property var wifiActions:null;property var wifiObservedDevice:null;property var wifiObservedNetworks:[];property bool wifiObservedEnabled:true;property var wifiObservedActive:null;property real observedWifiLinkMbps:0;property var wiredObservedDevices:[];property bool ethernetSampleKnown:false;property bool ethernetObservedConnected:false;property string ethernetObservedName:"";property real ethernetObservedMbps:0;property bool connectionEditorBusy:false;property string connectionEditorNotice:""}
    QtObject{id:fixture
        function submit(r,done){
            if(r.action==="read-type"){done({ok:true,type:r.type,devices:[],savedProfiles:r.type==="dsl"?[{id:h.exactId,name:"Fixture PPPoE",nativeType:"pppoe",active:false},{id:"01000000-0000-4000-8000-000000000029",name:"Fixture ADSL",nativeType:"adsl",active:false}]:[]});return}
            if(r.action==="list"&&r.type==="dsl"){done({ok:true,owner:":1.23",profiles:[h.record],devices:[{name:"fixture-eth",path:"/org/freedesktop/NetworkManager/Devices/9",ready:true}],vpnProfiles:[],firewallZones:[]});return}
            if(r.action==="edit"&&r.id===h.exactId&&r.owner===h.record.owner&&r.path===h.record.path&&r.version===h.record.version){
                h.lastDraft=r.draft;h.writes++;
                const d=Object.assign({},h.record.dsl,r.draft.dsl??{});delete d.password;delete d.parentPath;
                const p=Object.assign({},h.record.ppp,{fields:Object.assign({},h.record.ppp.fields,r.draft.ppp??{})});
                h.record=Object.assign({},h.record,{dsl:d,ppp:p,version:String(Number(h.record.version)+1)});
                done({ok:true,profile:h.record,notice:"SAVED EXACT PPPoE PROFILE"});return}
            done({ok:false,notice:"unexpected action"})
        }}
    NetworkW{id:window;screen:Quickshell.screens[0];networkSource:source;profileTransport:fixture;menuOpen:true}
    TestEvent{id:pointer}
    function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const x of i.children??[]){const r=find(x,n);if(r)return r;}return null}
    function get(n){return find(window.contentItem,n)}
    function option(comboName,i){const c=get(comboName);if(!c)return null;const name=comboName+"Option_"+i;return find(c.popup?.contentItem,name)??find(c.popup?.contentItem?.contentItem,name)??get(name)}
    function click(i){return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    function reveal(i){const sc=get("networkProfileEditor");if(!sc||!i)return false;const pos=i.mapToItem(sc.contentItem,0,0);sc.contentY=Math.max(0,Math.min(sc.contentHeight-sc.height,pos.y-sc.height/2));return true}
    function edit(item,txt){if(!item)return false;item.forceActiveFocus();item.remove(0,item.text.length);item.insert(0,txt);return true}
    function fail(msg){console.error("NETWORK_DSL_UI_FAIL",stage,msg);Qt.exit(1)}
    function check(ok,msg){if(!ok)fail(msg);return ok}
    Timer{interval:200;repeat:true;running:true;onTriggered:{
        if(++h.ticks>150){h.fail("timeout");return}
        const e=get("networkDslSettings"),save=get("networkProfileSave");
        if(h.stage===0){if(!h.check(h.click(get("networkMode_dsl")),"DSL rail pointer"))return;h.stage++;return}
        if(h.stage===1){const g=get("networkExtraProfileGear_0");if(!g)return;if(!h.check(!get("networkExtraProfileGear_1")&&h.click(g),"only actual PPPoE Gear; ADSL read-only"))return;h.stage++;return}
        if(h.stage===2){const n=get("networkProfileName");if(!n)return;const ids=["general","dsl","ppp","proxy","ipv4"],tabs=ids.map(k=>get("networkProfileTab_"+k));if(!h.check(n.text==="Fixture PPPoE"&&tabs.every(t=>t&&t.visible)&&tabs[2].labelText==="PPP Settings"&&!!h.find(tabs[2],"settingsBoardArtwork")&&!get("networkProfileTab_ipv6")&&!get("networkProfileTab_security")&&h.click(tabs[1]),"exact saved PPPoE and five tabs"))return;h.stage++;return}
        if(h.stage===3){if(!e)return;if(!h.check(h.click(get("networkDslParentOverride"))&&e.parentWanted&&h.click(get("networkDslParentCombo")),"optional parent checkbox and actual dropdown"))return;h.stage++;return}
        if(h.stage===4){const r=option("networkDslParentCombo",1);if(!r)return;if(!h.check(h.click(r)&&e.parentName==="fixture-eth","actual managed Ethernet choice"))return;h.stage++;return}
        if(h.stage===5){if(!h.check(h.edit(get("networkDslInterfaceInput"),"ppp7")&&h.edit(get("networkDslUsernameInput"),"fixture-user")&&h.edit(get("networkDslServiceInput"),"fixture-service"),"real DSL identity text"))return;h.reveal(get("networkDslPassword"));h.stage++;return}
        if(h.stage===6){const p=get("networkDslPassword");if(!h.check(p.echoMode===TextInput.Password&&h.edit(p,"fictional-secret-123")&&e.passwordTouched&&!Object.prototype.hasOwnProperty.call(e.draft,"password"),"replacement secret remains outside ordinary draft"))return;h.reveal(get("networkDslShowPassword"));h.stage++;return}
        if(h.stage===7){const p=get("networkDslPassword"),c=get("networkDslShowPassword");if(!h.check(h.click(c)&&p.echoMode===TextInput.Normal&&h.click(c)&&p.echoMode===TextInput.Password&&h.click(get("networkProfileTab_ppp")),"show/mask password and PPP tab"))return;h.stage++;return}
        if(h.stage===8){const c=get("networkPpp_refuse-pap");if(!h.check(c.selected&&h.click(c)&&!c.selected,"actual Allowed Methods inverse refuse flag"))return;h.reveal(get("networkPpp_require-mppe"));h.stage++;return}
        if(h.stage===9){const c=get("networkPpp_require-mppe"),n=get("networkPpp_require-mppe-128");if(!h.check(!n.interactive&&h.click(c)&&n.interactive,"MPPE parent gate"))return;h.reveal(n);h.stage++;return}
        if(h.stage===10){if(!h.check(h.click(get("networkPpp_require-mppe-128")),"128-bit checkbox"))return;h.reveal(get("networkPpp_mppe-stateful"));h.stage++;return}
        if(h.stage===11){if(!h.check(h.click(get("networkPpp_mppe-stateful")),"stateful MPPE checkbox"))return;h.reveal(get("networkPpp_nobsdcomp"));h.stage++;return}
        if(h.stage===12){if(!h.check(h.click(get("networkPpp_nobsdcomp")),"BSD compression inverse"))return;h.reveal(get("networkPppEcho"));h.stage++;return}
        if(h.stage===13){const c=get("networkPppEcho");if(!h.check(h.click(c)&&c.selected,"echo checkbox"))return;h.stage=131;return}
        if(h.stage===131){h.reveal(save);h.stage=14;return}
        if(h.stage===14){if(!h.check(save.available&&h.click(save)&&h.writes===1,"actual outer SD Save "+JSON.stringify([save?.available,h.writes,get("networkPppSettings")?.valid,get("networkPppSettings")?.draft,get("networkSavedProfilePane")?.extraDraft])))return;const d=h.lastDraft;if(!h.check(d.dsl.parent==="fixture-eth"&&d.dsl.parentPath.endsWith("/9")&&d.dsl.interfaceName==="ppp7"&&d.dsl.username==="fixture-user"&&d.dsl.service==="fixture-service"&&d.dsl.password==="fictional-secret-123"&&d.ppp["refuse-pap"]&&d.ppp["require-mppe"]&&d.ppp["require-mppe-128"]&&d.ppp["mppe-stateful"]&&d.ppp.nobsdcomp&&d.ppp["lcp-echo-interval"]===30&&d.ppp["lcp-echo-failure"]===3&&!d.ipv6,"typed exact profile mutation only"))return;h.stage++;return}
        if(h.stage===15){if(!h.check(h.click(get("networkProfileTab_dsl")),"return to DSL"))return;h.stage++;return}
        if(h.stage===16){const p=get("networkDslPassword");if(!h.check(p.text===""&&!get("networkDslSettings").passwordTouched&&h.record.version==="10"&&!Object.prototype.hasOwnProperty.call(h.record.dsl,"password"),"exact acknowledged no secret projection"))return;console.info("NETWORK_DSL_UI_PASS");Qt.quit()}
    }}
}
