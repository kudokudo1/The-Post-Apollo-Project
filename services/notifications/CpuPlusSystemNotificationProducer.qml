import QtQuick
import Quickshell
import qs.services.notifications
import "CpuPlusSystemReportPolicy.js" as SystemPolicy

// Read-only daily observation of existing CPU++ / AppControl system samples.
// Never starts sampling, terminates processes, or changes system settings.
Scope {
    id: producer
    required property var telemetry
    property string deliveredDay: ""
    property double lastObservedAtMs: 0
    readonly property bool automaticEnabled:NotificationsService.systemReportAuto
    readonly property bool policyAvailable:NotificationsService.historyReady&&NotificationsService.policyReady&&
        !["parse-error","load-error"].includes(NotificationsService.policyStatus)
    property bool observationFresh:false
    property var observedRecord:null
    readonly property bool manualAvailable:policyAvailable&&observationFresh&&!!telemetry&&!telemetry.errorText&&
        !!observedRecord
    property string manualStatus:""
    property double lastManualRequestMs:0

    function snapshot(nowMs) {
        if(!telemetry||telemetry.errorText||!Array.isArray(telemetry.systemRows)||
            lastObservedAtMs<=0||nowMs-lastObservedAtMs > 15000)return null;
        return observedRecord;
    }
    function manualReport(){
        if(!policyAvailable){manualStatus="POLICY UNAVAILABLE";return false;}
        const now=new Date(),data=snapshot(now.getTime());
        if(!data){manualStatus="DATA UNAVAILABLE";return false;}
        if(now.getTime()-lastManualRequestMs<1000){manualStatus="WAIT";return false;}
        lastManualRequestMs=now.getTime();
        const stored=publishRecord(data,NotificationsService.makeNotificationId(),SystemPolicy.localDayKey(now),"manual");
        manualStatus=stored?"STORED":"REFUSED BY POLICY";return stored;
    }

    function historyContains(id) {
        const rows = NotificationsService.notifications;
        for (let i = 0; i < rows.count; ++i) {
            if (String(rows.get(i).id || "") === id)
                return true;
        }
        return false;
    }

    function maybePublish() {
        if (!NotificationsService.historyReady || !policyAvailable || !automaticEnabled || !telemetry
                || telemetry.errorText
                || !Array.isArray(telemetry.systemRows))
            return;

        const now = new Date();
        // Do not label cached readings as live after a long idle interval.
        if (lastObservedAtMs <= 0
                || now.getTime() - lastObservedAtMs > 15000)
            return;

        const day = SystemPolicy.localDayKey(now);
        const id = "apollo-system-report-" + day;
        if (deliveredDay === day)
            return;
        if (historyContains(id)) {
            deliveredDay = day;
            return;
        }

        const record = snapshot(now.getTime());
        if (!record)
            return;

        publishRecord(record,id,day,"automatic");
        deliveredDay=day;
    }

    function publishRecord(record,id,day,trigger){
        NotificationsService.pushRich({
            "id": id,
            "source": "APOLLO CONSOLE",
            "sourceId": "cpu-plus-system",
            "category": "internal",
            "severity": "normal",
            "title": "APOLLO CONSOLE // SYSTEM REPORT",
            "message": SystemPolicy.summary(record),
            "tags": ["cpu-plus", "system", "observation", "report"],
            "metrics": {
                "cpuPercent": record.cpuPercent,
                "memoryPercent": record.memoryPercent,
                "swapPercent": record.swapPercent,
                "rootStoragePercent": record.rootStoragePercent,
                "gpuPercent": record.gpuPercent,
                "networkUp": record.networkUp,
                "networkDown": record.networkDown,
                "networkUnknown": record.networkUnknown
            },
            "context": {
                "eventType": "system-observation-report",
                "origin": "apollo",
                "domain": "system",
                "localDay": day,
                "trigger": trigger,
                "observedAtUtc": record.observedAtUtc,
                "sampling": "existing active monitoring only"
            }
        });
        return historyContains(id);
    }

    // UI expiry only: one shot per completed sample. Never acquires telemetry.
    Timer {
        id:freshnessExpiry;interval:15001;repeat:false
        onTriggered:{producer.observationFresh=false;producer.manualStatus="DATA UNAVAILABLE";}
    }

    Connections {
        target: producer.telemetry
        function onRefreshed() {
            if (producer.telemetry.errorText)
                return;
            producer.lastObservedAtMs = Date.now();
            producer.observedRecord=SystemPolicy.observation(producer.telemetry.systemRows,producer.lastObservedAtMs);
            producer.observationFresh=!!producer.observedRecord;freshnessExpiry.restart();
            if(producer.manualStatus==="DATA UNAVAILABLE")producer.manualStatus="";
            producer.maybePublish();
        }
    }

    Connections {
        target: NotificationsService
        function onHistoryReadyChanged() { producer.maybePublish(); }
        function onPolicyReadyChanged() { producer.maybePublish(); }
        function onSystemReportAutoChanged() { producer.maybePublish(); }
    }
}
