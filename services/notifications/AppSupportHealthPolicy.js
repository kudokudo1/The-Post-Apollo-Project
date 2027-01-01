.pragma library

// One typed pilot, independent of the action owner. Never parse journal lines
// or arbitrary application names as notification content.
const SERVICE = "gtk-file-picker";
const SOURCE = "cpu-plus-app-support";
const WINDOW_SECONDS = 300;
const APPS = {"chatgpt":"ChatGPT","brave":"Brave"};
const COMM = "xdg-desktop-por";

function initial(incident,servicePid=0,serviceBirth=0) {
    return {incident:incident===true,health:incident===true?"STALE":"UNKNOWN",lastMs:0,
        incidentPid:Number.isSafeInteger(servicePid)&&servicePid>1?servicePid:0,
        incidentBirth:Number.isSafeInteger(serviceBirth)&&serviceBirth>0?serviceBirth:0};
}
function count(n,max) { return Number.isSafeInteger(n)&&n>=0&&n<=max; }
function parse(raw,now) {
    let value;
    try { value=JSON.parse(String(raw||"")); } catch (_) { return null; }
    if(!value||value.schema!==1||value.serviceId!==SERVICE
            ||!Number.isSafeInteger(value.observedAtMs)||value.observedAtMs<=0
            ||value.observedAtMs>now+1000||now-value.observedAtMs>20000)return null;
    if(value.state==="unavailable"){
        if(!["service-not-active","journal-unavailable","portal-unavailable","observation-changed"].includes(value.reason))return null;
        return {state:"unavailable",observedAtMs:value.observedAtMs};
    }
    if(value.state!=="observed"||value.active!==true||!Number.isSafeInteger(value.servicePid)
            ||value.servicePid<=1||value.servicePid>2147483647||value.timeoutWindowSeconds!==WINDOW_SECONDS
            ||!count(value.recentTimeouts,200)||!count(value.pendingRequests,256)
            ||!count(value.verifiedOwnerRequests,value.pendingRequests)||!Array.isArray(value.apps)||value.apps.length>8)return null;
    let total=0;const seen=[],apps=[];
    for(const item of value.apps){
        if(!item||typeof item.id!=="string"||!Object.prototype.hasOwnProperty.call(APPS,item.id)
                ||item.label!==APPS[item.id]||seen.includes(item.id)||!count(item.requests,256)||item.requests===0)return null;
        seen.push(item.id);total+=item.requests;apps.push({id:item.id,label:APPS[item.id],requests:item.requests});
    }
    if(total>value.verifiedOwnerRequests)return null;
    const result={state:"observed",observedAtMs:value.observedAtMs,servicePid:value.servicePid,
        recentTimeouts:value.recentTimeouts,pendingRequests:value.pendingRequests,
        verifiedOwnerRequests:value.verifiedOwnerRequests,apps:apps};
    const identity=value.serviceIdentity;
    if(identity&&identity.pid===value.servicePid&&Number.isSafeInteger(identity.startTicks)
            &&identity.startTicks>0&&identity.comm===COMM)
        result.serviceIdentity={pid:identity.pid,startTicks:identity.startTicks,comm:COMM};
    const receipt=value.recovery;
    if(result.serviceIdentity&&value.recentTimeouts>=2&&value.pendingRequests>0
            &&total===value.pendingRequests&&receipt&&receipt.serviceId===SERVICE
            &&receipt.pid===identity.pid&&receipt.startTicks===identity.startTicks&&receipt.comm===COMM
            &&receipt.pendingRequests===value.pendingRequests&&receipt.observedAtMs===value.observedAtMs
            &&typeof receipt.digest==="string"&&/^[0-9a-f]{64}$/.test(receipt.digest)
            &&typeof receipt.serviceDigest==="string"&&/^[0-9a-f]{64}$/.test(receipt.serviceDigest))
        result.recovery={serviceId:SERVICE,pid:identity.pid,startTicks:identity.startTicks,comm:COMM,
            digest:receipt.digest,serviceDigest:receipt.serviceDigest,pendingRequests:receipt.pendingRequests,
            observedAtMs:receipt.observedAtMs};
    return result;
}
function transition(previous,observation) {
    const next=Object.assign({},previous||initial(false));
    if(!observation||observation.observedAtMs<=next.lastMs)return {state:next,event:""};
    next.lastMs=observation.observedAtMs;
    if(observation.state!=="observed"){
        next.health=next.incident?"STALE":"UNKNOWN";
        return {state:next,event:""};
    }
    const evidence=observation.recentTimeouts>=2&&observation.pendingRequests>0;
    if(evidence){
        const birth=observation.serviceIdentity?.startTicks??0;
        const samePid=next.incidentPid===0||next.incidentPid===observation.servicePid;
        const sameBirth=!next.incidentBirth||!birth||next.incidentBirth===birth;
        const event=next.incident&&samePid&&sameBirth?"":"warning";
        next.incident=true;next.incidentPid=observation.servicePid;
        next.incidentBirth=birth||((samePid&&sameBirth)?next.incidentBirth:0);next.health="WARNING";
        return {state:next,event:event};
    }
    if(next.incident&&observation.pendingRequests===0){
        next.incident=false;next.incidentPid=0;next.incidentBirth=0;next.health="PENDING_CLEARED";
        return {state:next,event:"cleared"};
    }
    next.health=next.incident?"STALE":"NO_ACTIVE_EVIDENCE";
    return {state:next,event:""};
}
function notification(event,observation) {
    if(!["warning","cleared"].includes(event)||!observation||observation.state!=="observed")return null;
    const cleared=event==="cleared";
    const apps=observation.apps.map(a=>a.label+" ("+a.requests+")").join(", ");
    const unlabelled=observation.pendingRequests-observation.apps.reduce((n,a)=>n+a.requests,0);
    let message=cleared
        ? "The observed Desktop portal request count is now zero; the GTK portal service is active (PID "+observation.servicePid+"). This does not prove the file picker is responsive."
        : "GTK portal service is active (PID "+observation.servicePid+") but reported "
          +(observation.recentTimeouts===200?"at least ":"")+observation.recentTimeouts
          +" timeouts in the last five minutes. Desktop portal has "+observation.pendingRequests+" pending request(s)."
          +(apps?" Verified requesting app(s): "+apps+". "
                +(unlabelled?unlabelled+" other request(s) have no supported app label. ":"")
              :" No supported app identity was verified. ")
          +"The requests may include other portal backends; this is simultaneous evidence, not proof of an app freeze.";
    message+=cleared?" Review APOLLO CONSOLE KILL for inspection. No automatic action was taken."
        :" Open APOLLO CONSOLE KILL to review GTK File Picker. After the existing protection unlock and explicit Restart confirmation, recovery uses its service manager only if fresh exact evidence agrees. Pending picker requests may be cancelled; no app is restarted automatically.";
    return {source:"APOLLO CONSOLE",sourceId:SOURCE,category:"internal",severity:cleared?"normal":"warning",
        title:cleared?"APP SUPPORT // GTK PORTAL PENDING REQUESTS CLEARED":"APP SUPPORT // GTK FILE PICKER MAY NEED RESTART",
        message:message,tags:["cpu-plus","system","app-support","gtk-file-picker"],
        context:{origin:"apollo",domain:"system",eventType:cleared?"app-support-pending-cleared":"app-support-timeout",
            resourceId:SERVICE,resourceLabel:"GTK FILE PICKER",serviceUnit:"xdg-desktop-portal-gtk.service",
            servicePid:observation.servicePid,serviceStartTicks:observation.serviceIdentity?.startTicks??0,
            recentTimeouts:observation.recentTimeouts,
            pendingRequests:observation.pendingRequests,verifiedOwnerRequests:observation.verifiedOwnerRequests,
            affectedApps:observation.apps.map(a=>({id:a.id,label:a.label,requests:a.requests})),
            observedAtUtc:new Date(observation.observedAtMs).toISOString(),
            evidence:"active service, recent current-invocation timeout count and concurrent Desktop portal request count"}};
}
