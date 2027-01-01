import QtQuick
import Quickshell
import Quickshell.Io
import qs.services.notifications
import "AppSupportHealthPolicy.js" as Policy

// A single filtered journal subscription; no periodic host sampling while
// quiet. Matching events coalesce to one bounded read-only probe per 30s.
// During an incident, check clearance sparsely (at most ten checks without
// another timeout). Recovery review stays read-only here; the existing
// protected Kill gate alone admits the fixed manager operation.
Scope {
    id: producer
    property var state: Policy.initial(false)
    property bool started: false
    property bool watchLost: false
    property bool pendingProbe: false
    property bool reviewPending: false
    property bool probeInFlight: false
    property var latestObservation: null
    property bool outputDone: false
    property bool exitDone: false
    property bool exitOk: false
    property string output: ""
    property double lastProbeAt: 0
    property int clearanceChecks: 0
    readonly property string health: watchLost ? (state.incident?"STALE":"UNKNOWN") : state.health

    function start() {
        if(started||!NotificationsService.historyReady)return;
        started=true;
        // Rehydrate only the latest typed incident transition. A shell
        // restart must not duplicate an outstanding saved warning.
        const history=NotificationsService.notifications;
        for(let i=history.count-1;i>=0;i--){
            const row=history.get(i),c=row.context||{};
            if(row.sourceId!=="cpu-plus-app-support"||c.origin!=="apollo"
                    ||c.resourceId!=="gtk-file-picker")continue;
            if(["app-support-timeout","app-support-pending-cleared"].includes(c.eventType)){
                state=Policy.initial(c.eventType==="app-support-timeout",Number(c.servicePid||0),Number(c.serviceStartTicks||0));break;
            }
        }
        watch.running=true;
        requestProbe(false);
    }
    function requestProbe(fromTimeout) {
        if(!started||!NotificationsService.historyReady)return;
        if(fromTimeout)clearanceChecks=0;
        pendingProbe=true;
        pump();
    }
    function requestReview() {
        if(!started)start();
        if(!started||!NotificationsService.historyReady)return false;
        // An explicit notification navigation requests fresh evidence, not
        // execution. Repeated clicks are still coalesced to one probe/5s.
        reviewPending=true;pendingProbe=true;pump();return true;
    }
    function pump() {
        if(!pendingProbe||probeInFlight||probe.running||!NotificationsService.historyReady)return;
        const cooldown=reviewPending?5000:30000;
        const elapsed=Date.now()-lastProbeAt;
        if(lastProbeAt>0&&elapsed<cooldown){
            wake.interval=Math.max(1,cooldown-elapsed);wake.restart();return;
        }
        wake.stop();pendingProbe=false;reviewPending=false;lastProbeAt=Date.now();
        outputDone=false;exitDone=false;exitOk=false;output="";
        probeInFlight=true;
        probe.running=true;
    }
    function finishProbe() {
        if(!probeInFlight||!outputDone||!exitDone)return;
        const now=Date.now();
        const observation=exitOk?Policy.parse(output,now):null;
        output="";probeInFlight=false;
        latestObservation=observation||{state:"unavailable",observedAtMs:now};
        const result=Policy.transition(state,latestObservation);
        state=result.state;
        if(result.event&&NotificationsService.historyReady){
            const notice=Policy.notification(result.event,observation);
            if(notice)NotificationsService.pushRich(notice);
        }
        if(pendingProbe){
            // The process may still be in its exit callback; defer one turn.
            Qt.callLater(producer.pump);
        }else if(state.incident&&clearanceChecks<10){
            clearanceChecks++;
            wake.interval=60000;wake.restart();
        }else wake.stop();
    }

    Process {
        id:watch
        objectName:"appSupportJournalWatch"
        command:["/usr/bin/journalctl","--user","--user-unit=xdg-desktop-portal-gtk.service",
            "--boot=0","--since=now","--lines=0","--follow","--grep=Timeout was reached",
            "--case-sensitive=yes","--no-pager","--output=json",
            "--output-fields=__REALTIME_TIMESTAMP,_PID,_SYSTEMD_INVOCATION_ID"]
        stdout:SplitParser {
            onRead:function(raw){
                // Only a timestamp from the fixed filtered feed is a wake.
                // No journal message or identifier is retained in history.
                try{
                    const row=JSON.parse(raw),at=Number(row.__REALTIME_TIMESTAMP)/1000,now=Date.now();
                    if(Number.isFinite(at)&&at>0&&at<=now+1000&&now-at<=30000)
                        producer.requestProbe(true);
                }catch(_){}
            }
        }
        onExited:function(code,status){producer.watchLost=true}
    }
    Process {
        id:probe
        objectName:"appSupportEvidenceProbe"
        command:["/usr/bin/python3","-I","-B",Quickshell.shellPath("scripts/system/app_support_health_probe.py")]
        stdout:StdioCollector {onStreamFinished:{
            producer.output=text.length<=8192?text:"";
            producer.outputDone=true;producer.finishProbe();
        }}
        onExited:function(code,status){
            producer.exitOk=code===0&&status===0;
            producer.exitDone=true;producer.finishProbe();
        }
    }
    Timer {
        id:wake
        repeat:false
        onTriggered:producer.requestProbe(false)
    }
    Component.onCompleted:start()
    Connections {
        target:NotificationsService
        function onHistoryReadyChanged(){producer.start();}
    }
}
