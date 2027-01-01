import QtQuick
import Quickshell
import qs.services.notifications
import "widgets/notifications"
import "services/notifications/NotificationHistoryProjection.js" as P
ShellRoot {
 id:r
 NotificationsHubW{id:hub;screen:Quickshell.screens[0];menuOpen:false}
 property int phase:0;property int ticks:0;property int waitUntil:0;property int serial:0
 property var anchor:null;property string nextId:"";property var sameDelegate:null
 Component.onCompleted:if(Quickshell.env("PA_HUB_SCROLL_PRIVATE")!=="YES_SYNTHETIC_ONLY")Qt.exit(3)
 function find(item,name){if(!item)return null;if(item.objectName===name)return item;for(const c of item.children||[]){const x=find(c,name);if(x)return x;}return null;}
 function fail(msg){console.error("FINANCE_PHYSICAL_FAIL",msg);Qt.exit(1);}
 function record(i){const t=Date.now()-50000+i*100;return {id:"scroll-fixture-"+i,source:"Synthetic Hub",sourceId:"synthetic-hub",category:"im.received",title:"Card "+i,message:("Different notification body and wrapping words ").repeat(1+i%7),createdAt:t,updatedAt:t,eventRevision:1};}
 function wheel(view){const q=view.mapToItem(hub.contentItem,view.width/2,view.height/2);console.info("FINANCE_POINTER_READY "+JSON.stringify({serial:++serial,kind:"wheel",x:Math.round(1920-hub.implicitWidth-hub.margins.right+q.x),y:Math.round(hub.margins.top+q.y),delta:120,steps:3}));r.waitUntil=ticks+6;}
 function stable(view){const a=P.capture(view,view.model);return a.id===r.anchor.id&&Math.abs(a.offset-r.anchor.offset)<=2;}
 function ready(view){return !hub.filterBuildInProgress&&!hub.pendingHistoryRows&&view.count===hub.filterVisibleTarget;}
 Timer{interval:250;repeat:true;running:true;onTriggered:{
    if(++r.ticks>140){r.fail("timeout phase "+r.phase);return;}
    if(r.ticks<r.waitUntil)return;
    const s=NotificationsService,v=r.find(hub.contentItem,"notificationHistoryViewport");if(!s.historyReady||!s.policyReady||!v)return;
    if(r.phase===0){s.pushConverted(r.record(0));hub.menuOpen=true;r.phase=10;return;}
    if(r.phase===10){if(!ready(v)||v.count!==1)return;s.pushConverted(r.record(1));r.phase=11;r.waitUntil=r.ticks+4;return;}
    if(r.phase===11){if(!ready(v)||hub.filteredRows.length!==2)return;if(v.count!==2||v.model.get(0).notificationId!=="scroll-fixture-1"||v.model.get(1).notificationId!=="scroll-fixture-0"||Math.abs(v.contentY-v.originY)>1){r.fail("partially filled first page did not admit new card: scanned="+hub.filteredRows.length+" rendered="+v.count);return;}console.info("HUB_INITIAL_PAGE_GROWTH_PASS");for(let i=2;i<32;i++)s.pushConverted(r.record(i));r.phase=1;return;}
    if(r.phase===1){if(!ready(v)||v.count!==32)return;r.wheel(v);r.phase++;return;}
    if(r.phase===2){r.anchor=P.capture(v,v.model);console.info("SCROLL_STATE",v.contentY,v.originY,v.contentHeight,v.height,JSON.stringify(r.anchor));if(r.anchor.top||!r.anchor.id){r.fail("physical wheel did not move");return;}r.sameDelegate=v.itemAtIndex(r.anchor.index);hub.rebuildFilteredNotifications();r.phase++;r.waitUntil=r.ticks+5;return;}
    if(!ready(v))return;
    if(r.phase===3){if(!r.stable(v)||v.itemAtIndex(P.capture(v,v.model).index)!==r.sameDelegate){r.fail("no-op refresh reset viewport/delegate");return;}s.updateNotification("scroll-fixture-31",{message:"Updated same event ".repeat(35),eventRevision:2});r.phase++;r.waitUntil=r.ticks+4;return;}
    if(r.phase===4){if(!r.stable(v)){r.fail("same-ID revision changed anchor "+JSON.stringify(P.capture(v,v.model)));return;}const n=r.record(99);n.createdAt=Date.now()+2000;n.updatedAt=n.createdAt;s.pushConverted(n);r.phase++;r.waitUntil=r.ticks+4;return;}
    if(r.phase===5){if(!r.stable(v)){r.fail("new arrival changed anchor");return;}const a=P.capture(v,v.model),row=v.model.get(a.index);r.nextId=v.model.get(a.index+1).notificationId;
        const revision=Number(row.eventRevision);if(row.notificationId!==a.id||!Number.isSafeInteger(revision)||revision<1){r.fail("exact anchor deletion revision unavailable");return;}
        if(hub.dismissNotification(a.id,revision+1)){r.fail("stale anchor deletion revision admitted");return;}
        if(!hub.dismissNotification(a.id,revision)){r.fail("exact anchor deletion refused");return;}
        r.phase++;r.waitUntil=r.ticks+4;return;}
    if(r.phase===6){const a=P.capture(v,v.model);if(a.id!==r.nextId||Math.abs(a.offset-r.anchor.offset)>2){r.fail("deleted anchor failed nearest neighbor "+JSON.stringify(a));return;}r.wheel(v);r.phase++;return;}
    if(r.phase===7){r.anchor=P.capture(v,v.model);if(r.anchor.id===r.nextId){r.fail("manual pointer failed after reconciliation");return;}hub.rebuildFilteredNotifications();r.phase++;r.waitUntil=r.ticks+5;return;}
    if(r.phase===8){if(!r.stable(v)){r.fail("manual scroll lost on next scan");return;}hub.searchQuery="Card 99";r.phase++;r.waitUntil=r.ticks+4;return;}
    if(r.phase===9){if(v.count!==1||Math.abs(v.contentY-v.originY)>1){r.fail("intentional search did not reset");return;}console.info("FINANCE_PHYSICAL_NATIVE_PASS actual Hub wheel, no-op delegate identity, same ID revision, arrival, delete neighbor, manual scroll and explicit search");Qt.quit();}
 }}
}
