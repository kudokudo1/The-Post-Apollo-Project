import QtQuick
import Quickshell
import Quickshell.Io
import qs.services.notifications
import "widgets/notifications"
ShellRoot {
 id:r
 NotificationsHubW {id:hub;screen:Quickshell.screens[0];menuOpen:true;onKeyboardOwnershipRequested:keyboardActive=true}
 property int phase:0;property int ticks:0;property int serial:0
 property bool received:false;property bool providerReady:false;property string eventId:"";property int epoch:-1
 Process{id:sender;command:["/usr/bin/env","PA_NOTIFICATION_PRIVATE_BUS=YES_SYNTHETIC_ONLY","/usr/bin/python3","tests/notifications/native_inline_reply_sender.py"];stdout:SplitParser{onRead:line=>{console.info(line);if(line==="SYNTHETIC_REPLY_READY")r.providerReady=true;if(line==="SYNTHETIC_REPLY_RECEIVED=Synthetic reply ☀")r.received=true;}} stderr:SplitParser{onRead:line=>console.error(line)}}
 function find(item,name){if(!item)return null;if(item.objectName===name&&item.visible)return item;for(const child of item.children||[]){const hit=find(child,name);if(hit)return hit;}return null;}
 function fail(msg){console.error("FINANCE_PHYSICAL_FAIL",msg);Qt.exit(1);}
 function click(item){const p=item.mapToItem(hub.contentItem,item.width/2,item.height/2);console.info("FINANCE_POINTER_READY "+JSON.stringify({serial:++serial,kind:"click",x:Math.round(1920-hub.implicitWidth-hub.margins.right+p.x),y:Math.round(hub.margins.top+p.y),button:272}));}
 Timer{interval:250;repeat:true;running:true;onTriggered:{
  r.ticks++;if(r.ticks>60){r.fail("timeout phase="+r.phase);return;}
  const service=NotificationsService;
  const field=r.find(hub.contentItem,"notificationInlineReplyField"),send=r.find(hub.contentItem,"notificationInlineReplySend");
  if(r.phase===0&&r.ticks>=8&&service.policyReady&&service.historyReady){service.normalTimeoutMs=4000;sender.running=true;r.phase=1;}
  else if(r.phase===1&&r.providerReady&&field&&send){for(let i=0;i<service.notifications.count;i++){const entry=service.notifications.get(i);if(entry.source==="Synthetic Chat")r.eventId=entry.id;else if((entry.source==="Synthetic NoReply"||entry.source==="Synthetic Replaced")&&service.inlineReplyCapability(entry.id)){r.fail("unsupported/replaced capability");return;}}
   const cap=service.inlineReplyCapability(r.eventId);if(!cap){r.fail("native capability missing");return;}r.epoch=cap.epoch;if(service.dispatchInlineReply(r.eventId,r.epoch+1,"wrong token")){r.fail("wrong token dispatched");return;}r.click(field);r.phase=2;}
  else if(r.phase===2){if(!field?.activeFocus){r.fail("reply field focus");return;}field.text="Synthetic reply ☀";if(r.received){r.fail("auto-send");return;}r.phase=3;r.ticks=0;}
  else if(r.phase===3&&r.ticks>=21){if(!send?.enabled||!service.replyFocusHold||service.replyFocusHold.id!==r.eventId){r.fail("focus did not preserve live callback beyond ordinary timeout");return;}r.click(send);r.phase=4;}
  else if(r.phase===4&&r.received){const i=service.indexOfNotification(service.notifications,r.eventId);if(i<0||service.notifications.get(i).inlineReplyReceipt!=="handed-to-source"||service.inlineReplyCapability(r.eventId)||service.dispatchInlineReply(r.eventId,r.epoch,"duplicate")){r.fail("receipt/replay");return;}console.info("FINANCE_PHYSICAL_NATIVE_PASS actual native sender callback, exact reply, explicit click only, focus hold beyond timeout, replay refused");Qt.quit();}
 }}
}
