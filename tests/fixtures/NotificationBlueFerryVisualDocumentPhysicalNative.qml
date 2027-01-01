import QtQuick
import Quickshell
import Quickshell.Io
import qs.services.notifications
import "modules" as Modules
import "widgets/notifications"
ShellRoot{
 id:r
 Modules.Notifications{id:popup;screen:Quickshell.screens[0]}
 NotificationsHubW{id:hub;screen:Quickshell.screens[0];menuOpen:false}
 property int ticks:0;property bool started:false;property bool ready:false
 Process{id:sender;command:["/usr/bin/env","PA_NOTIFICATION_PRIVATE_BUS=YES_SYNTHETIC_ONLY","/usr/bin/python3","tests/notifications/native_blueferry_visual_sender.py"];stdout:SplitParser{onRead:line=>{if(line==="SYNTHETIC_BLUEFERRY_READY")r.ready=true;console.info(line);}}}
 function find(item,name){if(!item)return [];let out=item.objectName===name?[item]:[];for(const child of item.children||[])out=out.concat(find(child,name));return out;}
 function fail(msg){console.error("FINANCE_PHYSICAL_FAIL",msg);Qt.exit(1);}
 Timer{interval:250;repeat:true;running:true;onTriggered:{
  r.ticks++;const s=NotificationsService;if(r.ticks>45){r.fail("timeout");return;}
  if(!r.started&&r.ticks>=8&&s.policyReady){s.normalTimeoutMs=12000;r.started=true;sender.running=true;}
  if(!r.ready)return;
  const entries=[];for(let i=0;i<s.notifications.count;i++){const n=s.notifications.get(i);if(n.source==="BlueFerry")entries.push(n);}
  if(entries.length<3||r.ticks<12)return;
  const a=entries.find(n=>n.title==="Synthetic avatar"),n=entries.find(n=>n.title==="Synthetic no avatar"),x=entries.find(n=>n.title==="Synthetic nonmessage");
  if(!a?.messagePresentation||!a.messageAvatarProvided||!n?.messagePresentation||n.messageAvatarProvided||x?.messagePresentation){r.fail("identity classification "+JSON.stringify(entries.map(e=>[e.title,e.messagePresentation,e.messageAvatarProvided,e.image])));return;}
  hub.menuOpen=true;
  if(r.ticks<16)return;
  const fallback=find(hub.contentItem,"hubMessageSignalFallback").filter(i=>i.visible);
  if(fallback.length!==1||fallback[0].stateName!=="medium"||fallback[0].marks.length!==5||fallback[0].coreGlyphSize!==18||fallback[0].implicitWidth*fallback[0].scale>fallback[0].parent.width-2*hub.appIconInnerMargin+.01){r.fail("expected one message-only fallback "+fallback.length);return;}
  const images=find(hub.contentItem,"notificationHubArtwork").filter(i=>i.visible&&i.status===Image.Ready);
  if(!images.length){r.fail("provided native avatar not rendered");return;}
  console.info("FINANCE_PHYSICAL_NATIVE_PASS actual native BlueFerry shape: contact avatar, message-only star, ordinary nonmessage retained");Qt.quit();
 }}
}
