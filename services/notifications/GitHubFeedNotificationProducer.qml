import QtQuick
import Quickshell
import Quickshell.Io
import qs.services.notifications

// Explicit opt-in on the existing Notification policy owner. One bounded
// single-shot request, no process/timer activity while disabled.
Scope {
    id: root
    readonly property bool admitted: NotificationsService.githubFeedEnabled
        && NotificationsService.historyReady && NotificationsService.policyReady
        && !["parse-error","load-error"].includes(NotificationsService.policyStatus)
    property string manualStatus: "FEED OFF // GH CLI"
    readonly property bool manualAvailable: admitted && !requestPending && !reader.running && Date.now()>=NotificationsService.githubFeedReceipt.nextAt
    property bool requestPending:false
    property bool stdoutSeen:false
    property bool exitSeen:false
    property int exitCode:-1
    property int generation: 0
    property int runningGeneration: -1
    property string output: ""
    function schedule(){
        cadence.stop()
        if(!admitted||reader.running||requestPending)return
        cadence.interval=Math.max(1,Math.min(3600000,NotificationsService.githubFeedReceipt.nextAt-Date.now()))
        cadence.start()
    }
    function manualReport(){
        if(!admitted||reader.running||requestPending||Date.now()<NotificationsService.githubFeedReceipt.nextAt)return false
        cadence.stop()
        runningGeneration=++generation;output="";stdoutSeen=false;exitSeen=false;exitCode=-1;requestPending=true;manualStatus="CHECKING GH"
        const r=NotificationsService.githubFeedReceipt
        reader.command=["python3",Quickshell.shellPath("services/notifications/github_notification_feed.py"),r.account,r.modified]
        NotificationsService.reserveGitHubFeedPoll()
        reader.running=true
        return true
    }
    onAdmittedChanged:{
        if(admitted){manualStatus="WAITING // GH CLI";schedule()}
        else {generation++;cadence.stop();requestPending=false;reader.running=false;manualStatus="FEED OFF // GH CLI"}
    }
    Component.onCompleted:schedule()
    Timer{id:cadence;repeat:false;onTriggered:{if(!root.manualReport())root.schedule()}}
    function finish(){
        if(!stdoutSeen||!exitSeen)return
        const current=requestPending&&runningGeneration===generation&&admitted
        requestPending=false
        if(!current){output="";schedule();return}
        let result=null
        try{if(exitCode===0&&output.length<=131072)result=JSON.parse(output)}catch(e){}
        if(!result||!NotificationsService.acceptGitHubFeed(result)) {
            NotificationsService.acceptGitHubFeed({status:"UNAVAILABLE",seconds:300})
            manualStatus="UNAVAILABLE // RETRY"
        }else{
            manualStatus=String(result.status==="READY"?"READY // "+result.items.length+" ISSUE/PR"+(result.limited?" // LATEST 50":"")+(result.unsupported?" // "+result.unsupported+" SKIPPED":""):result.status)
        }
        output="";schedule()
    }
    Process{
        id:reader
        running:false
        stdout:StdioCollector{onStreamFinished:{root.output=text;root.stdoutSeen=true;root.finish()}}
        onExited:(code,status)=>{root.exitCode=code;root.exitSeen=true;root.finish()}
        onRunningChanged:if(!running&&!root.requestPending&&root.admitted)root.schedule()
    }
}
