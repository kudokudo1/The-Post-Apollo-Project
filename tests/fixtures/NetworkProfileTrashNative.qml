import QtQuick
import QtTest
import Quickshell
import "widgets"
import "components"
ShellRoot{
 id:h
 property int stage:0;property int ticks:0;property int trashCount:0;property int restoreCount:0;property int burnCount:0
 readonly property string idA:"01000000-0000-4000-8000-000000000001"
 readonly property string idB:"02000000-0000-4000-8000-000000000002"
 readonly property string idC:"03000000-0000-4000-8000-000000000003"
 readonly property var ip:({editable:true,method:"auto",addresses:[],gateway:"",dns:[],ignoreAutoDns:false})
 property var records:[{id:idA,path:"/org/freedesktop/NetworkManager/Settings/1",version:"1",owner:":1.23",type:"wifi",name:"Exact A",ssid:"Fixture",active:false,autoconnect:true,priority:0,ipv4:ip,ipv6:ip},
 {id:idB,path:"/org/freedesktop/NetworkManager/Settings/2",version:"2",owner:":1.23",type:"wifi",name:"Exact B",ssid:"Fixture",active:false,autoconnect:false,priority:0,ipv4:ip,ipv6:ip}]
 property var quarantined:[]
 TestEvent{id:pointer}
 QtObject{id:ap;property string name:"Fixture";property bool known:true;property bool connected:false;property bool stateChanging:false;property real signalStrength:.67;property var nmSettings:[{uuid:h.idA},{uuid:h.idB}]}
 QtObject{id:source;property var wifiActions:null;property var wifiObservedDevice:({name:"fixturewifi"});property var wifiObservedNetworks:[ap];property bool wifiObservedEnabled:true;property var wifiObservedActive:null;property real observedWifiLinkMbps:-1;property var wiredObservedDevices:[];property bool ethernetSampleKnown:true;property bool ethernetObservedConnected:false;property string ethernetObservedName:"";property real ethernetObservedMbps:-1}
 QtObject{id:transport
  function submit(r,done){
   if(r.action==="list"){done({ok:true,profiles:h.records,trashedProfiles:h.quarantined,trashMissingCount:0,owner:":1.23",devices:[]});return;}
   const matches=row=>row.id===r.id&&row.version===r.version&&row.owner===r.owner&&row.path===r.path&&!row.active;
   const normal=h.records.find(matches),trashed=h.quarantined.find(matches);
   if(r.action==="trash"&&r.confirmed&&normal){
    h.trashCount++;h.records=h.records.filter(x=>x.id!==r.id);const q=Object.assign({},normal,{version:String(Number(r.version)+1),trashState:"TRASHED",trashCanRestore:true,trashCanBurn:true,autoconnect:false});h.quarantined=h.quarantined.concat([q]);done({ok:true,profile:q});return;
   }
   if(r.action==="restore"&&r.confirmed&&trashed){
    h.restoreCount++;h.quarantined=h.quarantined.filter(x=>x.id!==r.id);const q=Object.assign({},trashed,{version:String(Number(r.version)+1),autoconnect:r.id===h.idA});delete q.trashState;delete q.trashCanRestore;delete q.trashCanBurn;h.records=h.records.concat([q]);done({ok:true,profile:q});return;
   }
   if(r.action==="burn-trashed"&&r.confirmed&&trashed){h.burnCount++;h.quarantined=h.quarantined.filter(x=>x.id!==r.id);done({ok:true,id:r.id});return;}
   done({ok:false,notice:"REFUSED"});
  }
 }
 NetworkW{id:network;screen:Quickshell.screens[0];networkSource:source;profileTransport:transport;menuOpen:true}
 function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const x of i.children??[]){const v=find(x,n);if(v)return v;}return null}
 function get(n){return find(network.contentItem,n)}
 function click(i){return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
 function check(ok,msg){if(!ok){console.error("NETWORK_PROFILE_TRASH_NATIVE_FAIL",stage,msg);Qt.exit(1)}return ok}
 function reveal(i){const list=get("networkProfileEditor")??get("networkDeviceList");if(!i||!list)return false;const pt=i.mapToItem(list.contentItem,0,0);list.contentY=Math.max(list.originY,Math.min(list.originY+Math.max(0,list.contentHeight-list.height),pt.y-list.height/2));return true}
 Timer{interval:200;repeat:true;running:true;onTriggered:{
  if(++h.ticks>160){h.check(false,"timeout");return;}
  if(h.stage===0){const t=get("networkDeviceTrash_0");if(!t)return;if(!h.check(h.click(t)&&h.trashCount===0&&network.burnCandidates.length===2,"same SSID requires exact candidate, no automatic write"))return;h.stage++;return;}
  if(h.stage===1){const c=get("networkBurnProfile_0");if(!c)return;h.reveal(c);h.stage++;return;}
  if(h.stage===2){if(!h.check(h.click(get("networkBurnProfile_0"))&&network.burnCandidate.id===h.idA,"exact candidate selected"))return;h.reveal(get("networkDeviceTrash_0"));h.stage++;return;}
  if(h.stage===3){if(!h.check(h.click(get("networkDeviceTrash_0"))&&h.trashCount===1&&h.burnCount===0&&h.quarantined[0].id===h.idA&&h.records.length===1&&source.wifiObservedNetworks.includes(ap),"recoverable exact profile only; physical AP remains"))return;h.stage++;return;}
  if(h.stage===4){if(!h.check(h.click(get("networkSavedProfiles")),"real saved profile menu"))return;h.stage++;return;}
  if(h.stage===5){const t=get("networkSavedProfileTrashMenu");if(!t)return;if(!h.check(h.click(t),"recoverable Trash inventory"))return;h.stage++;return;}
  if(h.stage===6){const restore=get("networkTrashRestore_0");if(!restore)return;if(!h.check(h.click(restore)&&h.restoreCount===1&&h.records.find(x=>x.id===h.idA).autoconnect===true&&h.quarantined.length===0&&h.burnCount===0,"exact restore original autoconnect, no burn"))return;h.stage++;return;}
  if(h.stage===7){if(!h.check(h.click(get("networkSavedProfileTrashMenu")),"leave Trash inventory"))return;h.stage++;return;}
  if(h.stage===8){const r=get("networkSavedProfile_1");if(!r)return;if(!h.check(h.click(r),"select exact restored profile in regular list"))return;h.stage++;return;}
  if(h.stage===9){const t=get("networkProfileTrash");if(!t)return;h.reveal(t);h.stage++;return;}
  if(h.stage===10){const trash=get("networkProfileTrash"),burn=get("networkProfileDelete");if(!h.check(!!trash&&!!burn&&trash.parent===burn.parent&&trash.x+trash.width<=burn.x,"recoverable Trash physically left of permanent Burn"))return;if(!h.check(h.click(get("networkProfileTrash"))&&h.trashCount===2&&h.quarantined[0].id===h.idA&&h.records.length===1,"gear recycle quarantines exact restored profile again"))return;h.stage++;return;}
  if(h.stage===11){if(!h.check(h.click(get("networkSavedProfileTrashMenu")),"reopen actual Trash"))return;h.stage++;return;}
  if(h.stage===12){const b=get("networkTrashBurn_0");if(!b)return;if(!h.check(h.click(b)&&b.burnArmedState&&h.burnCount===0,"Burn flame requires arm before irreversible action"))return;h.stage++;return;}
  if(h.stage===13){if(!h.check(h.click(get("networkTrashBurn_0"))&&h.burnCount===0,"rapid duplicate click cannot burn"))return;h.stage++;return;}
  if(h.stage===14){h.stage++;return;}
  if(h.stage===15){const b=get("networkTrashBurn_0");if(!h.check(h.click(b)&&h.burnCount===1&&h.quarantined.length===0&&h.records[0].id===h.idB&&get("networkProfileTrashBurnReceiptLayer")?.activeCount===1,"deliberate same flame burns exact quarantined profile, passive Ash success"))return;h.stage=150;return;}
  if(h.stage===150){if(get("networkTrashBurn_0"))return;h.stage=16;return;}
  if(h.stage===16){if(!h.check(h.click(get("networkProfilesBack")),"back from Trash"))return;h.stage++;return;}
  if(h.stage===17){if(!h.check(h.click(get("networkProfilesBack")),"back to nearby observations"))return;ap.nmSettings=[{uuid:h.idB}];h.stage++;return;}
  if(h.stage===18){const t=get("networkDeviceTrash_0");if(!t)return;if(!h.check(h.click(t),"single exact profile recycle click"))return;h.stage++;return;}
  if(h.stage===19){if(h.trashCount!==3)return;if(!h.check(h.quarantined.length===1&&h.quarantined[0].id===h.idB&&h.records.length===0&&h.burnCount===1&&source.wifiObservedNetworks.includes(ap),"one explicit recoverable Trash click, no needless confirmation menu; physical AP remains"))return;ap.nmSettings=[];ap.known=false;h.stage=20;return;}
  if(h.stage===20){const b=get("networkDeviceBurn_0");if(!h.check(b&&b.available&&h.click(b)&&h.burnCount===1,"same dashboard flame remains available after exact Trash and native UUID disappears"))return;h.stage=21;return;}
  if(h.stage===21){const b=get("networkDeviceBurn_0");if(!b.burnArmedState)return;if(!h.check(network.burnCandidate?.id===h.idB&&network.burnCandidate?.trashState==="TRASHED","fresh exact trashed receipt arms same flame"))return;h.stage=22;return;}
  if(h.stage===22){h.stage=23;return;}
  if(h.stage===23){const b=get("networkDeviceBurn_0");if(!h.check(h.click(b)&&h.burnCount===2&&h.quarantined.length===0&&h.records.length===0&&source.wifiObservedNetworks.includes(ap),"same dashboard flame burns exact quarantined profile only after deliberate second click"))return;h.records=[{id:h.idC,path:"/org/freedesktop/NetworkManager/Settings/3",version:"1",owner:":1.23",type:"wifi",name:"Exact C",ssid:"Fixture",active:false,autoconnect:true,priority:0,ipv4:h.ip,ipv6:h.ip}];ap.nmSettings=[{uuid:h.idC}];ap.known=true;h.stage=24;return;}
  if(h.stage===24){const t=get("networkDeviceTrash_0");if(!h.check(t.available&&h.click(t),"another exact dashboard Trash"))return;h.stage=25;return;}
  if(h.stage===25){if(h.trashCount!==4)return;ap.nmSettings=[];ap.known=false;h.stage=26;return;}
  if(h.stage===26){const b=get("networkDeviceBurn_0");if(!h.check(b.available&&(b.acceptedButtons&Qt.RightButton)&&pointer.mouseClick(b,b.width/2,b.height/2,Qt.RightButton,Qt.NoModifier,0),"same flame accepts deliberate right click with exact trashed witness"))return;h.stage=27;return;}
  if(h.stage===27){if(h.burnCount!==3)return;if(!h.check(h.quarantined.length===0&&h.records.length===0&&source.wifiObservedNetworks.includes(ap),"right click resolves and burns exact quarantined UUID only"))return;console.info("NETWORK_PROFILE_TRASH_NATIVE_PASS");Qt.quit();}
 }}
}
