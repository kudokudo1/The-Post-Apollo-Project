import QtQuick
import QtTest
import Quickshell
import "widgets"
import "components"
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
 property var profile:({id:"01000000-0000-4000-8000-000000000001",version:"42",owner:":1.23",path:"/org/freedesktop/NetworkManager/Settings/23",name:"Synthetic Wi-Fi",type:"wifi",ssid:"Fictional",security:"wpa-psk",active:false,hidden:true,autoconnect:true,priority:0,ipv4:{method:"auto",addresses:[],gateway:"",dns:[],ignoreAutoDns:false,editable:true},ipv6:{method:"auto",addresses:[],gateway:"",dns:[],ignoreAutoDns:false,editable:true}})
 QtObject{
 id:fixture
 function submit(r,done){
 if(r.action==="list"){h.lists++;done({ok:true,profiles:h.profile?[h.profile]:[],owner:":1.23",devices:[{path:"/org/freedesktop/NetworkManager/Devices/7",name:"fixture",ready:true,active:true}]});return}
 if(r.action==="create-hidden"){
 h.hiddenCreates++;h.secretWitness=r.password==="fixture-correct"&&r.ssid==="Hidden fixture"&&r.security==="wpa-psk"&&r.connect===true&&r.owner===":1.23"&&r.device==="/org/freedesktop/NetworkManager/Devices/7";
 h.profile={id:"02000000-0000-4000-8000-000000000002",version:"1",owner:":1.23",path:"/org/freedesktop/NetworkManager/Settings/42",name:"Hidden fixture",type:"wifi",ssid:"Hidden fixture",security:"wpa-psk",active:true,hidden:true,passwordEditable:true,autoconnect:true,priority:0,ipv4:{method:"auto",addresses:[],gateway:"",dns:[],ignoreAutoDns:false,editable:true},ipv6:{method:"auto",addresses:[],gateway:"",dns:[],ignoreAutoDns:false,editable:true}};
 done({ok:true,profile:h.profile,notice:"CONNECTED // NETWORKMANAGER READBACK"});return}
 if(r.action==="password"&&r.id===h.profile.id&&r.version===h.profile.version&&r.password==="fixture-change"){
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
 property bool saving:false
 function cap(item,name,next){saving=true;item.grabToImage(im=>{if(!h.check(im.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"capture"))return;saving=false;h.phase=next})}
 Timer{interval:250;repeat:true;running:true;onTriggered:{
 if(h.saving)return;
 if(++h.ticks>100){h.check(false,"timeout");return}
 const back=h.get("networkProfilesBack"),up=h.get("networkPriorityUp"),down=h.get("networkPriorityDown")
 if(h.phase===0){if(!h.check(h.click(h.get("networkSavedProfiles")),"open list"))return;h.phase++;return}
 if(h.phase===1){const row=h.get("networkSavedProfile_0");if(!row)return;if(!h.check(h.click(row),"select real profile"))return;h.phase++;return}
 if(h.phase===2){if(!up||!down||!back)return;h.reveal(up);if(!h.check(Qt.colorEqual(up.accentColor,Colors.magenta)&&Qt.colorEqual(down.accentColor,Colors.yellow)&&Qt.colorEqual(back.accentColor,Colors.red)&&back.redActionFace&&up.washSafePerimeter&&down.washSafePerimeter&&up.label==="⮝"&&down.label==="⮟"&&up.glyphInkBounds.width>0&&down.glyphInkBounds.width>0&&up.sizeDelta===1&&down.sizeDelta===-1,"canonical arrows, optical ink, idle/interaction accents"))return;h.cap(up,"priority-up",3);return}
 if(h.phase===3){h.cap(down,"priority-down",4);return}
 if(h.phase===4){h.cap(back,"profile-back",5);return}
 if(h.phase===5){if(!h.check(h.click(up)&&h.click(up)&&h.click(down),"actual plus and minus pointer"))return;h.reveal(h.get("networkProfileSave"));h.phase++;return}
 if(h.phase===6){if(!h.check(h.click(h.get("networkProfileSave"))&&h.saves===1&&h.profile.priority===1&&h.profile.version==="43","exact priority saved after plus plus minus"))return;h.phase++;return}
 if(h.phase===7){if(!h.check(h.click(back),"actual back to list"))return;h.phase++;return}
 if(h.phase===8){if(!h.check(h.click(back)&&!window.savedProfilesMode,"actual red back leaves gear"))return;console.info("NETWORK_STEP_NATIVE_PASS");Qt.quit();}
 }}
}
