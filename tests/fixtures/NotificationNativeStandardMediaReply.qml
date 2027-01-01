import QtQuick
import Quickshell
import Quickshell.Io
import qs.services.notifications
import "modules" as Modules
import "widgets/notifications"
ShellRoot {
    id:r
    Component.onCompleted:if(Quickshell.env("PA_NOTIFICATION_PRIVATE_BUS")!=="YES_SYNTHETIC_ONLY")Qt.exit(3)
    Modules.Notifications{id:popup;screen:Quickshell.screens[0]}
    NotificationsHubW{id:hub;screen:Quickshell.screens[0];menuOpen:false}
    property int phase:0;property int ticks:0;property int epoch:-1;property string chatId:"";property bool replyReceived:false
    Process{id:sender;command:["/usr/bin/python3","tests/notifications/native_standard_media_reply_sender.py"];stdout:SplitParser{onRead:line=>{console.info(line);if(line==="STANDARD_MEDIA_REPLY")r.replyReceived=true}}}
    function find(item,name){if(!item)return null;if(item.objectName===name&&item.visible)return item;for(const c of item.children??[]){const hit=find(c,name);if(hit)return hit}return null}
    function rows(title){const s=NotificationsService.notifications;for(let i=0;i<s.count;i++)if(s.get(i).title===title)return s.get(i);return null}
    function all(item,name){if(!item)return [];let out=item.objectName===name?[item]:[];for(const c of item.children??[])out=out.concat(all(c,name));return out}
    function fail(msg){console.error("STANDARD_MEDIA_REPLY_FAIL",phase,msg);Qt.exit(1)}
    Timer{interval:200;repeat:true;running:true;onTriggered:{
        const s=NotificationsService;if(++r.ticks>130){r.fail("timeout");return}
        if(r.phase===0){if(!s.policyReady||!s.historyReady)return;s.normalTimeoutMs=3000;sender.running=true;r.phase=1;return}
        if(r.phase===1){const e=r.rows("Synthetic standard YouTube"),thumb=r.find(popup.contentItem,"notificationNativeBodyThumbnail"),msg=r.find(popup.contentItem,"popupNotificationMessage");if(!e||!thumb||thumb.status!==Image.Ready||!msg)return;
            if(!e.nativeBodyMedia||!msg.text.includes("Synthetic uploaded video")||thumb.mapToItem(popup.contentItem,0,0).x+thumb.width>msg.mapToItem(popup.contentItem,0,0).x){r.fail("native generic artwork to left of text; no inferred video identity");return}
            if(!e.imagePreview)return;r.phase=2;return}
        if(r.phase===2){const e=r.rows("Synthetic standard chat"),thumb=r.find(popup.contentItem,"notificationNativeBodyThumbnail");if(!e||!thumb||thumb.status!==Image.Ready)return;const cap=s.inlineReplyCapability(e.id);if(!e.nativeBodyMedia||!cap)return;
            if(!e.imagePreview)return;r.chatId=e.id;r.epoch=cap.epoch;r.phase=3;return}
        if(r.phase===3){if(s.indexOfNotification(s.activeNotifications,r.chatId)>=0)return;const cap=s.inlineReplyCapability(r.chatId);if(!cap){r.fail("native reply lost with popup timeout");return;}hub.menuOpen=true;r.phase=4;return}
        if(r.phase===4){const entries=r.all(hub.contentItem,"notificationHistoryEntry"),you=entries.find(e=>e.title==="Synthetic standard YouTube"),chat=entries.find(e=>e.title==="Synthetic standard chat");if(!you||!chat)return;const ya=r.find(you,"notificationNativeBodyThumbnail"),ca=r.find(chat,"notificationNativeBodyThumbnail"),cm=r.find(chat,"hubNotificationMessage");if(!ya||!ca||!cm||ya.status!==Image.Ready||ca.status!==Image.Ready)return;
            if(!String(ya.source).startsWith("data:image/png;base64,")||!String(ca.source).startsWith("data:image/png;base64,")||ca.mapToItem(chat,0,0).x+ca.width>cm.mapToItem(chat,0,0).x){r.fail("retained bounded thumbnail and adjacent message");return;}r.phase=5;return}
        if(r.phase===5){const cap=s.inlineReplyCapability(r.chatId),e=r.rows("Synthetic standard chat");if(!cap||cap.epoch===r.epoch||e.message!=="Synthetic revised message")return;
            if(s.dispatchInlineReply(r.chatId,r.epoch,"wrong")||r.replyReceived||!s.dispatchInlineReply(r.chatId,cap.epoch,"Synthetic explicit reply")){r.fail("exact fresh native reply token");return;}r.phase=6;return}
        if(r.phase===6&&r.replyReceived){if(s.inlineReplyCapability(r.chatId)||s.dispatchInlineReply(r.chatId,r.epoch,"duplicate")){r.fail("duplicate reply");return;}console.info("STANDARD_MEDIA_REPLY_PASS standard native images, popup/Hub exact retained artwork and fresh native reply after popup expiry");Qt.quit()}
    }}
}
