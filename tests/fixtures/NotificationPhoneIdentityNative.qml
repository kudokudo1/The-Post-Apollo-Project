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
 Process{id:sender;command:["/usr/bin/env","PA_NOTIFICATION_PRIVATE_BUS=YES_SYNTHETIC_ONLY","/usr/bin/python3","tests/notifications/native_phone_identity_sender.py"];stdout:SplitParser{onRead:line=>{if(line==="SYNTHETIC_BLUEFERRY_READY")r.ready=true;console.info(line);}}}
 function find(item,name){if(!item)return [];let out=item.objectName===name?[item]:[];for(const child of item.children||[])out=out.concat(find(child,name));return out;}
 function fail(msg){console.error("BLUEFERRY_IDENTITY_FAIL",msg);Qt.callLater(()=>Qt.exit(1));}
 Timer{interval:250;repeat:true;running:true;onTriggered:{
  r.ticks++;const s=NotificationsService;if(r.ticks>120){r.fail("timeout");return;}
  if(!r.started&&r.ticks>=8&&s.policyReady){s.normalTimeoutMs=12000;r.started=true;sender.running=true;}
  if(!r.ready)return;
  const entries=[];for(let i=0;i<s.notifications.count;i++){const n=s.notifications.get(i);if(n.source==="BlueFerry")entries.push(n);}
  if(entries.length<5||s.phoneIdentityRequest||s.phoneIdentityQueue.length)return;
  const a=entries.find(n=>n.title==="Synthetic registered"),n=entries.find(n=>n.title==="Synthetic legacy"),x=entries.find(n=>n.title==="Synthetic nonmessage"),w=entries.find(n=>n.title==="Synthetic wrong profile"),app=entries.find(n=>n.title==="Synthetic registered app");
  if(!a?.messagePresentation||!a.messageAvatarProvided||!n?.messagePresentation||n.messageAvatarProvided||x?.messagePresentation){r.fail("actual native identity classification");return;}
  if(a.category!=="im.received"||n.category!=="im.received"||w.category!=="im.received"||x.category!=="generic"||app.category!=="generic"){r.fail("category routing");return;}
  if(a.context.phoneDeviceName!=="Registered Synthetic iPhone"||app.context.phoneDeviceName!=="Registered Synthetic iPhone"||n.context.phoneDeviceName||w.context.phoneDeviceName||x.context.phoneDeviceName){r.fail("exact profile or fallback");return;}
  const popCards=find(popup.contentItem,"nativePhonePopupCard");
  const liveCard=popCards.find(c=>c.title==="Synthetic registered");
  if(!liveCard)return;
  const liveLabel=find(liveCard,"popupNotificationSource")[0];
  if(!liveLabel||liveLabel.text!=="Registered Synthetic iPhone"||liveCard.organizationFacets.domain!=="social"){r.fail("actual popup source and green role");return;}
  hub.menuOpen=true;
  const cards=find(hub.contentItem,"notificationHistoryEntry");
  const target=cards.find(c=>c.title==="Synthetic registered");
  if(!target||!target.visible)return;
  const label=find(target,"historyNotificationSource")[0];
  if(!label||label.text!=="Registered Synthetic iPhone"||target.baseTone!=="social"||String(target.sourceColor)!==String(hub.omnitrixGreen)){r.fail("actual green named history renderer");return;}
  const generic=cards.find(c=>c.title==="Synthetic registered app");
  if(!generic||generic.baseTone==="social"){r.fail("ordinary app must not become Social");return;}
  console.info("BLUEFERRY_IDENTITY_PASS exact registered nickname, unbound fallback, actual Social green and ordinary Apps card");
  Qt.callLater(()=>Qt.quit());
 }}
}
