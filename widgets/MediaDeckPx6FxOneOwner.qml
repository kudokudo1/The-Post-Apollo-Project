import QtQuick
import Quickshell
import Quickshell.Io

// Exact speaker-owner state. A screen may disappear without ending the effect;
// command worker is only alive for a burst of explicit edits, not audio DSP.
Item {
    id: fx
    visible: false
    property string epoch: ""
    property bool observing: false
    readonly property string runtime: Quickshell.env("XDG_RUNTIME_DIR")
    readonly property bool privateFixture: Quickshell.env("PA_PATCHBAY_PRIVATE")==="1"
        && /^\/var\/tmp\/pa-patchbay\.[a-zA-Z0-9]+$/.test(runtime)
        && Quickshell.env("PIPEWIRE_RUNTIME_DIR")===runtime
    readonly property var trackKeys: ({recorder:"rec",library:"lib",radio:"rad",weather:"wx",empress:"emp",system:"sys",patch:"patch"})
    readonly property var presets: ["DRONE","LIGHT","SMALL","MEDIUM","LARGE"]
    property var snapshot: null
    readonly property bool available: !!snapshot && snapshot.epoch===epoch
    readonly property bool enabled: available && snapshot.enabled===true
    readonly property bool active: available && snapshot.active===true
    readonly property string preset: available ? snapshot.preset : "MEDIUM"
    readonly property real returnLevel: available ? snapshot.return : 0.5
    readonly property string error: available ? snapshot.error : "FX I OWNER UNAVAILABLE"
    readonly property var sends: available ? snapshot.sends : ({})
    function sendLevel(track) { return sends[trackKeys[track]??track]??0; }
    readonly property var insertState: available && validInsert(snapshot.insert) ? snapshot.insert : null
    readonly property bool insertAvailable: insertState?.available===true
    readonly property var insertTargets: insertAvailable?insertState.targets:[]
    readonly property var insertModes: insertAvailable?insertState.modes:[]
    function validInsertSettings(settings){
        if(!settings || Object.keys(settings).length!==4)return false;
        return ["cutoff","resonance","distortion","tremolo"].every(key=>
            Number.isInteger(settings[key])&&settings[key]>=0&&settings[key]<=(key==="distortion"?3:99));
    }
    function validInsert(value){
        const targets=["main",...Object.values(trackKeys)],modes=["filter","distortion","tremolo"];
        return !!value && typeof value.available==="boolean" && typeof value.enabled==="boolean"
            && typeof value.active==="boolean" && (!value.active || value.enabled&&value.available)
            && Array.isArray(value.targets) && Array.isArray(value.modes)
            && value.targets.every(t=>targets.includes(t)) && value.modes.every(m=>modes.includes(m))
            && targets.includes(value.target) && modes.includes(value.mode)
            && (!value.available || value.targets.includes(value.target)&&value.modes.includes(value.mode))
            && validInsertSettings(value.settings) && typeof value.error==="string";
    }
    function insertRequestValid(value){
        return insertAvailable && !!value && Object.keys(value).length===4
            && insertTargets.includes(value.target) && insertModes.includes(value.mode)
            && typeof value.enabled==="boolean" && validInsertSettings(value.settings);
    }
    readonly property var trackState: available && validTrackState(snapshot.tracks)?snapshot.tracks:null
    readonly property bool tracksAvailable: trackState?.available===true
    readonly property var trackChannels: tracksAvailable?Object.keys(trackKeys).filter(k=>trackState.targets.includes(trackKeys[k])):[]
    function validTrackSettings(settings){
        if(!settings||Object.keys(settings).length!==6)return false;
        return ["gain","pan","filter","low","mid","high"].every(key=>{
            const value=settings[key],lo=key==="pan"?0:key==="filter"?-21:-18,hi=key==="pan"?100:key==="filter"?21:18;
            return Number.isInteger(value)&&value>=lo&&value<=hi;
        });
    }
    function validTrackState(value){
        const targets=Object.values(trackKeys).filter(k=>k!=="patch");
        return !!value&&typeof value.available==="boolean"&&Array.isArray(value.targets)
            && value.targets.every(t=>targets.includes(t))&&new Set(value.targets).size===value.targets.length
            && !!value.settings&&Object.keys(value.settings).length===value.targets.length
            && value.targets.every(t=>validTrackSettings(value.settings[t]))
            && typeof value.error==="string"&&(!value.available||value.targets.length>0);
    }
    function trackReadback(track){return tracksAvailable?trackState.settings[trackKeys[track]??track]??null:null;}
    function trackIntent(track){const actual=trackReadback(track);return actual?requestedValue("track",track,actual):null;}
    function requestTrackParameter(track,key,value){
        const prior=trackIntent(track);
        if(!prior||!["gain","pan","filter","low","mid","high"].includes(key))return false;
        return request("track",Object.assign({},prior,{[key]:value}),track);
    }
    readonly property var trackEqReadbacks: {
        const result={};
        for(const channel of trackChannels){const settings=trackReadback(channel);for(const band of ["low","mid","high"])result[channel+"/"+band]=settings[band];}
        return result;
    }
    readonly property var trackEqIntents: {
        const result={};
        for(const channel of trackChannels){const settings=trackIntent(channel);for(const band of ["low","mid","high"])result[channel+"/"+band]=settings[band];}
        return result;
    }
    function bypassInsert(){
        if(!insertAvailable)return false;
        const prior=requestedValue("insert","",insertState);
        return request("insert",{target:prior.target,mode:prior.mode,settings:prior.settings,enabled:false});
    }
    function valid(data) {
        return data?.ok===true && data.epoch===epoch && /^[a-f0-9]{32}$/.test(epoch)
            && typeof data.enabled==="boolean" && typeof data.active==="boolean"
            && (!data.active || data.enabled) && presets.includes(data.preset)
            && normalized(data.return) && typeof data.error==="string"
            && Object.values(trackKeys).every(key=>normalized(data.sends?.[key]));
    }
    function normalized(value) {return typeof value==="number" && Number.isFinite(value) && value>=0 && value<=1;}
    function accept(data) { if(valid(data)) {snapshot=data;return true;} return false; }
    FileView {
        id: stateFile
        path: /^[a-f0-9]{32}$/.test(fx.epoch) ? (fx.privateFixture ? fx.runtime+"/fx1-state.json"
            : /^\/run\/user\/[1-9][0-9]*$/.test(fx.runtime) ? fx.runtime+"/post-apollo-px6/fx1-state.json" : "") : ""
        watchChanges: path!==""
        onFileChanged: reload()
        onLoaded: {try {if(!fx.accept(JSON.parse(text())))fx.snapshot=null;}catch(_){fx.snapshot=null;}}
        onLoadFailed: fx.snapshot=null
    }
    Timer { interval:1000;repeat:true;running:fx.observing && !fx.available && stateFile.path!=="";onTriggered:stateFile.reload() }
    property var pending: ({})
    property var inFlight: null
    property bool started: false
    property bool stopping: false
    // Relative physical detents use the current queued intent when one
    // exists. Only the confirmed snapshot is displayed as audio readback.
    function requestedValue(op,track,fallback) {
        const key=op==="send"||op==="track" ? trackKeys[track]??track : "";
        const queued=pending[op+":"+key];
        if(queued?.epoch===epoch)return queued.value;
        if(inFlight?.epoch===epoch && inFlight.op===op && ((op!=="send"&&op!=="track") || inFlight.track===key))return inFlight.value;
        return fallback;
    }
    function request(op, value, track="") {
        if(!available)return false;
        const key=op==="send"||op==="track" ? trackKeys[track]??track : "";
        if(op==="enabled" ? typeof value!=="boolean" : op==="preset" ? !presets.includes(value)
            : op==="return" ? !normalized(value) : op==="send" ? !Object.values(trackKeys).includes(key)||!normalized(value)
            : op==="insert" ? !insertRequestValid(value) : op==="track" ? !trackReadback(key)||!validTrackSettings(value) : true)return false;
        const intent=op==="send"||op==="track" ? {epoch,op,track:key,value} : {epoch,op,value};
        pending=Object.assign({},pending,{[op+":"+key]:intent});
        idleWorker.stop();
        if(!worker.running && !stopping)startWorker();
        else dispatch();
        return true;
    }
    function startWorker() {
        started=false;
        worker.exec(["/usr/bin/python3","-B",Quickshell.shellPath("scripts/audio/px6_fx1_client.py"),"--stream"]);
    }
    function dispatch() {
        if(!started || inFlight || !available)return;
        const key=Object.keys(pending)[0];
        if(!key){idleWorker.restart();return;}
        const next=Object.assign({},pending);inFlight=next[key];delete next[key];pending=next;
        if(inFlight.epoch!==epoch){inFlight=null;Qt.callLater(dispatch);return;}
        worker.write(JSON.stringify(inFlight)+"\n");
    }
    onEpochChanged: {
        snapshot=null;pending={};inFlight=null;started=false;
        if(worker.running){stopping=true;worker.running=false;}
        idleWorker.stop();
    }
    onAvailableChanged: if(available)Qt.callLater(dispatch)
    Timer {id:idleWorker;interval:350;repeat:false;onTriggered:if(!fx.inFlight&&!Object.keys(fx.pending).length&&worker.running){fx.stopping=true;worker.running=false;}}
    Process {
        id:worker
        stdinEnabled:true
        onStarted:{fx.started=true;fx.dispatch()}
        stdout:SplitParser {
            onRead:line=>{
                const receipt=fx.inFlight;fx.inFlight=null;
                if(!receipt||receipt.epoch!==fx.epoch)return;
                try{
                    const data=JSON.parse(line);
                    if(!fx.accept(data)){fx.pending={};stateFile.reload();}
                }catch(_){fx.pending={};stateFile.reload();}
                Qt.callLater(fx.dispatch);
            }
        }
        onExited:{
            const intentional=fx.stopping;fx.stopping=false;fx.started=false;
            if(fx.inFlight || !intentional)fx.pending={};
            fx.inFlight=null;stateFile.reload();
            if(Object.keys(fx.pending).length && fx.available)Qt.callLater(fx.startWorker);
        }
    }
}
