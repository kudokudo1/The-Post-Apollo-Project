import QtQuick
import Quickshell
import Quickshell.Io
import qs.services.notifications
import "modules" as Modules
import "widgets/notifications"
ShellRoot {
 id:r
 property string phase:Quickshell.env("PA_GROUP_PHASE")
 property int ticks:0
 property int stage:0
 property string png:"iVBORw0KGgoAAAANSUhEUgAAACgAAAAoCAIAAAADnC86AAAALklEQVR4nO3NMQ0AAAgDsPnXhidmgoSnSf8msz/EYrFYLBaLxWKxWCwWi8XiOwW1GjVmrls2QgAAAABJRU5ErkJggg=="
 property var scope:({"groupId":"g1","groupName":"Synthetic group","senderId":"member1","senderName":"Synthetic sender"})
 property string media:JSON.stringify({version:1,groupId:"g1",memberCount:5,members:[{id:"member1",name:"Synthetic sender",avatarPng:png},{id:"member2",name:"Other"},{id:"member3",name:"Third"},{id:"member4",name:"Fourth"}]})
 Modules.Notifications{id:popup;screen:Quickshell.screens[0]}
 NotificationsHubW{id:hub;screen:Quickshell.screens[0];menuOpen:false}
 Process{id:sender;command:["/usr/bin/python3","tests/notifications/native_group_notification_sender.py",r.media];stdout:SplitParser{onRead:line=>console.info(line)}}
 FileView{id:seed;path:Quickshell.dataPath("notifications-history.json");atomicWrites:true;onSaved:if(r.phase==="seed"){console.info("GROUP_SEED_PASS");Qt.quit();}}
 Component.onCompleted:if(Quickshell.env("PA_GROUP_PRIVATE")!=="YES_SYNTHETIC_ONLY")Qt.exit(3)
 function fail(msg){console.error("GROUP_FAIL",msg);Qt.exit(1);}
 function all(item,name){if(!item)return [];let out=item.objectName===name?[item]:[];for(const child of item.children||[])out=out.concat(all(child,name));return out;}
 function first(item,name){return all(item,name).find(i=>i.visible);}
 function card(entry){return Object.assign({source:"Synthetic messenger",sourceId:"synthetic-messenger",category:"im.received",severity:"normal",title:"Native group title",message:"Synthetic message",context:{notificationScope:r.scope},groupMediaJson:r.media},entry);}
 function assertAvatar(parent,name){const a=r.first(parent,name);return a&&a.groupInfo?.id==="g1"&&a.members.length===4&&a.media.memberCount===5;}
 Timer {interval:250;repeat:true;running:true;onTriggered:{
    if(++r.ticks>95){r.fail("timeout "+r.phase+" / "+r.stage);return;}
    const s=NotificationsService;if(!s.historyReady||!s.policyReady)return;
    if(r.phase==="seed"&&r.stage===0){r.stage++;s.historyEnabled=false;const time=Date.now()-10000;seed.setText(JSON.stringify({version:1,maxHistoryEntries:300,notifications:[r.card({id:"group-old",state:"resolved",createdAt:time,updatedAt:time,resolvedAt:time+1}),r.card({id:"legacy-direct",state:"resolved",createdAt:time+2,updatedAt:time+2,resolvedAt:time+3,title:"Legacy original",context:{},groupMediaJson:""})]}));return;}
    if(r.phase!=="cold")return;
    if(r.stage===0){hub.menuOpen=true;r.stage++;return;}
    if(r.stage===1){const entries=r.all(hub.contentItem,"notificationHistoryEntry"),g=entries.find(e=>e.notificationId==="group-old"),d=entries.find(e=>e.notificationId==="legacy-direct");if(!g||!d)return;
       if(!r.assertAvatar(g,"hubGroupAvatar")||r.first(g,"notificationHubTitle")?.text!=="Synthetic group // Synthetic sender"||r.first(d,"hubGroupAvatar")||r.first(d,"notificationHubTitle")?.text!=="Legacy original")return;
       console.info("GROUP_COLD_PASS");hub.menuOpen=false;s.normalTimeoutMs=12000;sender.running=true;r.stage++;return;}
    if(r.stage===2){if(!popup.popupPointerReady||!r.assertAvatar(popup.contentItem,"popupGroupAvatar")||r.first(popup.contentItem,"notificationPopupTitle")?.text!=="Synthetic group // Synthetic sender")return;
       console.info("GROUP_LIVE_PASS");Qt.quit();}
 }}
}
