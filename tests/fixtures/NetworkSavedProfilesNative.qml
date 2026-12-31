import QtQuick
import QtTest
import Quickshell
import "widgets"
import qs.components as Components
ShellRoot {
 id:h
 property int phase:0
 property int ticks:0
 property int saves:0
 property int deletes:0
 property int lists:0
 property int hiddenCreates:0
 property bool secretWitness:false
 property int replacements:0
 property int disconnects:0
 property var profile:({id:"01000000-0000-4000-8000-000000000001",version:"42",owner:":1.23",path:"/org/freedesktop/NetworkManager/Settings/23",name:"Synthetic Wi-Fi profile with an exceptionally long readable connection name for compact size",type:"wifi",ssid:"Fictional",security:"wpa-psk",active:false,hidden:true,autoconnect:true,priority:0,ipv4:{method:"auto",addresses:[],gateway:"",dns:[],ignoreAutoDns:false,editable:true},ipv6:{method:"auto",addresses:[],gateway:"",dns:[],ignoreAutoDns:false,editable:true}})
 QtObject{
 id:fixture
 function submit(r,done){
 if(r.action==="list"){h.lists++;done({ok:true,profiles:h.profile?[h.profile]:[],owner:":1.23",devices:[{path:"/org/freedesktop/NetworkManager/Devices/7",name:"fixture",ready:true,active:true}]});return}
 if(r.action==="create-hidden"){
 h.hiddenCreates++;h.secretWitness=r.password==="fixture-correct"&&r.ssid==="Hidden fixture"&&r.security==="wpa-psk"&&r.connect===true&&r.owner===":1.23"&&r.device==="/org/freedesktop/NetworkManager/Devices/7";
 h.profile={id:"02000000-0000-4000-8000-000000000002",version:"1",owner:":1.23",path:"/org/freedesktop/NetworkManager/Settings/42",name:"Hidden fixture",type:"wifi",ssid:"Hidden fixture",security:"wpa-psk",active:true,hidden:true,passwordEditable:true,securityDetails:{wifi:{mode:"wpa-psk",editable:true,identity:""}},autoconnect:true,priority:0,ipv4:{method:"auto",addresses:[],gateway:"",dns:[],ignoreAutoDns:false,editable:true},ipv6:{method:"auto",addresses:[],gateway:"",dns:[],ignoreAutoDns:false,editable:true}};
 done({ok:true,profile:h.profile,notice:"CONNECTED // NETWORKMANAGER READBACK"});return}
 if(r.action==="wifi-security"&&r.id===h.profile.id&&r.version===h.profile.version&&r.draft.mode==="wpa-psk"&&r.draft.password==="fixture-change"){
 h.replacements++;h.profile=Object.assign({},h.profile,{version:"2"});done({ok:true,profile:h.profile,notice:"PASSWORD ACCEPTED"});return}
 if(r.action==="disconnect"&&r.id===h.profile.id&&r.version===h.profile.version&&r.confirmed){
 h.disconnects++;h.profile=Object.assign({},h.profile,{active:false});done({ok:true,profile:h.profile,notice:"DISCONNECTED"});return}
 if(r.action==="edit"){
 if(r.id!==h.profile.id||r.version!==h.profile.version||r.owner!==h.profile.owner||r.path!==h.profile.path){done({ok:false,notice:"STALE"});return}
 h.saves++;h.profile=Object.assign({},h.profile,r.draft,{version:"43"});done({ok:true,notice:"SAVED PROFILE",profile:h.profile});return}
 if(r.action==="delete"&&r.confirmed===true&&r.id===h.profile.id&&r.version===h.profile.version){h.deletes++;h.profile=null;done({ok:true,id:r.id,notice:"PROFILE DELETED"});return}
 done({ok:false})
 }}
 QtObject{
 id:source
 property var wifiActions:null
 property var wifiObservedDevice:null
 property var wifiObservedNetworks:[]
 property bool wifiObservedEnabled:false
 property var wifiObservedActive:null
 property real observedWifiLinkMbps:-1
 property var wiredObservedDevices:[]
 property bool ethernetSampleKnown:false
 property bool ethernetObservedConnected:false
 property string ethernetObservedName:""
 property real ethernetObservedMbps:-1
 property bool connectionEditorBusy:false
 property string connectionEditorNotice:""
 signal connectionEditorSettled(bool ok,string notice)
 function requestConnectionManager(){return false}
 }
 NetworkW{id:window;screen:Quickshell.screens[0];networkSource:source;profileTransport:fixture;menuOpen:true}
 Item{parent:window.contentItem;visible:false;TestEvent{id:pointer}}
 function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const c of i.children||[]){const r=find(c,n);if(r)return r;}return null;}
 function get(n){return find(window.contentItem,n)}
 function click(i){return !!i&&i.visible&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
 function check(ok,why){if(!ok){console.error("NETWORK_PROFILE_NATIVE_FAIL",phase,why);Qt.exit(1)}return ok}
 function reveal(item){const scroll=get("networkProfileEditor");const point=item.mapToItem(scroll.contentItem,0,0);scroll.contentY=Math.max(0,Math.min(scroll.contentHeight-scroll.height,point.y-scroll.height/2))}
 Timer{interval:200;repeat:true;running:true;onTriggered:{
 if(++h.ticks>100){h.check(false,"timeout");return}
 if(h.phase===0){if(!h.check(h.lists===0&&h.click(h.get("networkSavedProfiles")),"explicit open saved profiles"))return;h.phase++;return}
 if(h.phase===1){const row=h.get("networkSavedProfile_0"),back=h.get("networkProfilesBack"),refresh=h.get("networkProfilesRefresh");if(!row||!back||!refresh)return;
 const face=row.documentLabelItem,lp=face.mapToItem(row,0,0);
 if(!h.check(row.labelText.startsWith(h.profile.name)&&row.labelFontSize<row.preferredLabelFontSize&&face.truncated&&lp.x>=2&&lp.x+face.width<=row.width-2&&face.contentWidth<=face.width+1,"compact saved profile label fit/elide, full action identity "+JSON.stringify([row.width,face.width,face.contentWidth,row.labelFontSize,face.truncated])))return;
 const glyph=h.find(back,"backDaggerGlyph"),art=h.find(back,"backDaggerArtwork");
 if(!h.check(glyph?.rotation===90&&glyph.text===back.label&&art?.rotation===0&&back.contentGlowSource===art&&Qt.colorEqual(back.foregroundColor,Components.Colors.white)&&Qt.colorEqual(back.contentGlowColor,Components.Colors.red)&&!back.destructive&&refresh.label==="REFRESH"&&Qt.colorEqual(refresh.foregroundColor,Components.Colors.yellow)&&Qt.colorEqual(refresh.activeBorderColor,Components.Colors.yellow)&&Qt.colorEqual(refresh.contentGlowColor,Components.Colors.yellow),"actual red rotated Back and yellow Refresh idle roles"))return;
 h.phase=100;back.parent.grabToImage(img=>{img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/network-back-refresh.png");h.phase=101;});return;}
 if(h.phase===101){const row=h.get("networkSavedProfile_0");if(!row)return;if(!h.check(h.lists===1&&h.click(row),"real profile row selected"))return;h.phase=2;return}
 if(h.phase===2){if(!h.check(h.click(h.get("networkProfileAutoconnect")),"real autoconnect click"))return;h.reveal(h.get("networkProfileSave"));h.phase++;return}
 if(h.phase===3){const back=h.get("networkProfilesBack"),glyph=h.find(back,"backDaggerGlyph");if(!h.check(back.backCaption==="BACK / DISCARD DRAFT"&&glyph.rotation===0&&glyph.text===back.backCaption,"dirty draft warning stays explicit"))return;if(!h.check(h.click(h.get("networkProfileSave"))&&h.saves===1&&!h.profile.autoconnect&&h.profile.version==="43","exact versioned save receipt"))return;h.reveal(h.get("networkProfileDelete"));h.phase++;return}
 if(h.phase===4){if(!h.check(h.click(h.get("networkProfileDelete"))&&h.deletes===0,"first delete only confirms"))return;h.phase++;return}
 if(h.phase===5){h.phase=51;return}
 if(h.phase===51){if(!h.check(h.get("networkProfileDelete").burnArmedState&&h.click(h.get("networkProfileDelete"))&&h.deletes===1&&!h.profile,"second deliberate delete settles exact ID"))return;h.phase=6;return}
 if(h.phase===6){if(h.get("networkProfileEditor"))return;if(!h.check(h.click(h.get("networkNewHiddenProfile")),"new hidden network after delete"))return;h.phase++;return}
 if(h.phase===7){
 const ssid=h.get("networkHiddenSsid"),password=h.get("networkHiddenPassword");if(!ssid||!password)return;
 ssid.forceActiveFocus();ssid.insert(0,"Hidden fixture");password.forceActiveFocus();password.insert(0,"fixture-correct");
 if(!h.check(password.echoMode===TextInput.Password&&h.get("networkHiddenConnect").interactive,"native hidden password masked"))return;
 const scroll=h.get("networkHiddenScroll"),button=h.get("networkHiddenConnect"),pt=button.mapToItem(scroll.contentItem,0,0);scroll.contentY=Math.max(0,Math.min(scroll.contentHeight-scroll.height,pt.y-scroll.height/2));h.phase++;return}
 if(h.phase===8){if(!h.check(h.click(h.get("networkHiddenConnect"))&&h.hiddenCreates===0&&h.get("networkHiddenConnect").labelText.includes("CONFIRM"),"active device switch requires explicit second click"))return;h.phase++;return}
 if(h.phase===9){if(!h.check(h.click(h.get("networkHiddenConnect"))&&h.hiddenCreates===1&&h.secretWitness&&h.profile.active,"exact hidden profile credential and activation receipt"))return;h.phase++;return}
 if(h.phase===10){if(!h.check(!h.get("networkHiddenPassword"),"credential pane retired after save"))return;if(!h.check(h.click(h.get("networkProfileTab_security")),"Security tab pointer"))return;h.phase=1000;return}
 if(h.phase===1000){const password=h.get("networkWifiSecurityPassword");if(!password)return;h.reveal(password);h.phase=11;return}
 if(h.phase===11){const password=h.get("networkWifiSecurityPassword");if(!password)return;password.forceActiveFocus();password.insert(0,"fixture-change");if(!h.check(password.echoMode===TextInput.Password&&password.passwordCharacter==="✦"&&!h.get("networkProfileTab_dcb"),"real personal star-masked password and Wi-Fi tabs"))return;h.reveal(h.get("networkWifiSecurityShowPassword"));h.phase++;return}
 if(h.phase===12){const password=h.get("networkWifiSecurityPassword");if(!h.check(h.click(h.get("networkWifiSecurityShowPassword"))&&password.echoMode===TextInput.Normal,"explicit show password"))return;h.reveal(h.get("networkWifiSecuritySave"));h.phase++;return}
 if(h.phase===13){if(!h.check(h.click(h.get("networkWifiSecuritySave"))&&h.replacements===1&&h.profile.version==="2","saved password typed receipt"))return;h.phase++;return}
 if(h.phase===14){if(!h.check(h.get("networkWifiSecurityPassword").text===""&&h.get("networkWifiSecurityPassword").echoMode===TextInput.Password,"saved password cleared and remasked"))return;h.reveal(h.get("networkProfileDisconnect"));h.phase++;return}
 if(h.phase===15){if(!h.check(h.click(h.get("networkProfileDisconnect"))&&h.disconnects===0,"disconnect confirms"))return;h.phase++;return}
 if(h.phase===16){if(!h.check(h.click(h.get("networkProfileDisconnect"))&&h.disconnects===1&&!h.profile.active,"exact saved disconnect"))return;h.phase++;return}
 if(h.phase===17){if(!h.check(h.click(h.get("networkProfilesBack")),"return to saved list"))return;h.phase++;return}
 if(h.phase===18){if(!h.check(h.click(h.get("networkProfilesBack"))&&!window.savedProfilesMode,"back to native observed list"))return;console.info("NETWORK_PROFILE_NATIVE_PASS");Qt.quit()}
 }}
}
