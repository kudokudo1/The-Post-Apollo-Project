import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import qs.services.notifications
import qs.components as Components
import "widgets/notifications"
ShellRoot{
    id:h
    property string phase:Quickshell.env("PA_REPORT_PHASE")||"write"
    property int step:0
    property int ticks:0
    property bool waiting:false
    TestEvent{id:pointer}
    NotificationsHubW{id:hub;screen:Quickshell.screens[0];menuOpen:true;WlrLayershell.keyboardFocus:WlrKeyboardFocus.Exclusive;TestEvent{id:keys}}
    function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children||[]){const q=find(c,n);if(q)return q;}return null;}
    function get(n){return find(hub.contentItem,n);}
    function check(ok,why){if(!ok){console.error("NOTIFICATION_PX6_FAIL",step,why);waiting=true;Qt.callLater(()=>Qt.exit(1));}return ok;}
    function click(i){return !!i&&i.visible&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0);}
    function hold(i,high){const y=high?9:i.height-9;pointer.mouseMove(i,i.width/2,y,10,Qt.NoButton,Qt.NoModifier);return pointer.mousePress(i,i.width/2,y,Qt.LeftButton,Qt.NoModifier,0);}
    function release(i,high){return pointer.mouseRelease(i,i.width/2,high?9:i.height-9,Qt.LeftButton,Qt.NoModifier,0);}
    Timer{interval:300;repeat:true;running:true;onTriggered:{
        if(h.waiting)return;if(++h.ticks>100){h.check(false,"timeout");return;}
        const s=NotificationsService,scroll=h.get("notificationScrollSpeedFader"),limit=h.get("notificationHistoryLimitFader");
        if(!s.historyReady||!s.scrollSettingsReady||!scroll||!limit)return;
        const lock=h.get("notificationScrollSpeedLock"),apply=h.get("notificationHistoryCapacityApply"),capacityLock=h.get("notificationHistoryCapacityLock");
        if(h.phase==="read"){
            if(!h.check(Math.abs(s.scrollSpeedMultiplier-6.9)<.01&&s.scrollSpeedLocked&&s.maxHistoryEntries===4900&&s.historyCapacityLocked&&hub.pendingHistoryCapacity===4900&&apply.committed&&apply.cardRotation===180&&!scroll.enabledSlider&&!limit.enabledSlider,"cold native actual persisted values and locks "+JSON.stringify([s.scrollSpeedMultiplier,s.scrollSpeedLocked,s.maxHistoryEntries,s.historyCapacityLocked,hub.pendingHistoryCapacity,s.historyCapacityPersisted,apply.committed,apply.cardRotation,scroll.enabledSlider,limit.enabledSlider])))return;
            console.info("NOTIFICATION_PX6_PASS read");Qt.quit();return;
        }
        if(h.step===0){
            if(!h.check([scroll,limit].every(f=>f.rotation===90&&f.slimVerticalTrack&&f.quietVerticalGripLight&&f.emissiveVerticalRail&&f.insetMetalVerticalTrack&&f.insetPlastic&&h.find(f,"selectorMetalVerticalCut")?.visible&&h.find(f,"selectorHardwareThumb")?.visible),"actual PX6 shared metal track and molded grip instantiation"))return;
            if(!h.check(s.scrollSpeedMultiplier===1&&s.maxHistoryEntries===300&&h.hold(scroll,true),"actual pointer begins scroll preview"))return;h.step++;return;}
        if(h.step===1){
            if(!h.check(scroll.stepPreviewActive&&Math.abs(scroll.pendingStepValue-7)<.01&&s.scrollSpeedMultiplier===1,"held preview max, owner unchanged until release"))return;
            h.release(scroll,true);h.step++;return;}
        if(h.step===2){
            if(!h.check(s.scrollSpeedMultiplier===7,"physical right endpoint commits 7x"))return;
            pointer.mouseWheel(scroll,scroll.width/2,scroll.height/2,Qt.NoButton,Qt.NoModifier,0,-120,0);h.step++;return;}
        if(h.step===3){
            if(!h.check(Math.abs(s.scrollSpeedMultiplier-6.9)<.01&&h.click(lock)&&s.scrollSpeedLocked&&!scroll.enabledSlider,"wheel step and actual scroll lock"))return;
            h.hold(scroll,false);h.release(scroll,false);h.step++;return;}
        if(h.step===4){
            if(!h.check(Math.abs(s.scrollSpeedMultiplier-6.9)<.01&&h.hold(limit,true),"locked speed refuses pointer; capacity preview starts"))return;h.step++;return;}
        if(h.step===5){
            if(!h.check(limit.stepPreviewActive&&limit.pendingStepValue===5000&&s.maxHistoryEntries===300&&hub.pendingHistoryCapacity===300,"capacity hold cannot prune or commit"))return;
            h.release(limit,true);h.step++;return;}
        if(h.step===6){
            if(!h.check(apply.cardRotation===0&&!apply.committed&&apply.activeBorderColor===Components.Colors.blue,"actual upright SD before Apply and canonical blue border"))return;
            waiting=true;if(!apply.grabToImage(img=>{img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/notification-history-sd-apply.png");waiting=false;step=61;})){h.check(false,"SD apply capture");}return;}
        if(h.step===61){
            if(!h.check(hub.pendingHistoryCapacity===5000&&s.maxHistoryEntries===300&&apply.enabled&&!capacityLock.enabled&&apply.cardRotation===0&&!apply.committed&&h.click(apply)&&s.maxHistoryEntries===5000&&apply.cardRotation===0&&!apply.committed,"actual apply is distinct; dirty cannot lock"))return;
            hub.requestWindowWidth("compact");h.step=7;return;}
        if(h.step===7){
            const mount=limit.parent,here=mount.mapToItem(hub.contentItem,0,0);
            if(!h.check(here.x>=0&&here.x+mount.width<=hub.contentItem.width+1&&mount.width>=70&&limit.handleTravel()>0,"compact physical fader fits and has nonzero travel"))return;
            pointer.mouseMove(limit,limit.width/2,limit.height/2,10,Qt.NoButton,Qt.NoModifier);
            pointer.mouseWheel(limit,limit.width/2,limit.height/2,Qt.NoButton,Qt.NoModifier,0,-120,0);h.step++;return;}
        if(h.step===8){
            if(!h.check(hub.pendingHistoryCapacity===4900&&s.maxHistoryEntries===5000,"capacity wheel detent changes only draft"))return;
            limit.forceActiveFocus();keys.keyClick(Qt.Key_Right,Qt.NoModifier,0);h.step++;return;}
        if(h.step===9){
            if(!h.check(hub.pendingHistoryCapacity===5000&&s.maxHistoryEntries===5000,"keyboard right exact horizontal detent"))return;
            keys.keyClick(Qt.Key_Left,Qt.NoModifier,0);h.step++;return;}
        if(h.step===10){
            if(!h.check(hub.pendingHistoryCapacity===4900&&h.click(apply)&&s.maxHistoryEntries===4900&&h.click(capacityLock)&&s.historyCapacityLocked&&!limit.enabledSlider,"keyboard left, explicit Apply and actual history lock"))return;
            h.hold(limit,false);h.release(limit,false);
            h.step++;return;}
        if(h.step===11){
            if(!h.check(s.maxHistoryEntries===4900&&hub.pendingHistoryCapacity===4900,"locked history refuses pointer"))return;
            if(s.historyStatus!=="saved"||s.historyCapacityPersisted!==4900){if(!h.check(!apply.committed&&apply.cardRotation===0,"pending save remains upright"))return;return;}
            if(!h.check(apply.committed&&apply.cardRotation===180&&apply.fillColor===Components.Colors.yellow&&h.find(apply,"saveButtonCardArtwork").rotation===180,"actual saved receipt flips canonical SD only after acknowledged persistence"))return;
            waiting=true;if(!apply.grabToImage(img=>{img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/notification-history-sd-saved.png");waiting=false;step=111;})){h.check(false,"SD saved capture");}return;}
        if(h.step===111){waiting=true;if(!apply.parent.parent.grabToImage(img=>{img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/notification-px6-faders.png");waiting=false;step=12;})){h.check(false,"real fader row capture");}return;}
        if(h.step===12){console.info("NOTIFICATION_PX6_PASS write");Qt.quit();}
    }}
}
