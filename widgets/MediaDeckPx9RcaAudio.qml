import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import "../services/media/AudioEndpointInventory.js" as Inventory

Item {
    id: owner
    visible: false
    required property var pairs
    required property string sourceSerial
    required property bool presented
    property bool pickerOpen: false
    property string outputSerial: ""
    property string outputName: ""
    property string armedSource: ""
    property string attempt: ""
    property string status: ""
    property bool ready: false
    property var sent: ({})
    property var confirmed: []
    property var admission: []
    readonly property var endpointNodes: pickerOpen ? Inventory.endpoints(Pipewire,PwNodeType.AudioSink) : []
    PwObjectTracker { objects: owner.endpointNodes }
    readonly property var outputs: Inventory.admittedOutputs(endpointNodes,admission)
    readonly property bool eligible: presented && !!Inventory.exactSerial(sourceSerial)
        && Object.keys(pairs).length>0
    readonly property string request: eligible && sourceSerial===armedSource && outputSerial
        ? JSON.stringify([sourceSerial, outputSerial]) : ""
    readonly property string helper: Quickshell.shellPath("scripts/audio/px9_rca_owner.py")
    readonly property string displayStatus: status || (confirmed.length
        ? "LIVE " + [confirmed.includes("left") ? "L" : "",confirmed.includes("right") ? "R" : ""].filter(Boolean).join("/")
        : ready ? "NO RCA SIGNAL" : outputSerial ? "CONNECTING" : "")

    function stop() {
        outputSerial="";
        outputName="";
        armedSource="";
        ready=false;
        confirmed=[];
    }
    onEligibleChanged: if (!eligible) {
        stop();
        pickerOpen=false;
        status="";
    }
    onSourceSerialChanged: if (armedSource!==sourceSerial) {
        stop();
        pickerOpen=false;
        status="";
    }
    function togglePicker() {
        if (pickerOpen) {pickerOpen=false;return;}
        if (!eligible || inventory.running) return;
        admission=[];
        pickerOpen=true;
        inventory.pin=sourceSerial;
        inventory.exec(["/usr/bin/python3","-B",helper,"--outputs"]);
    }
    function choose(row) {
        if (!pickerOpen || !eligible || inventory.pin!==sourceSerial
                || outputs.filter(x=>x.serial===row?.serial && x.name===row?.name).length!==1) return;
        pickerOpen=false;
        status="";
        armedSource=sourceSerial;
        outputName=row.name;
        outputSerial=row.serial;
        if (!worker.running) {attempt="";Qt.callLater(start);}
    }
    function start() {
        if (!request || attempt===request || worker.running) return;
        attempt=request;
        sent=({});
        confirmed=[];
        ready=false;
        const [source,output]=JSON.parse(request);
        worker.exec(["/usr/bin/python3","-B",helper,"--enable",
            "--source-serial",source,"--output-serial",output]);
    }
    function sync() {
        if (!ready || !worker.running || request!==attempt) return;
        const desired=pairs,next={};
        for (const [channel,old] of Object.entries(sent)) {
            if (desired[channel]?.cable!==old.cable)
                worker.write(JSON.stringify({action:"detach",channel,cable:old.cable})+"\n");
        }
        for (const [channel,row] of Object.entries(desired)) {
            next[channel]=row;
            if (sent[channel]?.cable!==row.cable)
                worker.write(JSON.stringify(Object.assign({action:"attach"},row))+"\n");
        }
        sent=next;
    }
    onPairsChanged: sync()
    onRequestChanged: {
        ready=false;
        confirmed=[];
        if (worker.running) worker.running=false;
        if (!request) attempt="";
        Qt.callLater(start);
    }
    Process {
        id: inventory
        property string pin: ""
        stdout: StdioCollector {id: listed}
        onExited: {
            if (!owner.pickerOpen || pin!==owner.sourceSerial) return;
            try {owner.admission=JSON.parse(listed.text).devices || [];}
            catch (_) {owner.admission=[];}
        }
    }
    Process {
        id: worker
        stdinEnabled: true
        stdout: SplitParser {
            onRead: line => {
                if (!owner.request || owner.attempt!==owner.request) return;
                let event;
                try {event=JSON.parse(line);}catch(_){return;}
                if (event.state==="failed") {
                    owner.status=String(event.reason || "RCA AUDIO UNAVAILABLE");
                    return;
                }
                if (event.state==="ready" || event.state==="connected") {
                    owner.confirmed=event.channels || [];
                    if (!owner.ready) {owner.ready=true;owner.sync();}
                }
            }
        }
        onExited: {
            owner.ready=false;
            owner.confirmed=[];
            if (owner.request && owner.request!==owner.attempt) Qt.callLater(owner.start);
            else if (owner.request && !owner.status) owner.status="RCA AUDIO STOPPED";
        }
    }
}
