import QtQuick
import Quickshell
import qs.services.notifications
import "widgets/notifications"
ShellRoot {
    id: root
    NotificationsHubW {id: hub;screen: Quickshell.screens[0];menuOpen: false}
    property int stage: 0
    property int ticks: 0
    property int rounds: 0
    property int richSeen: 0
    property int widthChanges: 0
    property bool typed: false
    readonly property bool richFirst: Quickshell.env("PA_HUB_RETIRE_RICH_FIRST")==="1"
    readonly property bool baseline: Quickshell.env("PA_HUB_RETIRE_BASELINE")==="1"
    function find(i,n){if(!i)return null;if(i.objectName===n)return i;for(const c of i.children||[]){const v=find(c,n);if(v)return v;}return null;}
    function activeDeck(i){if(!i)return null;if(i.objectName==="hubSystemDeck"&&i.active&&i.item)return i;for(const c of i.children||[]){const v=activeDeck(c);if(v)return v;}return null;}
    function fail(msg){console.error("HUB_RETIRE_FAIL",stage,msg);Qt.callLater(()=>Qt.exit(1));}
    function row(i,legacy=false){
        const t=Date.now()-50000+i*100;
        return {id:"synthetic-retire-"+i,source:i%4===1?"CPU++":"Synthetic Hub",sourceId:i%4===1?"cpu-plus-system":"synthetic-hub",category:i%4===1?"internal":"im.received",severity:"normal",title:"Synthetic card "+i,message:("Synthetic body with wrap ").repeat(1+i%5),createdAt:t,updatedAt:t,eventRevision:1,
                metrics:legacy?[]:i%4===1?{cpuPercent:17.2,memoryPercent:36.5,swapPercent:0,rootStoragePercent:51}:{witness:i},
                context:legacy?[]:i%4===1?{eventType:"system-observation-report"}:{eventType:"fixture",nested:{label:"preserved"}}};
    }
    Timer {interval:220;repeat:true;running:true;onTriggered:{
        if(++root.ticks>210){root.fail("timeout");return;}
        const s=NotificationsService,v=root.find(hub.contentItem,"notificationHistoryViewport");
        if(!s.historyReady||!s.policyReady||!v)return;
        if(Quickshell.env("SOUL_SNAP_PHASE")==="read"){
            if(s.notifications.count!==33){root.fail("cold row count");return;}
            const e=s.historySnapshot(s.notifications.get(s.indexOfNotification(s.notifications,"synthetic-retire-3")));
            const legacy=s.historySnapshot(s.notifications.get(s.indexOfNotification(s.notifications,"synthetic-retire-0")));
            if(e.context.eventType!=="fixture-revision"||e.context.nested.label!=="preserved"||Array.isArray(legacy.metrics)||Array.isArray(legacy.context)){root.fail("cold typed readback");return;}
            console.info("HUB_RETIRE_COLD_PASS");Qt.quit();return;
        }
        if(stage===0){
            if(root.richFirst)s.pushConverted(root.row(1));
            s.pushConverted(root.row(0,true)); // legacy arrays must never define a List role
            for(let i=root.richFirst?2:1;i<33;i++)s.pushConverted(root.row(i));
            s.updateNotification("synthetic-retire-2",{metrics:[],context:[]});
            s.updateNotification("synthetic-retire-2",{metrics:{witness:2},context:{eventType:"fixture",nested:{label:"preserved"}}});
            const entry=s.notifications.get(s.indexOfNotification(s.notifications,"synthetic-retire-1"));
            const frozen=s.historySnapshot(entry);
            root.typed=frozen.metrics.cpuPercent===17.2&&frozen.context.eventType==="system-observation-report";
            console.info("HUB_RETIRE_ROLE_WITNESS",root.typed);
            hub.menuOpen=true;stage++;return;
        }
        if(hub.filterBuildInProgress||hub.pendingHistoryRows||v.count!==hub.filterVisibleTarget)return;
        if(stage===1){
            if(v.count!==33)return;
            if(!root.baseline&&(v.reuseItems||!root.typed)){root.fail("unsafe pool or role loss");return;}
            stage++;return;
        }
        if(stage===2){
            let index=(rounds%2===0)?Math.min(v.count-1,26):0;
            v.positionViewAtIndex(index,ListView.Beginning);
            v.forceLayout();
            stage++;return;
        }
        if(stage===3){
            // Actual report Loader exists only when the typed snapshot survives.
            if(root.activeDeck(v))root.richSeen++;
            if(hub.requestWindowWidth(rounds%2===0?"compact":"wide"))root.widthChanges++;
            const id="synthetic-retire-"+(rounds%31+1);
            s.updateNotification(id,{metrics:{witness:rounds},context:{eventType:"fixture-revision",nested:{label:"preserved"}},eventRevision:rounds+2});
            if(rounds%3===0){hub.menuOpen=false;stage=4;return;}
            stage=5;return;
        }
        if(stage===4){hub.menuOpen=true;stage++;return;}
        if(stage===5){
            if(++rounds<12){stage=2;return;}
            // Filter replacement and geometry change exercise delegate retirement.
            hub.searchQuery="Synthetic card 7";stage++;return;
        }
        if(stage===6){if(v.count!==1)return;hub.requestWindowWidth("compact");hub.searchQuery="";stage++;return;}
        if(stage===7){
            if(v.count!==33)return;
            if(!root.baseline){
                const restored=s.historySnapshot(s.notifications.get(s.indexOfNotification(s.notifications,"synthetic-retire-3")));
                if(!root.typed||root.richSeen===0||root.widthChanges<10||restored.context.eventType!=="fixture-revision"||restored.context.nested.label!=="preserved"||!Number.isInteger(restored.metrics.witness)||v.reuseItems){root.fail("structured values or retirement");return;}
            }
            s.saveHistory();stage++;return;
        }
        if(stage===8){
            if(s.historyStatus==="save-error"){root.fail("history persistence");return;}
            if(s.historyStatus!=="saved")return;
            console.info("HUB_RETIRE_NATIVE_PASS",rounds,"richSeen",root.richSeen,"widthChanges",root.widthChanges,"roleWitness",root.typed);
            Qt.quit();
        }
    }}
}
