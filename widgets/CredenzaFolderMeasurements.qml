import QtQuick
import Quickshell
import Quickshell.Io
import "CredenzaFileSizes.js" as Sizes

// One explicit user operation at a time. No listing or selection can start it.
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
    readonly property bool ready: !!context && !active && !job && !probe.running

    function abandon(message="") {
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
    onSelectionChanged: if (active && mode==="selected") abandon("MEASUREMENT CANCELED / SELECTION CHANGED")

    function start(rows,parent,parentIdentity,batch) {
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
        mode=batch ? "batch" : "selected";
        queue=candidates.slice(0,batch ? Sizes.maxFolders : 1);
        total=candidates.length;
        attempted=0; unknown=0;
        leftEntries=Sizes.maxBatchEntries;
        endAt=Date.now()+Sizes.maxBatchMs;
        active=true;
        notice="MEASURING 0 / "+total;
        wallLimit.restart();
        runNext();
        return true;
    }
    function finish(limited) {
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
        const entries=Math.min(Sizes.maxFolderEntries,leftEntries);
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
