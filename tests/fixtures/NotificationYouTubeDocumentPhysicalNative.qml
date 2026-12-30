import QtQuick
import Quickshell
import Quickshell.Io
import qs.services.notifications
import "modules" as Modules
import "widgets/notifications"
ShellRoot{
 id:r
 Component.onCompleted:if(Quickshell.env("PA_YOUTUBE_PRIVATE_ROUTE")!=="YES_SYNTHETIC_ONLY")Qt.exit(3)
 Modules.Notifications{id:popup;screen:Quickshell.screens[0]}
 NotificationsHubW{id:hub;screen:Quickshell.screens[0];menuOpen:false}
 property int ticks:0;property int phase:0;property int serial:0;property bool ready:false;property bool defaultInvoked:false;property bool exactOpened:false
 Process{id:sender;command:["/usr/bin/env","PA_NOTIFICATION_PRIVATE_BUS=YES_SYNTHETIC_ONLY","/usr/bin/python3","tests/notifications/native_youtube_visual_sender.py"];stdout:SplitParser{onRead:line=>{console.info(line);if(line==="YOUTUBE_SYNTHETIC_READY")r.ready=true;if(line==="YOUTUBE_NATIVE_DEFAULT")r.defaultInvoked=true;if(line==="YOUTUBE_EXACT_ARCHIVE_ARGV")r.exactOpened=true;}}}
 function all(item,name){if(!item)return [];let out=item.objectName===name?[item]:[];for(const child of item.children||[])out=out.concat(all(child,name));return out;}
 function first(item,name){return all(item,name).find(i=>i.visible);}
 function fail(msg){console.error("FINANCE_PHYSICAL_FAIL",msg);Qt.exit(1);}
 function click(kind,win,item,x,y){const p=item.mapToItem(win.contentItem,x,y);console.info("FINANCE_POINTER_READY "+JSON.stringify({serial:++serial,kind:kind,x:Math.round(1920-win.implicitWidth-win.margins.right+p.x),y:Math.round(win.margins.top+p.y),button:272}));}
 Timer{interval:250;repeat:true;running:true;onTriggered:{
  r.ticks++;const s=NotificationsService;if(r.ticks>85){r.fail("timeout phase="+r.phase);return;}
  if(r.phase===0&&r.ticks>=8&&s.policyReady){s.normalTimeoutMs=6000;sender.running=true;r.phase=1;}
  else if(r.phase===1&&r.ready&&popup.popupPointerReady){const action=r.first(popup.contentItem,"notificationNativeActionButton"),thumb=r.first(popup.contentItem,"notificationVideoThumbnail"),avatar=r.first(popup.contentItem,"notificationPopupArtwork");if(!action||!thumb||!avatar||thumb.status!==Image.Ready||avatar.status!==Image.Ready)return;if(r.first(popup.contentItem,"notificationPopupTitle")?.text!=="Synthetic Creator // Live video"||thumb.source.toString()===avatar.source.toString()){r.fail("avatar/thumbnail conflated");return;}r.click("click",popup,action,action.width/2,action.height/2);r.phase=2;}
  else if(r.phase===2&&r.defaultInvoked){console.info("FINANCE_POINTER_READY "+JSON.stringify({serial:++r.serial,kind:"move",x:10,y:500}));hub.menuOpen=true;r.phase=3;}
  else if(r.phase===3){const entries=r.all(hub.contentItem,"notificationHistoryEntry");const archive=entries.find(e=>e.title==="Native archived title"),unknown=entries.find(e=>e.title==="Native unavailable title");if(!archive||!unknown||!unknown.youtubeUnavailable)return;
   if(r.first(archive,"notificationHubTitle")?.text!=="Synthetic Creator // Archived video"||r.first(unknown,"notificationHubTitle")?.text!=="Native unavailable title"||archive.youtubeMedia?.videoUrl!=="https://www.youtube.com/watch?v=ARCHIVE_ab1"||!r.first(archive,"notificationVideoThumbnail")||s.hasYoutubeVideoDestination(unknown.notificationId)){r.fail("archive roles");return;}
   if(hub.openNotificationDestination(unknown.notificationId,unknown.sourceId,unknown.source,unknown.websiteHost)!=="video-unavailable"){r.fail("unknown went home");return;}
   if(s.indexOfNotification(s.activeNotifications,archive.notificationId)>=0)return;
   r.click("double",hub,archive,Math.min(250,archive.width-120),archive.height-35);r.phase=4;
  }else if(r.phase===4&&r.exactOpened){console.info("FINANCE_PHYSICAL_NATIVE_PASS exact live native default, archived typed video and unknown unavailable; distinct creator/thumbnail");Qt.quit();}
 }}
}
