import QtQuick
import Quickshell
import qs.services.notifications
import "modules" as Modules
import "widgets/notifications"
ShellRoot {
 id:r
 Modules.Notifications { id:popup; screen:Quickshell.screens[0] }
 NotificationsHubW { id:hub; screen:Quickshell.screens[0]; menuOpen:false }
 property int phase:0
 property int ticks:0
 property int serial:0
 property int heldRemaining:0
 property double releasedAt:0
 property string eventId:"synthetic-notification-stack"
 property string payload:"{\"version\":1,\"count\":4,\"items\":[{\"index\":1,\"png\":\"iVBORw0KGgoAAAANSUhEUgAAACAAAAAYCAIAAAAUMWhjAAAAJElEQVR4nGP8z0BbwERj80ctGLVg1IJRC0YtGLVg1IJRC6gEAPHIAS8Wxt4fAAAAAElFTkSuQmCC\"},{\"index\":2,\"png\":\"iVBORw0KGgoAAAANSUhEUgAAACAAAAAYCAIAAAAUMWhjAAAAJUlEQVR4nGNkaGCgKWCirfGjFoxaMGrBqAWjFoxaMGrBqAXUAgBuowCwfFg98AAAAABJRU5ErkJggg==\"},{\"index\":3,\"png\":\"iVBORw0KGgoAAAANSUhEUgAAACAAAAAYCAIAAAAUMWhjAAAAJklEQVR4nGNkYPjPQEvARFPTRy0YtWDUglELRi0YtWDUglELqAYA78oBL0tqEugAAAAASUVORK5CYII=\"},{\"index\":4,\"png\":\"iVBORw0KGgoAAAANSUhEUgAAACAAAAAYCAIAAAAUMWhjAAAAJklEQVR4nGP8/5+BpoCJtsaPWjBqwagFoxaMWjBqwagFoxZQCwAA/zkCLlJZm3gAAAAASUVORK5CYII=\"}]}"
 function find(item,name){if(!item)return null;if(item.objectName===name&&(!name.endsWith("AttachmentStack")||item.eventKey===r.eventId))return item;for(const child of item.children||[]){const hit=find(child,name);if(hit)return hit;}return null;}
 function fail(msg){console.error("FINANCE_PHYSICAL_FAIL",msg);Qt.exit(1);}
 function req(kind,window,item){const p=item.mapToItem(window.contentItem,item.width/2,item.height/3);console.info("FINANCE_POINTER_READY "+JSON.stringify({serial:++serial,kind:kind,x:Math.round(1920-window.implicitWidth-window.margins.right+p.x),y:Math.round(window.margins.top+p.y),delta:-120,steps:1}));}
 Timer {interval:250;repeat:true;running:true;onTriggered:{
  r.ticks++;
  if(r.ticks>130){r.fail("timeout phase="+r.phase);return;}
  const s=NotificationsService;
  const p=r.find(popup.contentItem,"popupAttachmentStack");
  const h=r.find(hub.contentItem,"hubAttachmentStack");
  if(r.phase===0&&r.ticks>=12&&s.policyReady&&s.historyReady){
   s.normalTimeoutMs=4000;s.pushRich({id:r.eventId,category:"im.received",source:"Synthetic Messages",title:"Synthetic",message:"4 photos",attachmentPreviewJson:r.payload});r.phase=1;
  }else if(r.phase===1&&p&&p.visible&&p.frontReady&&popup.popupPointerReady){
   if(p.x>150||!r.find(p.parent,"popupNotificationMessage")?.visible||r.find(p.parent,"popupNotificationMessage").mapToItem(p.parent,0,0).x<p.x+p.width||p.visibleCards!==3||p.currentPhoto!==1||!r.find(p.parent,"popupMessageSignalFallback").visible){r.fail("initial popup");return;}r.req("move",popup,p);r.phase=2;
  }else if(r.phase===2&&s.popupExpirationHold?.id===r.eventId){r.heldRemaining=s.popupExpirationHold.remaining;r.req("wheel",popup,p);r.phase=3;r.ticks=0;
  }else if(r.phase===3&&r.ticks>=20){
   if(!p||!p.frontReady||p.currentPhoto!==4||s.popupExpirationHold?.id!==r.eventId){r.fail("hold/wheel "+p?.currentPhoto);return;}
   console.info("FINANCE_PHYSICAL_WITNESS popup retained beyond timeout, wheel cycles, stack 3");console.info("FINANCE_POINTER_READY "+JSON.stringify({serial:++r.serial,kind:"move",x:10,y:500}));r.phase=4;
  }else if(r.phase===4&&!s.popupExpirationHold){r.releasedAt=Date.now();r.phase=5;
  }else if(r.phase===5&&s.indexOfNotification(s.activeNotifications,r.eventId)<0){
   if(Date.now()-r.releasedAt<r.heldRemaining-650){r.fail("expired too early");return;}hub.menuOpen=true;r.phase=6;
  }else if(r.phase===6&&h&&h.visible&&h.frontReady){if(h.x>150||!r.find(h.parent,"hubNotificationMessage")?.visible||r.find(h.parent,"hubNotificationMessage").x<h.x+h.width||h.currentPhoto!==1||h.visibleCards!==3){r.fail("history stack");return;}r.req("wheel",hub,h);r.phase=7;r.ticks=0;
  }else if(r.phase===7&&r.ticks>3){if(h?.currentPhoto!==4||!h.frontReady){r.fail("hub wheel "+h?.currentPhoto);return;}console.info("FINANCE_PHYSICAL_NATIVE_PASS popup/Hub actual stacked photos, wheel and resume");Qt.quit();}
 }}
}
