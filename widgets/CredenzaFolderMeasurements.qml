import QtQuick
import Quickshell
import Quickshell.Io
import "CredenzaFileSizes.js" as Sizes

// One bounded measurement at a time. Visible folders may be queued only by
// the open explorer; deliberate selected-folder measurement takes priority.
Scope {
    id: meter
    property string context: ""
    property string filter: ""
    property string selection: ""
    property var results: ({})
    property var countResults: ({})
    readonly property bool contentsActive: active && mode==="contents"
    readonly property bool manualActive: active && mode!=="contents"
    property var pendingManual: null
    property string notice: ""
    // Presentation-only state for deliberate allocated-size measurement.
    // Automatic immediate counts are a distinct operation; they must not
    // overwrite an already-settled manual progress receipt.
    property string manualPresentationPhase: "idle"
    property real manualPresentationProgress: -1
    property bool active: false
    property string mode: ""
    property int generation: 0
    property var queue: []
    property var job: null
    property var directory: null
    property int attempted: 0
    property int total: 0
    property int unknown: 0
    property int leftEntries: 0
    property real endAt: 0
    property int automaticStartEntries: 0
    property real automaticStartedAt: 0
    property int automaticStartMs: 0
    signal automaticSettled(string context,int entries,int milliseconds)
    readonly property bool ready: !!context && !active && !job && !probe.running

    function settleAutomatic() {
        if(mode!=="auto")return;
        const used=Math.min(automaticStartEntries,Math.max(0,automaticStartEntries-leftEntries)+(job?.entries||0));
        const elapsed=Math.max(1,Math.min(automaticStartMs,Math.ceil(Date.now()-automaticStartedAt)));
        mode="";
        automaticSettled(directory?.context||"",used,elapsed);
    }
    function abandon(message="") {
        if(manualPresentationPhase==="running")
            manualPresentationPhase=message ? "cancelled" : "idle";
        if(mode==="auto")settleAutomatic();
        generation++;
        active=false;
        queue=[];
        wallLimit.stop();
        notice=message;
        if (probe.running) probe.running=false;
        else job=null;
    }
    onContextChanged: {pendingManual=null;abandon();results=({});countResults=({});manualPresentationPhase="idle";manualPresentationProgress=-1;}
    onFilterChanged: {pendingManual=null;if (active) abandon(contentsActive?notice:"MEASUREMENT CANCELED / FILTER CHANGED");}
    onSelectionChanged: {
        if(pendingManual&&!pendingManual.batch)pendingManual=null;
        if (active && (mode==="selected" || mode==="auto")) abandon("MEASUREMENT CANCELED / SELECTION CHANGED");
    }
    onReadyChanged: if(ready && pendingManual) Qt.callLater(meter.drainPendingManual)
    function drainPendingManual() {
        if(!ready||!pendingManual)return;
        const request=pendingManual;
        pendingManual=null;
        if(request.context===context)start(request.rows,request.parent,request.identity,request.batch,null,!request.batch);
    }
    function requestManual(rows,parent,parentIdentity,batch) {
        if(ready)return start(rows,parent,parentIdentity,batch,null,!batch);
        if(!contentsActive||!Sizes.ids(parentIdentity))return false;
        pendingManual={rows:rows.slice(),parent,identity:parentIdentity.slice(),batch,context};
        abandon(notice);
        return true;
    }
    function startContents(rows,parent,parentIdentity) {
        if(pendingManual)return false;
        return start(rows,parent,parentIdentity,true,null,false,true);
    }

    function start(rows,parent,parentIdentity,batch,automatic=null,deep=false,immediate=false) {
        if (!ready || !Sizes.ids(parentIdentity)) return false;
        let candidates=rows.map(row=>Sizes.destination(row,parent)).filter(item=>!!item);
        if (!candidates.length) return false;
        if (batch && !immediate) {
            // Repeated deliberate presses continue with untouched folders
            // instead of measuring the same capped first page each time.
            const untouched=candidates.filter(item=>!results[Sizes.key(item)]);
            if (untouched.length) candidates=untouched;
        }
        generation++;
        directory={parent,identity:parentIdentity.slice(),context};
        mode=immediate ? "contents" : automatic ? "auto" : batch ? "batch" : "selected";
        queue=candidates.slice(0,immediate ? Sizes.maxCountFolders : batch ? Sizes.maxFolders : 1);
        total=immediate ? queue.length : candidates.length;
        attempted=0; unknown=0;
        if(!immediate && !automatic) {
            manualPresentationProgress=0;
            manualPresentationPhase="running";
        } else if(automatic) {
            manualPresentationPhase="idle";
            manualPresentationProgress=-1;
        }
        leftEntries=immediate ? Sizes.maxCountBatchEntries : automatic ? Math.min(Sizes.maxBatchEntries,automatic.entries) : deep&&!batch ? 20000 : Sizes.maxBatchEntries;
        const duration=immediate ? Sizes.maxCountBatchMs : automatic ? Math.min(Sizes.maxBatchMs,automatic.ms) : Sizes.maxBatchMs;
        if(automatic){automaticStartEntries=leftEntries;automaticStartedAt=Date.now();automaticStartMs=duration;}
        endAt=Date.now()+duration;
        active=true;
        if(!immediate)notice="MEASURING 0 / "+total;
        wallLimit.interval=duration;
        wallLimit.restart();
        runNext();
        return true;
    }
    function finish(limited) {
        if(mode==="auto")settleAutomatic();
        wallLimit.stop();
        active=false;
        queue=[];
        const readyCount=attempted-unknown;
        if(mode==="batch" || mode==="selected")
            manualPresentationPhase=(!limited && attempted===total && unknown===0) ? "success" : "failure";
        if(mode!=="contents")notice=readyCount+" MEASURED"+(attempted<total || unknown
            ? " / "+(total-readyCount)+" NOT FULLY MEASURED" : "")
            +(limited ? " / LIMIT REACHED" : "");
    }
    function runNext() {
        if (!active || job || probe.running || directory?.context!==context) return;
        const remaining=endAt-Date.now();
        if (!queue.length || leftEntries<=0 || remaining<=0) {
            finish(attempted<total || leftEntries<=0 || remaining<=0);
            return;
        }
        const item=queue[0];
        queue=queue.slice(1);
        const immediate=mode==="contents";
        const entries=Math.min(immediate ? Sizes.maxCountFolderEntries : mode==="selected" ? leftEntries : Sizes.maxFolderEntries,leftEntries);
        job={item,generation,entries,immediate};
        const command=immediate ? ["/usr/bin/nice","-n","10","/usr/bin/python3","-B",Quickshell.shellPath("scripts/credenza_folder_contents.py")]
            : ["/usr/bin/python3","-B",Quickshell.shellPath("scripts/credenza_folder_size.py")];
        probe.exec(command.concat(["--parent="+directory.parent,"--parent-dev="+directory.identity[0],"--parent-ino="+directory.identity[1],
            "--name="+item.name,"--dev="+item.identity[0],"--ino="+item.identity[1],"--ctime-ns="+item.revision,
            "--max-entries="+entries,"--max-ms="+Math.max(1,Math.min(immediate?Sizes.maxCountFolderMs:Sizes.maxFolderMs,remaining))]));
    }
    Timer {
        id:wallLimit
        interval:Sizes.maxBatchMs
        onTriggered: {
            if (!meter.active) return;
            // The running immediate row has an honest unavailable outcome;
            // queued but unstarted rows stay eligible in the next visible batch.
            if(meter.contentsActive&&meter.job)
                meter.countResults=Sizes.rememberCount(meter.countResults,Sizes.key(meter.job.item),{state:"error"});
            meter.generation++;
            meter.finish(true);
            if (probe.running) probe.running=false;
            else meter.job=null;
        }
    }
    function complete(exact,output) {
        if(!exact||job!==exact)return;
        job=null;
        if (!active || exact.generation!==generation || directory.context!==context) return;
        let result=null;
        try {
            const packet=JSON.parse(output);
            result=exact.immediate?Sizes.counted(packet,exact.item,exact.entries):Sizes.measured(packet,exact.item,exact.entries);
        } catch (_) {}
        leftEntries-=result ? result.entries : exact.entries;
        const k=Sizes.key(exact.item);
        if(exact.immediate)countResults=Sizes.rememberCount(countResults,k,result??{state:"error"});
        else results=Object.assign({},results,{[k]:result??{state:"error"}});
        attempted++;
        if(result?.state!=="ready")unknown++;
        // A failed item is attempted, not successfully measured. Keep the
        // count in the text while the tail records confirmed measurements.
        if(manualPresentationPhase==="running" && (mode==="batch" || mode==="selected"))
            manualPresentationProgress=total>0 ? (attempted-unknown)/total : -1;
        if(!exact.immediate)notice="MEASURING "+attempted+" / "+total;
        Qt.callLater(meter.runNext);
    }
    Process {
        id:probe
        stdout:StdioCollector {id:readback}
        onExited: {
            const exact=meter.job;
            // Collect the complete stdout after process retirement; keep the
            // job occupied until this receipt is settled.
            Qt.callLater(()=>meter.complete(exact,readback.text));
        }
    }
}
