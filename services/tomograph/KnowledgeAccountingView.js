// Detached scalar snapshot. Unknown is not zero. No monitored owner import.
function normalize(x) {
    const keys=["admitted","settled","ready","failed","cancelled","timedOut","launchAttempts","acceptedStdoutBytes","timed","totalMs","clockRejects"];
    if(!x||typeof x!=="object"||Array.isArray(x)||Object.keys(x).length!==keys.length+2
        ||!keys.every(k=>Number.isSafeInteger(x[k])&&x[k]>=0)
        ||x.settled>x.admitted||x.admitted-x.settled>1||x.launchAttempts>x.admitted
        ||x.ready+x.failed+x.cancelled+x.timedOut!==x.settled||x.timed+x.clockRejects!==x.settled
        ||(!x.ready&&x.acceptedStdoutBytes!==0)
        ||![x.maxMs,x.lastMs].every(v=>v===null||(Number.isSafeInteger(v)&&v>=0)))return null;
    if(!x.timed&&(x.totalMs!==0||x.maxMs!==null||x.lastMs!==null))return null;
    if(x.timed&&(x.maxMs===null||x.maxMs>x.totalMs||(x.lastMs!==null&&x.lastMs>x.maxMs)))return null;
    const copy={maxMs:x.maxMs,lastMs:x.lastMs};
    for(const k of keys)copy[k]=x[k];
    return copy;
}
