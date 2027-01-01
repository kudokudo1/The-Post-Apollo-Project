import QtQuick
import Quickshell
import Quickshell.Io
import qs.services.location
import "SoulAstroObserver.js" as Observer

Item{
    id:root
    visible:false
    required property var guide
    required property bool sampling
    property bool issEnabled:false
    property int issRetrySerial:0
    readonly property var issReceipt:iss.receipt
    readonly property string issNotice:issEnabled?iss.notice:""
    SoulIssGuideReader{id:iss;objectName:"soulIssGuideReader";sampling:root.sampling&&root.issEnabled&&root.receiptKey===root.key&&!!root.sampledUtc;observer:root.resolvedGuide;utc:root.sampledUtc;retrySerial:root.issRetrySerial}
    readonly property bool linked:guide?.mode==="live"&&guide.observer==="cpu"
    readonly property var cpuPlace:linked&&sampling?Observer.admittedPlace(PlaceRegistry.storageState,PlaceRegistry.effectivePlace):null
    readonly property var resolvedGuide:Observer.resolve(guide,cpuPlace)
    readonly property string key:resolvedGuide?JSON.stringify(resolvedGuide):""
    property string receiptKey:""
    property var stars:[]
    property var bodies:[]
    property string notice:""
    property string sampledUtc:""
    property var pending:null
    function refresh(){
        if(!sampling||!guide||worker.running||pending)return;
        if(!resolvedGuide){notice="APOLLO CONSOLE LOCATION UNAVAILABLE";return;}
        const utc=guide.mode==="live"?new Date().toISOString().slice(0,19):guide.utc;
        pending={key:key,lat:resolvedGuide.lat,lon:resolvedGuide.lon,utc:utc};notice="SAMPLING LOCAL ASTROTERM";worker.running=true;
    }
    onKeyChanged:{stars=[];bodies=[];receiptKey="";sampledUtc="";notice="";Qt.callLater(refresh);}
    onGuideChanged:if(sampling)Qt.callLater(refresh);
    onSamplingChanged:if(sampling){if(receiptKey!==key||guide?.mode==="live")Qt.callLater(refresh);}
    readonly property bool liveTimerRunning:liveTimer.running
    Timer{id:liveTimer;objectName:"soulAstroLiveTimer";interval:60000;repeat:true;running:root.sampling&&root.guide?.mode==="live"&&!!root.resolvedGuide;onTriggered:root.refresh()}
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
            // Older star-only local receipts remain valid.
            const bodies=value.bodies??[];
            const glyphs={sun:"☉",mercury:"☿",venus:"♀",mars:"♂",jupiter:"♃",saturn:"♄",uranus:"⛢",neptune:"♆",moon:["🌑","🌒","🌓","🌔","🌕","🌖","🌗","🌘"]};
            const ids=new Set();
            if(value.utc!==request.utc||!Array.isArray(bodies)||bodies.length>9||!bodies.every(p=>{
                if(!Array.isArray(p)||p.length!==5||!Number.isFinite(p[0])||!Number.isFinite(p[1])||p[0]<0||p[0]>1||p[1]<0||p[1]>1||typeof p[2]!=="string"||typeof p[3]!=="string"||!Object.prototype.hasOwnProperty.call(glyphs,p[2])||ids.has(p[2]))return false;
                if(p[2]==="moon"?!glyphs.moon.includes(p[3]):p[3]!==glyphs[p[2]])return false;
                if(p[4]!==null&&(!Number.isFinite(p[4])||p[4]<=0||p[4]>3000))return false;
                ids.add(p[2]);return true;
            })){root.notice="INVALID SKY BODY FRAME";return;}
            root.stars=value.stars;root.bodies=bodies;root.sampledUtc=value.utc;root.receiptKey=request.key;root.notice="ASTROTERM • "+value.utc+" UTC";
        }
    }
}
