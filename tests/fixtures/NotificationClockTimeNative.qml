import QtQuick
import Quickshell
import qs.services.notifications
import qs.components as Components
import "modules" as Modules
import "widgets/notifications"
ShellRoot{
    id:h
    property int step:0
    property int ticks:0
    property string eventId:"fictional-clock-event"
    property double initialAt:Date.parse("2026-07-01T02:30:00Z")
    property double initialUpdated:Date.parse("2026-07-01T03:15:00Z")
    property double revisedAt:0
    Modules.Clock{id:clock;visible:false}
    Modules.Notifications{id:popup;screen:Quickshell.screens[0];weatherUse24Hour:clock.is24Hour}
    NotificationsHubW{id:hub;screen:Quickshell.screens[0];menuOpen:true;weatherUse24Hour:clock.is24Hour}
    function all(i,name){if(!i)return [];let result=i.objectName===name?[i]:[];for(const c of i.children??[])result=result.concat(all(c,name));return result;}
    function exact(id){const s=NotificationsService;const at=s.indexOfNotification(s.notifications,id);return at<0?null:s.notifications.get(at);}
    function text(root,name,raw){return all(root.contentItem,name).find(i=>i.visible&&i.documentSelectionValue===raw)??null;}
    function verify(i,mode){if(!i||i.use24Hour!==mode||i.truncated)return false;const tone=mode?Components.Colors.orange:Components.Colors.cyan;return i.text.includes("<font color='"+Components.Colors.white+"'>")&&i.text.includes("<font color='"+tone+"'>")&&i.glowText.includes("<font color='"+tone+"'>")&&i.documentSelectionValue===i.rawText;}
    function fail(reason){console.error("NOTIFICATION_CLOCK_FAIL",step,reason);Qt.exit(1)}
    Timer{interval:200;repeat:true;running:true;onTriggered:{
        if(++h.ticks>130){h.fail("timeout");return;}
        const s=NotificationsService;if(!s.historyReady||!s.policyReady)return;
        if(h.step===0){if(h.ticks<12)return;clock.is24Hour=false;s.normalTimeoutMs=30000;s.pushRich({id:h.eventId,source:"FICTIONAL APP",sourceId:"fictional-clock",category:"generic",severity:"normal",title:"Clock witness",message:"No external action",createdAt:h.initialAt,updatedAt:h.initialUpdated});h.step++;return;}
        const event=h.exact(h.eventId);if(!event)return;
        const expected=hub.eventTimestamp(event.createdAt,event.updatedAt),p=h.text(popup,"popupNotificationTimestamp",expected),i=h.text(hub,"historyNotificationTimestamp",expected);
        if(h.step===1){if(!p||!i)return;if(!h.verify(p,false)||!h.verify(i,false)||event.createdAt!==h.initialAt||event.updatedAt!==h.initialUpdated){h.fail("ordinary receipt and latest activity 12h");return;}if(Quickshell.env("TZ")==="America/New_York"&&expected!=="06/30/26  11:15 PM"){h.fail("local DST");return;}clock.is24Hour=true;h.step++;return;}
        if(h.step===2){if(!p||!i)return;if(!h.verify(p,true)||!h.verify(i,true)||event.createdAt!==h.initialAt||event.updatedAt!==h.initialUpdated){h.fail("same stored record reactive 24h");return;}if(Quickshell.env("TZ")==="America/New_York"&&expected!=="06/30/26  23:15 PM"){h.fail("24h suffix and local DST");return;}s.pushRich({id:h.eventId,source:"FICTIONAL APP",sourceId:"fictional-clock",category:"generic",severity:"normal",title:"Clock witness revised",message:"Updated event"});h.step++;return;}
        if(h.step===3){if(!p||!i)return;if(event.createdAt!==h.initialAt||event.updatedAt<=h.initialUpdated||!h.verify(p,true)||!h.verify(i,true)){h.fail("real revision preserves receipt time and uses update");return;}h.revisedAt=event.updatedAt;s.dismissPopup(h.eventId);clock.is24Hour=false;h.step++;return;}
        if(h.step===4){if(!i)return;if(!h.verify(i,false)||event.createdAt!==h.initialAt||event.updatedAt!==h.revisedAt||s.indexOfNotification(s.activeNotifications,h.eventId)>=0){h.fail("archived row re-renders without mutation");return;}console.info("NOTIFICATION_CLOCK_PASS exact ordinary/revised/archive and actual shared Clock 12/24");Qt.quit();}
    }}
}
