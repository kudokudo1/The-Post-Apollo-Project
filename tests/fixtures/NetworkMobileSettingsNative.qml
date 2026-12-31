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
    property var gsm:Object.assign({},base,{id:"01000000-0000-4000-8000-000000000041",version:"9",path:"/org/freedesktop/NetworkManager/Settings/41",name:"Fixture GSM",type:"mobile",mobile:{applicable:true,technology:"gsm",number:"*99#",username:"",passwordEditable:true,passwordFlags:0,pinEditable:true,pinFlags:0,apn:"",autoConfig:true,networkId:"",allowRoaming:true,deviceId:"",simConstrained:true}})
    property var cdma:Object.assign({},base,{id:"01000000-0000-4000-8000-000000000042",version:"10",path:"/org/freedesktop/NetworkManager/Settings/42",name:"Fixture CDMA",type:"mobile",mobile:{applicable:true,technology:"cdma",number:"#777",username:"",passwordEditable:false,passwordFlags:1}})
    QtObject{id:source;property var wifiActions:null;property var wifiObservedNetworks:[];property var wiredObservedDevices:[];property var wifiObservedActive:null;property bool wifiObservedEnabled:false;property real observedWifiLinkMbps:0;property bool ethernetSampleKnown:false;property string ethernetObservedName:"";property bool ethernetObservedConnected:false;property real ethernetObservedMbps:0}
    QtObject{id:fixture
        function submit(r,done){
            if(r.action==="read-type"&&r.type==="mobile"){done({ok:true,type:"mobile",devices:[],savedProfiles:[{id:h.gsm.id,name:h.gsm.name,nativeType:"gsm",active:false},{id:h.cdma.id,name:h.cdma.name,nativeType:"cdma",active:false}]});return}
            if(r.action==="list"&&r.type==="mobile"){done({ok:true,owner:":1.23",profiles:[h.gsm,h.cdma],mobileProviders:[{id:"xx",label:"Fixture country",plans:[{label:"Fixture provider // Internet",apn:"fixture.data"}]}],devices:[{name:"fixture-wwan",path:"/org/freedesktop/NetworkManager/Devices/9",deviceId:"fixture-modem-id",ready:true,gsm:true,cdma:false},{name:"other-cdma",path:"/org/freedesktop/NetworkManager/Devices/10",deviceId:"other-modem",ready:true,gsm:false,cdma:true}],vpnProfiles:[],firewallZones:[]});return}
            if(r.action==="edit"){
                const found=r.id===h.gsm.id?h.gsm:r.id===h.cdma.id?h.cdma:null;
                if(found&&r.owner===found.owner&&r.path===found.path&&r.version===found.version){h.lastDraft=r.draft;h.writes++;const mobile=Object.assign({},found.mobile,r.draft.mobile??{});delete mobile.password;delete mobile.pin;delete mobile.devicePath;
                    const saved=Object.assign({},found,{version:String(Number(found.version)+1),mobile:mobile});if(found.id===h.gsm.id)h.gsm=saved;else h.cdma=saved;done({ok:true,profile:saved,notice:"SAVED EXACT MOBILE"});return}}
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
    function check(ok,why){if(!ok){console.error("NETWORK_MOBILE_UI_FAIL",stage,why);Qt.exit(1)}return ok}
    Timer{interval:200;repeat:true;running:true;onTriggered:{
        if(++h.ticks>150){h.check(false,"timeout");return}
        const ed=get("networkMobileSettings"),save=get("networkProfileSave");
        if(stage===0){if(!check(click(get("networkMode_mobile")),"Mobile rail pointer"))return;stage++;return}
        if(stage===1){const gear=get("networkExtraProfileGear_0");if(!gear)return;if(!check(click(gear),"exact GSM gear"))return;stage++;return}
        if(stage===2){const t=get("networkProfileTab_link");if(!t)return;if(!check(t.labelText==="Mobile Bb"&&click(t),"Mobile tab"))return;stage++;return}
        if(stage===3){if(!ed)return;if(!check(ed.gsm&&get("networkMobileNumberInput").readOnly&&edit(get("networkMobileUsernameInput"),"fixture-user"),"GSM legacy number and username"))return;h.reveal(get("networkMobilePassword"));stage++;return}
        if(stage===4){const p=get("networkMobilePassword");if(!check(p.echoMode===TextInput.Password&&edit(p,"fictional-secret-123")&&ed.secretTouched&&!Object.prototype.hasOwnProperty.call(ed.draft,"password"),"masked transient password"))return;h.reveal(get("networkMobileCountry"));stage++;return}
        if(stage===5){if(!check(click(get("networkMobileCountry")),"country provider picker"))return;stage++;return}
        if(stage===6){const r=option("networkMobileCountry",1);if(!r)return;if(!check(click(r)&&click(get("networkMobileProvider")),"country selection/provider list"))return;stage++;return}
        if(stage===7){const r=option("networkMobileProvider",1);if(!r)return;if(!check(click(r)&&ed.option("apn")==="fixture.data"&&!ed.option("autoConfig"),"actual APN selection"))return;h.reveal(get("networkMobileNetworkIdInput"));stage++;return}
        if(stage===8){if(!check(edit(get("networkMobileNetworkIdInput"),"310260"),"network ID"))return;h.reveal(get("networkMobileRoaming"));stage++;return}
        if(stage===9){const c=get("networkMobileRoaming");if(!check(c.selected&&click(c)&&!c.selected,"actual roaming checkbox"))return;h.reveal(get("networkMobilePin"));stage++;return}
        if(stage===10){const p=get("networkMobilePin");if(!check(p.echoMode===TextInput.Password&&edit(p,"1234"),"masked transient PIN"))return;h.reveal(get("networkMobileModem"));stage++;return}
        if(stage===11){const c=get("networkMobileModem");if(!check(c.model.length===2&&click(c),"only GSM compatible exact modem"))return;stage++;return}
        if(stage===12){const r=option("networkMobileModem",1);if(!r)return;if(!check(click(r)&&ed.option("deviceId")==="fixture-modem-id","actual modem choice"))return;h.reveal(get("networkMobileShowPasswords"));stage++;return}
        if(stage===13){const c=get("networkMobileShowPasswords"),p=get("networkMobilePassword"),pin=get("networkMobilePin");if(!check(click(c)&&p.echoMode===TextInput.Normal&&pin.echoMode===TextInput.Normal&&click(c)&&p.echoMode===TextInput.Password&&pin.echoMode===TextInput.Password,"show/mask passwords"))return;h.reveal(save);stage++;return}
        if(stage===14){if(!check(save.available&&click(save)&&h.writes===1,"actual GSM SD Save"))return;const d=h.lastDraft.mobile;if(!check(d.username==="fixture-user"&&d.apn==="fixture.data"&&d.networkId==="310260"&&!d.allowRoaming&&d.deviceId==="fixture-modem-id"&&d.devicePath.endsWith("/9")&&d.password==="fictional-secret-123"&&d.pin==="1234","exact mobile draft"))return;stage++;return}
        if(stage===15){if(!check(h.gsm.version==="10"&&!ed.secretTouched&&get("networkMobilePassword").text===""&&get("networkMobilePin").text===""&&click(get("networkProfilesBack")),"receipt and no residual secrets"))return;stage++;return}
        if(stage===16){const g=get("networkExtraProfileGear_1");if(!g)return;if(!check(click(g),"exact CDMA gear"))return;stage++;return}
        if(stage===17){const t=get("networkProfileTab_link");if(!t)return;if(!check(click(t),"CDMA Mobile tab"))return;stage++;return}
        if(stage===18){if(!ed)return;if(!check(!ed.gsm&&!get("networkMobileApnInput")&&!get("networkMobilePin")&&!get("networkMobilePassword").enabled&&!get("networkMobileNumberInput").readOnly&&edit(get("networkMobileNumberInput"),"#777")&&edit(get("networkMobileUsernameInput"),"fixture-cdma"),"only applicable CDMA fields and protected password"))return;h.reveal(save);stage++;return}
        if(stage===19){if(!check(save.available&&click(save)&&h.writes===2&&h.lastDraft.mobile.number==="#777"&&h.lastDraft.mobile.username==="fixture-cdma"&&!h.lastDraft.mobile.password,"actual CDMA exact save"))return;console.info("NETWORK_MOBILE_UI_PASS");Qt.quit()}
    }}
}
