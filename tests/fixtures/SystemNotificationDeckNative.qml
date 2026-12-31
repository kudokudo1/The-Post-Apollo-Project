import QtQuick
import Quickshell
import qs.components as Components
import qs.services.notifications
import "widgets/notifications"
import "modules" as Modules
ShellRoot{
 id:h
 Components.SystemNotificationDeck{visible:false;snapshot:null}
 property int step:0
 property int ticks:0
 property bool waiting:false
 readonly property bool expectHash:Quickshell.env("PA_SYSTEM_HASH_RHI")==="1"
 QtObject{id:telemetry;signal refreshed();property string errorText:"";property var systemRows:[]}
 CpuPlusSystemNotificationProducer{id:producer;telemetry:telemetry}
 Modules.Notifications{id:popup;screen:Quickshell.screens[0]}
 NotificationsHubW{id:hub;screen:Quickshell.screens[0];menuOpen:true}
 function find(i,n){if(!i)return [];let out=i.objectName===n?[i]:[];for(const c of i.children||[])out=out.concat(find(c,n));return out;}
 function e(i,n){return find(i,n)[0]??null;}
 function deck(root,name){return find(root.contentItem,name).find(i=>i.visible&&i.item?.snapshot?.kind==="system")?.item??null;}
 function fail(s){console.error("SYSTEM_DECK_FAIL",step,s);waiting=true;Qt.callLater(()=>Qt.exit(1));}
 function row(id,usage,secondary=""){return {_systemRecord:true,id,usage,secondary};}
 function check(i){
   if(!i||i.width<200)return false;
   const ids=["CPU","MEMORY","SWAP","GPU","STORAGE","NETWORK"],glyphs=["","","⇄","󰢮","","🛰"],inks=[Components.Colors.orange,Components.Colors.magenta,Components.Colors.yellow,Components.Colors.omnitrix,Components.Colors.blue,Components.Colors.cyan],values=["17.2","36.5","0.0","N/A","51.0"];
   for(let j=0;j<ids.length;j++){
     const g=e(i,"systemNotificationGroup_"+ids[j]),ic=e(i,"systemNotificationIcon_"+ids[j]),l=e(i,"systemNotificationLabel_"+ids[j]);
     if(!g||!ic||!l||ic.text!==glyphs[j]||ic.color!==inks[j]||l.color!==Components.Colors.white||ic.font.pixelSize<27||g.mapToItem(i,g.width,g.height).x>i.width+.1||g.mapToItem(i,g.width,g.height).y>i.height+.1)return false;
     if(j<5){const v=e(i,"systemNotificationValue_"+ids[j]);if(!v||v.text!==values[j]||v.color!==(j===3?Components.Colors.white:inks[j])||v.mapToItem(i,v.width,v.height).x>i.width+.1)return false;}
   }
   for(let j=0;j<3;j++){const v=e(i,"systemNotificationNetworkValue_"+j);if(!v||v.text!==String(j===0?2:j===1?1:0)||v.color!==Components.Colors.cyan)return false;}
   return true;
 }
 function capture(i,name,next){waiting=true;if(!i.grabToImage(img=>{if(!img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png")){fail("image");return;}waiting=false;step=next;}))fail("capture");}
 Timer{interval:300;repeat:true;running:true;onTriggered:{
   if(h.waiting)return;if(++h.ticks>100){h.fail("timeout");return;}
   const s=NotificationsService;if(!s.historyReady||!s.policyReady)return;
   if(h.step===0){if(h.ticks<10)return;s.normalTimeoutMs=30000;
     telemetry.systemRows=[h.row("system:cpu",17.2),h.row("system:memory",36.5),h.row("system:swap",0),h.row("system:gpu:CARD0",-1),h.row("system:rootfs",51),h.row("system:net:one",-1,"UP"),h.row("system:net:two",-1,"UP"),h.row("system:net:three",-1,"DOWN")];telemetry.refreshed();h.step++;return;}
   const p=h.deck(popup,"popupSystemDeck"),i=h.deck(hub,"hubSystemDeck");
   if(h.step===1){if(!p||!i||!h.check(p)||!h.check(i)){if(h.ticks%10===0)console.info("SYSTEM_DECK_WAIT",!!p,!!i,p?.width,i?.width,p&&h.check(p),i&&h.check(i),s.notifications.count);return;}
     if(p.mapToItem(p.parent.parent.parent,0,p.height).y>p.parent.parent.parent.height-12){h.fail("popup deck overflow");return;}
     h.capture(p.parent.parent.parent,"system-popup",2);return;}
   if(h.step===2){h.capture(i,"system-hub-wide",3);return;}
   if(h.step===3){hub.requestWindowWidth("compact");h.step++;return;}
   if(h.step===4){if(!h.check(i)||hub.width>520){h.fail("compact deck");return;}
     for(const surface of [p,i]){
       const masks=h.find(surface,"systemMetricHashMask").filter(m=>m.active);
       if(h.expectHash?masks.length<20||masks.some(m=>!m.item):masks.length!==0){h.fail("hash mask lifetime "+masks.length);return;}
       for(const id of ["CPU","MEMORY","SWAP","GPU","STORAGE","NETWORK"]){
         const ic=h.e(surface,"systemNotificationIcon_"+id), label=h.e(surface,"systemNotificationLabel_"+id);
         if(ic.haloInk!==ic.color||label.haloInk!==ic.color||label.documentSelectionValue!==label.text||ic.documentSelectionValue!==ic.text){h.fail("exact semantic face "+id);return;}
       }
     }
     h.capture(i,"system-hub-compact",5);return;}
   if(h.step===5){h.capture(p,"system-popup-deck",7);return;}
   if(h.step===7){p.glowEnabled=false;i.glowEnabled=false;h.step++;return;}
   if(h.step===8){if(!h.check(p)||!h.check(i)||h.find(p,"systemMetricHashMask").some(m=>m.active)||h.find(i,"systemMetricHashMask").some(m=>m.active)){h.fail("hash off exact faces");return;}h.capture(p,"system-popup-deck-nohash",9);return;}
   if(h.step===9){h.capture(i,"system-hub-compact-nohash",10);return;}
   if(h.step===10){p.glowEnabled=true;i.glowEnabled=true;h.step=11;return;}
   if(h.step===11){
     s.pushRich({id:"system-legacy-unavailable",source:"CPU++",sourceId:"cpu-plus-system",category:"internal",severity:"normal",title:"CPU++ // SYSTEM REPORT",message:"Missing values",metrics:{cpuPercent:null,networkUp:0,networkDown:0,networkUnknown:0},context:{eventType:"system-observation-report"}});
     h.step++;return;}
   if(h.step===12){if(!p||p.snapshot.rows[0].value!==null)return;if(p.snapshot.network!==null||!e(p,"systemNotificationNetworkUnavailable")?.visible||e(p,"systemNotificationValue_CPU").text!=="N/A"){h.fail("truthful unavailable");return;}console.info("SYSTEM_DECK_NATIVE_PASS actual typed report popup and wide/compact Hub, unavailable and role glyphs");Qt.quit();}
 }}
}
