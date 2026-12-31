import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import qs.services.notifications
import "widgets/notifications"
ShellRoot{
 id:h
 property int step:0;property int ticks:0;property bool saving:false
 TestEvent{id:pointer}
 NotificationsHubW{id:hub;screen:Quickshell.screens[0];menuOpen:true;WlrLayershell.keyboardFocus:WlrKeyboardFocus.Exclusive}
 function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children??[]){const x=find(c,n);if(x)return x;}return null}
 function get(n){return find(hub.contentItem,n)}
 function click(i){return !!i&&i.visible&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
 function check(ok,msg){if(!ok){console.error("NOTIFICATION_UNIVERSAL_LOCK_FAIL",step,msg);Qt.exit(1)}return ok}
 function capture(i,name,next){saving=true;i.grabToImage(im=>{if(!h.check(im.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/"+name+".png"),"capture"))return;h.saving=false;h.step=next;})}
 Timer{interval:220;repeat:true;running:true;onTriggered:{
  if(h.saving)return;if(++h.ticks>120){h.check(false,"timeout");return;}
  const s=NotificationsService,lock=get("notificationHistoryCapacityLock"),apply=get("notificationHistoryCapacityApply"),fader=get("notificationHistoryLimitFader"),glyph=find(lock,"universalLockGlyph");
  if(!s.historyReady||!lock||!apply||!fader||!glyph)return;
  if(h.step===0){if(!h.check(!lock.locked&&lock.label==="🗝"&&glyph.text==="🗝"&&glyph.font.pixelSize===15&&lock.width===24&&lock.height===28&&lock.contentGlowSource===null,"actual shared History key and native dimensions"))return;h.capture(glyph,"history-key-face",1);return;}
  if(h.step===1){h.capture(lock,"history-key-button",2);return;}
  if(h.step===2){if(!h.check(h.click(lock)&&s.historyCapacityLocked&&lock.locked&&glyph.text==="🔒︎"&&!fader.enabledSlider,"actual owner locked by pointer"))return;h.step++;return;}
  if(h.step===3){const old=s.maxHistoryEntries;hub.previewHistoryCapacity(old+100);s.setMaxHistoryEntries(old+100);if(!h.check(s.maxHistoryEntries===old&&hub.pendingHistoryCapacity===old&&!apply.enabled,"locked owner refuses pending capacity and Apply"))return;h.capture(glyph,"history-lock-face",4);return;}
  if(h.step===4){h.capture(lock,"history-lock-button",5);return;}
  if(h.step===5){if(!h.check(h.click(lock)&&!s.historyCapacityLocked&&fader.enabledSlider,"actual owner unlock"))return;hub.previewHistoryCapacity(s.maxHistoryEntries+100);h.step++;return;}
  if(h.step===6){if(!h.check(hub.historyCapacityDirty&&apply.enabled&&!lock.available&&!lock.enabled&&h.click(lock)&&!s.historyCapacityLocked,"unsaved Apply draft cannot lock"))return;if(!h.check(h.click(apply)&&s.maxHistoryEntries===400,"actual explicit Apply"))return;h.step++;return;}
  if(h.step===7){if(!lock.enabled)return;if(!h.check(h.click(lock)&&s.historyCapacityLocked&&s.maxHistoryEntries===400&&!fader.enabledSlider,"applied capacity can lock; no pruning on lock"))return;console.info("NOTIFICATION_UNIVERSAL_LOCK_PASS");Qt.quit();}
 }}
}
