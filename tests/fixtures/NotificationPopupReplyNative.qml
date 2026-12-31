import QtQuick
import QtTest
import Quickshell
import Quickshell.Io
import qs.services.notifications
import "widgets/notifications"
import "modules" as Modules
ShellRoot {
 id:r
 property int phase:0;property int ticks:0;property int serial:0;property bool ready:false;property bool unsupportedReady:false;property bool sawUnsupported:false;property bool received:false;property string idExact:"";property int epoch:-1
 Modules.Notifications{id:popup;screen:Quickshell.screens[0]}
 NotificationsHubW{id:hub;screen:Quickshell.screens[0];menuOpen:false;onKeyboardOwnershipRequested:keyboardActive=true}
 TestEvent{id:pointer}
 Process{id:sender;command:["/usr/bin/env","PA_NOTIFICATION_PRIVATE_BUS=YES_SYNTHETIC_ONLY","/usr/bin/python3","tests/notifications/native_popup_reply_sender.py"];stdout:SplitParser{onRead:line=>{if(line==="SYNTHETIC_POPUP_UNSUPPORTED_READY")r.unsupportedReady=true;if(line==="SYNTHETIC_POPUP_READY")r.ready=true;if(line==="SYNTHETIC_POPUP_REPLY=Synthetic popup reply ☀")r.received=true}}}
 function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const c of i.children??[]){const hit=find(c,n);if(hit)return hit;}return null}
 function get(n){return find(popup.contentItem,n)}
 function fail(msg){console.error("FINANCE_PHYSICAL_FAIL NOTIFICATION_POPUP_REPLY_FAIL",phase,msg);Qt.exit(1)}
 function click(item){const p=item.mapToItem(popup.contentItem,item.width/2,item.height/2);console.info("FINANCE_POINTER_READY "+JSON.stringify({serial:++serial,kind:"click",x:Math.round(1920-popup.implicitWidth-popup.margins.right+p.x),y:Math.round(popup.margins.top+p.y),button:272}));return true;}
 function plainKey(item){const p=item.mapToItem(popup.contentItem,item.width/2,item.height/2);console.info("FINANCE_POINTER_READY "+JSON.stringify({serial:++serial,kind:"plain-key",x:Math.round(1920-popup.implicitWidth-popup.margins.right+p.x),y:Math.round(popup.margins.top+p.y),key:30}));}
 function check(ok,msg){if(!ok)fail(msg);return ok}
 function row(title){const s=NotificationsService;for(let i=0;i<s.notifications.count;i++){const e=s.notifications.get(i);if(e.title===title)return e}return null}
 Timer{interval:250;repeat:true;running:true;onTriggered:{
  const s=NotificationsService,field=get("notificationPopupReplyField"),send=get("notificationPopupReplySend"),cancel=get("notificationPopupReplyCancel");
  if(++r.ticks>90){r.fail("timeout");return;}
  if(r.phase===0&&s.policyReady&&s.historyReady&&r.ticks>=10){s.normalTimeoutMs=4000;sender.running=true;r.phase++;return;}
  if(r.phase===1&&r.unsupportedReady&&!r.ready){const status=get("notificationPopupReplyStatus");if(status&&status.text.includes("DOES NOT OFFER")){if(!r.check(!field&&!send&&!popup.focusable,"unsupported live Discord card displays reason instead of fake text field"))return;r.sawUnsupported=true;}return;}
  if(r.phase===1&&r.ready&&field&&send&&popup.popupPointerReady){
    const phone=r.row("Phone hold"),chat=r.row("ChatGPT unsupported"),unsupported=r.row("Discord unsupported"),exact=r.row("Discord synthetic native capability");
    if(!phone||!chat||!unsupported||!exact)return;
    r.idExact=exact.id;const cap=s.inlineReplyCapability(exact.id);if(!r.check(r.sawUnsupported&&cap&&!s.inlineReplyCapability(phone.id)&&!s.inlineReplyCapability(chat.id)&&!s.inlineReplyCapability(unsupported.id)&&s.inlineReplyUnavailable(phone.id).includes("NOT GRANTED")&&s.inlineReplyUnavailable(chat.id).includes("DOES NOT OFFER")&&s.inlineReplyUnavailable(unsupported.id).includes("DOES NOT OFFER")&&!popup.focusable&&!received,"native sender gate and truthful three source reasons; no automatic focus"))return;
    r.epoch=cap.epoch;
    if(!r.check(r.click(field.parent),"actual popup field click"))return;r.phase++;return;
  }
  if(r.phase===2){if(!popup.focusable||!field?.activeFocus)return;if(!r.check(popup.focusable&&field.activeFocus&&s.replyFocusHold?.id===r.idExact&&!r.received,"explicit click owns actual keyboard and native token"))return;r.plainKey(field);r.phase=20;return;}
  if(r.phase===20){if(!field?.text)return;if(!r.check(field.text.toLowerCase()==="a","actual compositor keyboard typed into focused reply popup"))return;field.text="discard this draft";if(!r.check(r.click(cancel),"actual Cancel"))return;r.phase=3;return;}
  if(r.phase===3){if(popup.focusable)return;if(!r.check(!popup.focusable&&field.text===""&&!r.received&&!s.replyFocusHold,"Cancel releases and sends nothing"))return;if(!r.check(r.click(field.parent),"reopen actual popup reply"))return;r.phase++;return;}
  if(r.phase===4){if(!popup.focusable||!field?.activeFocus)return;if(!r.check(field.activeFocus&&popup.focusable&&!r.received&&!s.dispatchInlineReply(r.idExact,r.epoch+1,"wrong token"),"native focus and exact epoch guard"))return;field.text="Synthetic popup reply ☀";r.ticks=0;r.phase++;return;}
  if(r.phase===5&&r.ticks>=20){if(!r.check(send.available&&s.replyFocusHold?.id===r.idExact&&!r.received,"hold callback across ordinary expiration"))return;if(!r.check(r.click(send),"explicit SEND"))return;r.phase++;return;}
  if(r.phase===6&&r.received){const e=r.row("Discord synthetic native capability");if(!r.check(e.inlineReplyReceipt==="handed-to-source"&&!s.inlineReplyCapability(r.idExact)&&!s.dispatchInlineReply(r.idExact,r.epoch,"duplicate")&&!popup.focusable,"exact native callback receipt and no duplicate; keyboard released"))return;hub.menuOpen=true;r.phase++;return;}
  if(r.phase===7){const status=r.find(hub.contentItem,"notificationInlineReplyStatus");if(!status)return;console.info("FINANCE_PHYSICAL_NATIVE_PASS NOTIFICATION_POPUP_REPLY_PASS");Qt.quit();}
 }}
}
