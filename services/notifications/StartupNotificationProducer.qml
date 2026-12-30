import QtQuick
import Quickshell
import Quickshell.Io
import "StartupNotificationPolicy.js" as Policy

// No readiness dependency: this passive intake only starts after both real
// notification stores are ready. Ordinary shell runs one scan. An explicitly
// measured launch waits for its generation, with bounded retry (watchdog only;
// popup lifetime is entirely owned by NotificationsService).
Scope{
    id: producer
    property var service: NotificationsService
    readonly property string script: Quickshell.shellPath("scripts/startup_notification_receipts.py")
    readonly property string launchGeneration: String(Quickshell.env("POST_APOLLO_STARTUP_GENERATION")||"")
    readonly property string historyPath: Quickshell.dataPath("notifications-history.json")
    property bool scanned:false
    property bool launchFound:false
    property int scans:0
    property int attempts:0
    property var pending:[]
    property string operation:""
    property string currentGeneration:""
    readonly property bool storesReady:service.historyReady&&service.policyReady
        && !["load-error","parse-error"].includes(service.historyStatus)
        && !["load-error","parse-error"].includes(service.policyStatus)
    function ingest(rows){
        if(!Array.isArray(rows))return;
        const queue=[];
        for(const r of rows.slice(0,32)){
            const item=Policy.payload(r);if(!item)continue;
            if(r.generation===launchGeneration)launchFound=true;
            const existed=service.indexOfNotification(service.notifications,item.id)>=0;
            const blocked=service.shouldBlockNotification(item);
            if(!existed&&!blocked){
                service.pushRich(item);
                // Bootstrap close means history only, even on later arrival.
                // Old recovered receipts never replay stale popups.
                if(r.popupSuppressed||Date.now()-r.completedAt>service.timeoutFor(item))
                    service.dismissPopup(item.id);
            }
            if(blocked||!service.historyEnabled||service.indexOfNotification(service.notifications,item.id)>=0)
                queue.push({generation:r.generation,discard:blocked||!service.historyEnabled});
        }
        pending=queue;attempts=0;
    }
    function pump(){
        if(!storesReady||worker.running)return;
        if(pending.length){
            if(attempts>=12)return;
            const q=pending[0];currentGeneration=q.generation;
            operation=q.discard?"discard":"ack";
            worker.command=["/usr/bin/python3",script,operation,q.generation].concat(q.discard?[]:[historyPath]);worker.running=true;return;
        }
        if(!scanned||Policy.validGeneration(launchGeneration)&&!launchFound&&scans<610){
            operation="scan";scanned=true;scans++;
            worker.command=["/usr/bin/python3",script,"scan"];worker.running=true;
        }
    }
    Process{
        id:worker
        stdout:StdioCollector{id:output}
        onExited:(code,status)=>{
            if(producer.operation==="scan"&&code===0&&status===0){
                try{producer.ingest(JSON.parse(output.text));}catch(e){console.warn("Startup receipt response refused");}
            }else if(producer.operation==="ack"||producer.operation==="discard"){
                if(code===0&&status===0){producer.pending=producer.pending.slice(1);producer.attempts=0;}
                else producer.attempts++;
            }
            // Timer owns bounded retry, no recursive process/startup dependency.
        }
    }
    Timer{interval:1000;repeat:true;running:producer.storesReady&&(producer.pending.length>0?producer.attempts<12:!producer.scanned||Policy.validGeneration(producer.launchGeneration)&&!producer.launchFound&&producer.scans<610);onTriggered:producer.pump()}
    Component.onCompleted:Qt.callLater(producer.pump)
}
