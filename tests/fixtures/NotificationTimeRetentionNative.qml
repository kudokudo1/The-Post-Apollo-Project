import QtQuick
import QtTest
import Quickshell
import qs.services.notifications
import "widgets/notifications"
ShellRoot {
    id:r
    property string phase:Quickshell.env("PA_RETENTION_FIXTURE_PHASE")
    property int step:0
    property int ticks:0
    property int duration:0
    NotificationsHubW { id:hub;screen:Quickshell.screens[0];menuOpen:true;activeFilter:"manager" }
    TestEvent{id:pointer}
    function fail(msg){console.error("TIME_RETENTION_NATIVE_FAIL",msg);Qt.exit(1)}
    function find(item,name){if(item.objectName===name)return item;for(const child of item.children||[]){const hit=find(child,name);if(hit)return hit;}return null;}
    function row(id){return NotificationsService.indexOfNotification(NotificationsService.notifications,id)>=0;}
    function click(name){
        const item=find(hub.contentItem,name);if(!item||!item.visible||!item.enabled)return false;
        pointer.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,0);return true;
    }
    function insert(id,source,age){
        NotificationsService.pushRich({id:id,sourceId:source,source:source,title:"Synthetic fixture",message:"Synthetic only",createdAt:Date.now()-age*86400000});
    }
    Timer { interval:250;repeat:true;running:true;onTriggered:{
        const s=NotificationsService;
        if(++r.ticks>240){r.fail("timeout "+r.step);return;}
        if(!s.historyReady||!s.policyReady||!s.favoritesReady)return;
        if(r.phase==="read"){
            if(s.historyRetention.days<=0||!s.historyRetention.enabled||!s.historyRetention.keepFavorites||s.historyRetention.since!==1
                    ||r.row("expired")||!r.row("fresh")||!r.row("favorite")||!r.row("held")){
                r.fail("exact cold history and saved policy");return;
            }
            console.info("TIME_RETENTION_NATIVE_COLD_PASS");Qt.quit();return;
        }
        if(r.step===0){
            if(!s.historyRetentionReady)return;
            if(s.historyRetention.days!==0||s.historyRetention.enabled||!s.historyRetention.keepFavorites){r.fail("legacy default");return;}
            if(!r.click("historyRetentionFader"))return;
            if(s.historyRetention.days<=0){r.fail("actual fader");return;}
            r.duration=s.historyRetention.days;
            if(!r.click("historyRetentionToggle")||!s.historyRetention.enabled){r.fail("actual toggle on");return;}
            if(!r.click("historyRetentionToggle")||s.historyRetention.enabled||s.historyRetention.days!==r.duration){r.fail("actual off retains duration");return;}
            insert("expired","fixture-expired",400);s.dismissPopup("expired");
            insert("favorite","fixture-favorite",400);s.dismissPopup("favorite");
            insert("fresh","fixture-fresh",0);s.dismissPopup("fresh");
            if(!s.setFavorite("fixture-favorite","fixture-favorite","fixture-favorite",true)){r.fail("actual scope favorite");return;}
            r.step=1;
        }else if(r.step===1){
            if(!s.historyRetentionReady)return;
            if(s.checkHistoryRetention()||!r.row("expired")){r.fail("off removed history");return;}
            if(!r.click("historyRetentionToggle")||!s.historyRetention.enabled||s.historyRetention.days!==r.duration){r.fail("re-enable");return;}
            r.step=2;
        }else if(r.step===2){
            if(!s.historyRetentionReady)return;
            if(s.checkHistoryRetention()||!r.row("expired")){r.fail("enable removed existing without review");return;}
            if(!r.click("historyRetentionApplyExisting")||!s.historyRetentionReview||s.historyRetentionReview.rows.length!==1){r.fail("actual review count");return;}
            if(!r.row("expired")){r.fail("review removed history");return;}
            if(!r.click("historyRetentionApplyExisting")||s.historyRetention.since!==1){r.fail("confirmed apply");return;}
            insert("held","fixture-held",400);
            r.step=3;
        }else if(r.step===3){
            if(!s.historyRetentionReady)return;
            // Preserve actual active row for the transaction fixture.
            const i=s.indexOfNotification(s.activeNotifications,"held");
            if(i<0){r.fail("active synthetic row expired before fixture");return;}
            if(!s.checkHistoryRetention()){r.fail("actual atomic retention write");return;}
            r.step=4;
        }else if(r.step===4){
            if(s.historyRetentionWrite||s.historyStatus!=="saved")return;
            if(r.row("expired")||!r.row("fresh")||!r.row("favorite")||!r.row("held")){r.fail("exact removal and protected rows");return;}
            console.info("TIME_RETENTION_NATIVE_PASS actual Manager pointer, opt-in review, atomic write and protected history");Qt.quit();
        }
    }}
}
