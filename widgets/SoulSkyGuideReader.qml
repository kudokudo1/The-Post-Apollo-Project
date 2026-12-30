import QtQuick
import Quickshell
import Quickshell.Io

Item{
    id:root
    visible:false
    required property var guide
    required property bool sampling
    readonly property string key:guide?JSON.stringify(guide):""
    property string receiptKey:""
    property var stars:[]
    property string notice:""
    property string sampledUtc:""
    property var pending:null
    function refresh(){
        if(!sampling||!guide||worker.running||pending)return;
        const utc=guide.mode==="live"?new Date().toISOString().slice(0,19):guide.utc;
        pending={key:key,lat:guide.lat,lon:guide.lon,utc:utc};notice="SAMPLING LOCAL ASTROTERM";worker.running=true;
    }
    onKeyChanged:{stars=[];receiptKey="";sampledUtc="";notice="";Qt.callLater(refresh);}
    onSamplingChanged:if(sampling){if(receiptKey!==key||guide?.mode==="live")Qt.callLater(refresh);}
    readonly property bool liveTimerRunning:liveTimer.running
    Timer{id:liveTimer;objectName:"soulAstroLiveTimer";interval:60000;repeat:true;running:root.sampling&&root.guide?.mode==="live";onTriggered:root.refresh()}
    Process{
        id:worker
        command:["/usr/bin/python3","-B",Quickshell.shellPath("scripts/soul/astroterm_preview.py")]
        stdinEnabled:true
        stdout:StdioCollector{id:reply}
        onStarted:if(root.pending)write(JSON.stringify({lat:root.pending.lat,lon:root.pending.lon,utc:root.pending.utc})+"\n")
        onExited:code=>{
            const request=root.pending;root.pending=null;
            if(!request||!root.sampling)return;
            if(request.key!==root.key){Qt.callLater(root.refresh);return;}
            let value=null;try{value=JSON.parse(reply.text);}catch(error){}
            if(code!==0||!value?.ok||!Array.isArray(value.stars)||value.stars.length>4608){root.notice=value?.reason??"ASTROTERM UNAVAILABLE";return;}
            if(!value.stars.every(p=>Array.isArray(p)&&p.length===3&&p.every(Number.isFinite)&&p[0]>=0&&p[0]<=1&&p[1]>=0&&p[1]<=1&&Number.isInteger(p[2])&&p[2]>=0&&p[2]<=5)){root.notice="INVALID SKY FRAME";return;}
            root.stars=value.stars;root.sampledUtc=value.utc;root.receiptKey=request.key;root.notice="ASTROTERM • "+value.utc+" UTC";
        }
    }
}
