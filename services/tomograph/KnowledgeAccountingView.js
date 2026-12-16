// Detached scalar snapshot. Unknown is not zero. No monitored owner import.
function normalize(x) {
    const keys=["admitted","settled","ready","failed","cancelled","timedOut","launchAttempts","acceptedStdoutBytes","timed","totalMs","clockRejects"];
    if(!x||typeof x!=="object"||Array.isArray(x)||Object.keys(x).length!==keys.length+3
        ||typeof x.lifetime!=="string"||!/^[a-z0-9]+-[a-z0-9]+$/.test(x.lifetime)||x.lifetime.length>64
        ||!keys.every(k=>Number.isSafeInteger(x[k])&&x[k]>=0)
        ||x.settled>x.admitted||x.admitted-x.settled>1||x.launchAttempts>x.admitted
        ||x.ready+x.failed+x.cancelled+x.timedOut!==x.settled||x.timed+x.clockRejects!==x.settled
        ||(!x.ready&&x.acceptedStdoutBytes!==0)
        ||![x.maxMs,x.lastMs].every(v=>v===null||(Number.isSafeInteger(v)&&v>=0)))return null;
    if(!x.timed&&(x.totalMs!==0||x.maxMs!==null||x.lastMs!==null))return null;
    if(x.timed&&(x.maxMs===null||x.maxMs>x.totalMs||(x.lastMs!==null&&x.lastMs>x.maxMs)))return null;
    const copy={lifetime:x.lifetime,maxMs:x.maxMs,lastMs:x.lastMs};
    for(const k of keys)copy[k]=x[k];
    return copy;
}

function compare(reference,latest) {
    const a=reference&&normalize(reference.reading),b=latest&&normalize(latest.reading);
    const elapsed=reference&&latest?latest.atMs-reference.atMs:null;
    const counts=["admitted","settled","ready","failed","cancelled","timedOut","launchAttempts","acceptedStdoutBytes","timed","totalMs","clockRejects"];
    let status="no-pair";
    if(a&&b) {
        if(a.lifetime!==b.lifetime)status="lifetime-unknown-or-changed";
        else if(!Number.isSafeInteger(reference.atMs)||!Number.isSafeInteger(latest.atMs)||reference.atMs<0||latest.atMs<0||!Number.isSafeInteger(elapsed)||elapsed<=0)status="invalid-clock";
        else if(counts.some(k=>b[k]<a[k])||(a.maxMs!==null&&(b.maxMs===null||b.maxMs<a.maxMs))
            ||(b.timed===a.timed&&b.totalMs!==a.totalMs)
            ||(b.ready===a.ready&&b.acceptedStdoutBytes!==a.acceptedStdoutBytes))status="counter-reset";
        else status="observed";
    }
    const valid=status==="observed";
    const value=(x,k)=>x&&(k!=="totalMs"||x.timed>0)?x[k]:null;
    const metric=(label,k,unit)=>({label,unit,reference:value(a,k),latest:value(b,k),
        difference:valid&&(k!=="totalMs"||b.timed>a.timed)?b[k]-a[k]:null});
    return {status,elapsedMs:valid?elapsed:null,rows:[
        {label:"REQUEST OUTCOMES",status,rate:valid?(b.settled-a.settled)*1000/elapsed:null,metrics:[
            metric("Admitted","admitted",""),metric("Settled","settled",""),metric("Ready","ready",""),metric("Failed","failed",""),metric("Cancelled","cancelled",""),metric("Timed out","timedOut","")]},
        {label:"WORKER AND OUTPUT",status,rate:null,metrics:[
            metric("Launch attempts","launchAttempts",""),metric("Accepted output","acceptedStdoutBytes","bytes")]},
        {label:"MEASURED ELAPSED DURATION",status,rate:null,metrics:[
            metric("Timed outcomes","timed",""),metric("Total elapsed","totalMs","ms"),metric("Clock rejects","clockRejects","")]}
    ]};
}
