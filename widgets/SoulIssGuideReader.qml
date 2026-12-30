import QtQuick
import Quickshell
import Quickshell.Io

// A separate typed satellite receipt. No location lookup or independent timer:
// the accepted AstroTerm observer and exact sampled UTC are the only inputs.
Item{
    id:root
    visible:false
    required property bool sampling
    required property var observer
    required property string utc
    property int retrySerial:0
    readonly property string key:sampling&&observer&&utc?JSON.stringify([observer.lat,observer.lon,utc]):""
    property var receipt:null
    property string notice:""
    property var pending:null
    property bool retryRequested:false
    property bool ready:false
    property bool dependencyMissing:false
    Component.onCompleted:ready=true
    function refresh(){
        if(!key||worker.running||pending||dependencyMissing&&!retryRequested){if(key&&dependencyMissing)notice="ISS NEEDS LOCAL python3-sgp4";return;}
        pending={key:key,lat:observer.lat,lon:observer.lon,utc:utc,refresh:retryRequested};
        retryRequested=false;notice="ISS // COMPUTING LOCAL SGP4";worker.running=true;
    }
    onKeyChanged:{
        receipt=null;notice="";
        if(!key){retryRequested=false;dependencyMissing=false;pending=null;if(worker.running)worker.running=false;}
        else Qt.callLater(refresh);
    }
    onRetrySerialChanged:if(ready&&key){retryRequested=true;dependencyMissing=false;Qt.callLater(refresh);}
    function valid(v,request){
        const point=v?.point;
        return !!v?.ok&&v.kind==="iss"&&v.norad===25544&&v.source==="https://celestrak.org/NORAD/elements/gp.php?CATNR=25544&FORMAT=CSV"&&
            v.utc===request.utc+"Z"&&typeof v.epoch==="string"&&/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d{1,6})?$/.test(v.epoch)&&
            typeof v.elementsSha256==="string"&&/^[0-9a-f]{64}$/.test(v.elementsSha256)&&
            Number.isFinite(v.azimuth)&&v.azimuth>=0&&v.azimuth<360&&Number.isFinite(v.altitude)&&v.altitude>=-90&&v.altitude<=90&&
            Number.isFinite(v.rangeKm)&&v.rangeKm>0&&v.rangeKm<20000&&
            typeof v.aboveHorizon==="boolean"&&(point===null&&!v.aboveHorizon||Array.isArray(point)&&point.length===2&&v.aboveHorizon&&point.every(x=>Number.isFinite(x)&&x>=0&&x<=1))&&
            typeof v.fetchedUtc==="string"&&typeof v.warning==="string"&&["fresh","cached","cached-offline","cached-fixed"].includes(v.cacheStatus);
    }
    Timer{id:watchdog;interval:16000;running:worker.running;onTriggered:{root.pending=null;worker.running=false;root.notice="ISS LOCAL TIMEOUT";}}
    Process{
        id:worker
        command:["/usr/bin/python3","-B",Quickshell.shellPath("scripts/soul/iss_preview.py")]
        stdinEnabled:true
        stdout:StdioCollector{id:reply}
        onStarted:if(root.pending)write(JSON.stringify({lat:root.pending.lat,lon:root.pending.lon,utc:root.pending.utc,refresh:root.pending.refresh})+"\n")
        onExited:code=>{
            const q=root.pending;root.pending=null;
            if(!q||!root.sampling||!root.key)return;
            if(q.key!==root.key){Qt.callLater(root.refresh);return;}
            let v=null;try{v=JSON.parse(reply.text);}catch(error){}
            if(code!==0||!root.valid(v,q)){root.receipt=null;root.dependencyMissing=v?.reason==="SGP4_NOT_INSTALLED";root.notice=root.dependencyMissing?"ISS NEEDS LOCAL python3-sgp4":v?.reason??"ISS RECEIPT UNAVAILABLE";return;}
            root.receipt=v;root.dependencyMissing=false;
            root.notice="ISS "+(v.point?"PREDICTED":"BELOW HORIZON")+" • "+v.utc+(v.warning?" • "+v.warning:"")+" • GP "+v.epoch.slice(0,19)+" UTC";
            if(root.retryRequested)Qt.callLater(root.refresh);
        }
    }
}
