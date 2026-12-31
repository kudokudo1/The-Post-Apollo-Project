import QtQuick
import QtTest
import Quickshell
import "widgets"
ShellRoot {
    id:h
    property int stage:0
    property int ticks:0
    property int writes:0
    property string exactId:"01000000-0000-4000-8000-000000000023"
    property var lastDraft:null
    property var ip:({method:"auto",addresses:[],gateway:"",dns:[],ignoreAutoDns:false,editable:true})
    property var ipo:({editable:true,mayFail:true,neverDefault:false,ignoreAutoRoutes:false,routeMetric:-1})
    property var rec:({id:exactId,version:"9",owner:":1.23",path:"/org/freedesktop/NetworkManager/Settings/23",name:"Fixture MACsec",type:"macsec",active:false,autoconnect:true,priority:0,
        general:{allUsers:true,allUsersEditable:true,vpnEnabled:false,vpnId:"",vpnEditable:true,zone:"",metered:0},link:{interfaceName:"macsec0",editableFields:[]},
        securityDetails:{applicable:true,keyManagement:"macsec-psk",enterprise:{enabled:false,editable:true,availableMethods:["tls","pwd","peap"],phase2Options:{}}},
        dcb:{applicable:false,editable:false},proxy:{method:0,editable:true},ipv4:ip,ipv6:ip,ipv4Options:ipo,ipv6Options:ipo,
        macsec:{applicable:true,editable:true,interfaceName:"macsec0",parent:"fixture-eth",mode:0,ckn:"aabb",validation:2,port:1,encrypt:true,cakEditable:true,modeEditable:true,linkEditable:true}})
    QtObject{id:source;property var wifiActions:null;property var wifiObservedDevice:null;property var wifiObservedNetworks:[];property bool wifiObservedEnabled:true;property var wifiObservedActive:null;property real observedWifiLinkMbps:0;property var wiredObservedDevices:[];property bool ethernetSampleKnown:false;property bool ethernetObservedConnected:false;property string ethernetObservedName:"";property real ethernetObservedMbps:0;property bool connectionEditorBusy:false;property string connectionEditorNotice:""}
    QtObject{id:fixture
        function submit(r,done){
            if(r.action==="read-type"){done({ok:true,type:r.type,devices:[],savedProfiles:r.type==="macsec"?[{id:h.exactId,name:"Fixture MACsec",nativeType:"macsec",active:false}]:[]});return;}
            if(r.action==="list"&&r.type==="macsec"){done({ok:true,owner:":1.23",profiles:[h.rec],devices:[],vpnProfiles:[],firewallZones:[],parentChoices:[{id:"fixture-eth",label:"fixture-eth",kind:"device",path:"/org/freedesktop/NetworkManager/Devices/9",nativeType:"802-3-ethernet",version:""},{id:"fixture-alt",label:"fixture-alt",kind:"device",path:"/org/freedesktop/NetworkManager/Devices/10",nativeType:"802-3-ethernet",version:""}]});return;}
            if(r.id===h.exactId&&r.owner===h.rec.owner&&r.path===h.rec.path&&r.version===h.rec.version&&(r.action==="edit"||r.action==="enterprise")){
                h.lastDraft=r.draft;h.writes++;
                let m=Object.assign({},h.rec.macsec),sec=Object.assign({},h.rec.securityDetails);
                if(r.action==="edit"){m=Object.assign(m,r.draft.macsec);delete m.cak;delete m.confirmReplaceSecurity;delete m.parentPath;delete m.parentKind;delete m.parentVersion;if(m.mode===0)sec=Object.assign(sec,{keyManagement:"macsec-psk",enterprise:Object.assign({},sec.enterprise,{enabled:false,method:""})});}
                else {m.mode=1;m.ckn="";sec=Object.assign(sec,{keyManagement:"macsec-eap",enterprise:Object.assign({},sec.enterprise,{enabled:true,method:r.draft.method,identity:r.draft.identity})});}
                h.rec=Object.assign({},h.rec,{macsec:m,securityDetails:sec,version:String(Number(h.rec.version)+1)});
                done({ok:true,profile:h.rec,notice:"EXACT MACSEC SAVED"});return;
            }
            done({ok:false,notice:"unexpected action"});
        }
    }
    NetworkW{id:window;screen:Quickshell.screens[0];networkSource:source;profileTransport:fixture;menuOpen:true}
    TestEvent{id:pointer}
    function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const x of i.children??[]){const r=find(x,n);if(r)return r;}return null}
    function get(n){return find(window.contentItem,n)}
    function option(comboName,i){const c=get(comboName);if(!c)return null;const name=comboName+"Option_"+i;return find(c.popup?.contentItem,name)??find(c.popup?.contentItem?.contentItem,name)??get(name)}
    function click(i){return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    function reveal(i){const sc=get("networkProfileEditor");if(!sc||!i)return false;const pos=i.mapToItem(sc.contentItem,0,0);sc.contentY=Math.max(0,Math.min(sc.contentHeight-sc.height,pos.y-sc.height/2));return true}
    function edit(i,text){if(!i)return false;i.forceActiveFocus();i.remove(0,i.text.length);i.insert(0,text);return true}
    function fail(msg){console.error("NETWORK_MACSEC_UI_FAIL",stage,msg);Qt.exit(1)}
    function check(ok,msg){if(!ok)fail(msg);return ok}
    Timer{interval:200;repeat:true;running:true;onTriggered:{
        if(++h.ticks>180){h.fail("timeout");return;}
        const m=get("networkMacsecSettings"),save=get("networkProfileSave");
        if(h.stage===0){const b=get("networkMode_macsec");if(!b)return;b.forceActiveFocus();if(!h.check(h.click(b),"MACsec rail pointer"))return;h.stage=1;return;}
        if(h.stage===1){const gear=get("networkExtraProfileGear_0");if(!gear)return;if(!h.check(h.click(gear),"exact MACsec Gear"))return;h.stage=2;return;}
        if(h.stage===2){const n=get("networkProfileName");if(!n)return;const ids=["general","link","security","proxy","ipv4","ipv6"],tabs=ids.map(k=>get("networkProfileTab_"+k));if(!h.check(n.text==="Fixture MACsec"&&tabs.every(t=>t&&t.visible)&&tabs[1].labelText==="MACsec"&&tabs[2].labelText==="802.1X"&&!get("networkProfileTab_dcb")&&h.click(tabs[1]),"six actual tabs"))return;h.stage=3;return;}
        if(h.stage===3){if(!m)return;const cak=get("networkMacsecCak");if(!h.check(cak&&cak.text===""&&cak.echoMode===TextInput.Password&&cak.passwordCharacter==="✦"&&get("networkMacsecCknInput").text==="aabb","actual saved CKN and empty masked replacement CAK"))return;if(!h.check(h.click(get("networkMacsecParentCombo")),"real parent dropdown"))return;h.stage=31;return;}
        if(h.stage===31){const c=get("networkMacsecParentCombo"),i=c.model.findIndex(r=>r.id==="fixture-alt"),row=h.option("networkMacsecParentCombo",i);if(!row)return;if(!h.check(h.click(row),"exact alternate parent pointer"))return;h.reveal(get("networkMacsecSciPortInput"));h.stage=4;return;}
        if(h.stage===4){if(!h.check(h.edit(get("networkMacsecSciPortInput"),"9")&&h.click(get("networkMacsecEncrypt")),"actual SCI port and encryption controls"))return;h.reveal(save);h.stage=5;return;}
        if(h.stage===5){if(!h.check(save.available&&h.click(save)&&h.writes===1&&h.lastDraft.macsec.parent==="fixture-alt"&&h.lastDraft.macsec.parentPath.endsWith("/10")&&h.lastDraft.macsec.port===9&&h.lastDraft.macsec.encrypt===false&&!Object.prototype.hasOwnProperty.call(h.lastDraft.macsec,"cak"),"ordinary nonsecret edit no CAK read or write "+JSON.stringify([save.available,h.writes,h.lastDraft?.macsec,m?.valid,m?.draft])))return;h.stage=6;return;}
        if(h.stage===6){const c=get("networkMacsecModeCombo");if(!c)return;h.reveal(c);h.stage=61;return;}
        if(h.stage===61){if(!h.check(h.click(get("networkMacsecModeCombo")),"mode dropdown"))return;h.stage=7;return;}
        if(h.stage===7){const row=h.option("networkMacsecModeCombo",1);if(!row)return;if(!h.check(h.click(row)&&h.writes===1,"select EAP, no half-saved mutation"))return;h.stage=8;return;}
        if(h.stage===8){const c=get("networkEnterpriseMethodCombo");if(!c)return;if(!h.check(get("networkProfileTab_security").selected&&h.click(c),"actual 802.1X configuration after EAP choice"))return;h.stage=9;return;}
        if(h.stage===9){const c=get("networkEnterpriseMethodCombo"),i=c.model.findIndex(r=>r.id==="pwd"),row=h.option("networkEnterpriseMethodCombo",i);if(!row)return;if(!h.check(h.click(row),"actual PWD choice"))return;h.stage=10;return;}
        if(h.stage===10){const user=get("networkEnterpriseUsernameInput"),pass=get("networkEnterprisePasswordInput");if(!user||!pass)return;if(!h.check(h.edit(user,"fixture")&&h.edit(pass,"fictional-eap-only"),"enter real EAP credentials"))return;h.reveal(get("networkEnterpriseSave"));h.stage=11;return;}
        if(h.stage===11){const e=get("networkEnterpriseSave");if(!h.check(e.interactive&&h.click(e)&&h.writes===1&&e.labelText==="CONFIRM SECURITY CHANGE","first click asks explicit PSK→EAP confirmation"))return;h.stage=12;return;}
        if(h.stage===12){if(!h.check(h.click(get("networkEnterpriseSave"))&&h.writes===2&&h.lastDraft.macsecUseEap&&h.lastDraft.confirmReplaceSecurity&&h.rec.macsec.mode===1&&h.rec.securityDetails.enterprise.enabled,"atomic EAP owner save"))return;h.stage=13;return;}
        if(h.stage===13){if(!h.check(h.click(get("networkProfileTab_link")),"return MACsec mode"))return;h.stage=14;return;}
        if(h.stage===14){const c=get("networkMacsecModeCombo");if(!c)return;if(!h.check(h.click(c),"PSK option"))return;h.stage=15;return;}
        if(h.stage===15){const row=h.option("networkMacsecModeCombo",0);if(!row)return;if(!h.check(h.click(row)&&h.writes===2&&!save.available,"PSK requires explicit valid new key"))return;h.stage=16;return;}
        if(h.stage===16){const cak=get("networkMacsecCak"),ckn=get("networkMacsecCknInput");if(!cak||!ckn)return;if(!h.check(h.edit(cak,"3a".repeat(16))&&h.edit(ckn,"1234")&&m.passwordTouched&&!Object.prototype.hasOwnProperty.call(m.draft,"cak"),"write-only replacement keys outside ordinary draft"))return;h.reveal(get("networkMacsecShowCak"));h.stage=17;return;}
        if(h.stage===17){const cak=get("networkMacsecCak"),show=get("networkMacsecShowCak");if(!h.check(h.click(show)&&cak.echoMode===TextInput.Normal&&h.click(show)&&cak.echoMode===TextInput.Password,"explicit show/mask CAK"))return;h.reveal(save);h.stage=18;return;}
        if(h.stage===18){if(!h.check(save.available&&h.click(save)&&h.writes===3&&h.lastDraft.macsec.confirmReplaceSecurity&&h.lastDraft.macsec.cak==="3a".repeat(16)&&h.rec.macsec.mode===0&&!h.rec.securityDetails.enterprise.enabled,"actual PSK replacement save"))return;h.stage=19;return;}
        if(h.stage===19){const cak=get("networkMacsecCak");if(!h.check(cak.text===""&&!m.passwordTouched&&h.rec.version==="12","acknowledged key field cleared"))return;console.info("NETWORK_MACSEC_UI_PASS");Qt.quit();}
    }}
}
