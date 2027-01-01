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
    property string notice: ""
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
        if(mode==="auto")settleAutomatic();
        generation++;
        active=false;
        queue=[];
        wallLimit.stop();
        notice=message;
        if (probe.running) probe.running=false;
        else job=null;
    }
    onContextChanged: {abandon();results=({});}
    onFilterChanged: if (active) abandon("MEASUREMENT CANCELED / FILTER CHANGED")
    onSelectionChanged: if (active && (mode==="selected" || mode==="auto")) abandon("MEASUREMENT CANCELED / SELECTION CHANGED")

    function start(rows,parent,parentIdentity,batch,automatic=null,deep=false) {
        if (!ready || !Sizes.ids(parentIdentity)) return false;
        let candidates=rows.map(row=>Sizes.destination(row,parent)).filter(item=>!!item);
        if (!candidates.length) return false;
        if (batch) {
            // Repeated deliberate presses continue with untouched folders
            // instead of measuring the same capped first page each time.
            const untouched=candidates.filter(item=>!results[Sizes.key(item)]);
            if (untouched.length) candidates=untouched;
        }
        generation++;
        directory={parent,identity:parentIdentity.slice(),context};
        mode=automatic ? "auto" : batch ? "batch" : "selected";
        queue=candidates.slice(0,batch ? Sizes.maxFolders : 1);
        total=candidates.length;
        attempted=0; unknown=0;
        leftEntries=automatic ? Math.min(Sizes.maxBatchEntries,automatic.entries) : deep&&!batch ? 20000 : Sizes.maxBatchEntries;
        const duration=automatic ? Math.min(Sizes.maxBatchMs,automatic.ms) : Sizes.maxBatchMs;
        if(automatic){automaticStartEntries=leftEntries;automaticStartedAt=Date.now();automaticStartMs=duration;}
        endAt=Date.now()+duration;
        active=true;
        notice="MEASURING 0 / "+total;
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
        notice=readyCount+" MEASURED"+(attempted<total || unknown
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
        const entries=Math.min(mode==="selected" ? leftEntries : Sizes.maxFolderEntries,leftEntries);
        job={item,generation,entries};
        probe.exec(["/usr/bin/python3","-B",Quickshell.shellPath("scripts/credenza_folder_size.py"),
            "--parent="+directory.parent,"--parent-dev="+directory.identity[0],"--parent-ino="+directory.identity[1],
            "--name="+item.name,"--dev="+item.identity[0],"--ino="+item.identity[1],"--ctime-ns="+item.revision,
            "--max-entries="+entries,"--max-ms="+Math.max(1,Math.min(Sizes.maxFolderMs,remaining))]);
    }
    Timer {
        id:wallLimit
        interval:Sizes.maxBatchMs
        onTriggered: {
            if (!meter.active) return;
            meter.generation++;
            meter.finish(true);
            if (probe.running) probe.running=false;
            else meter.job=null;
        }
    }
    Process {
        id:probe
        stdout:StdioCollector {id:readback}
        onExited: {
            const exact=meter.job;
            meter.job=null;
            if (!exact || !meter.active || exact.generation!==meter.generation
                    || meter.directory.context!==meter.context) return;
            let result=null;
            try { result=Sizes.measured(JSON.parse(readback.text),exact.item,exact.entries); } catch (_) {}
            // A failed/malformed worker does not get to refund its entry budget.
            meter.leftEntries-=result ? result.entries : exact.entries;
            const k=Sizes.key(exact.item);
            meter.results=Object.assign({},meter.results,{[k]:result ?? {state:"error"}});
            meter.attempted++;
            if (result?.state!=="ready") meter.unknown++;
            meter.notice="MEASURING "+meter.attempted+" / "+meter.total;
            Qt.callLater(meter.runNext);
        }
    }
}
