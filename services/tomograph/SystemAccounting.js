// Manual scalar snapshots. No acquisition authority or retained series.
function normalize(x) {
    const keys=["attempts","successful","failed","expired","timed","totalMs","clockRejects","thermalRows","fanRows","systemRows"];
    if(!x||typeof x.lifetime!=="string"||!x.lifetime||!keys.every(k=>Number.isSafeInteger(x[k])&&x[k]>=0)
        ||x.successful+x.failed+x.expired>x.attempts||x.timed+x.clockRejects!==x.successful+x.failed+x.expired
        ||typeof x.loading!=="boolean"||typeof x.custodyPending!=="boolean"
        ||!["maxMs","lastMs"].every(k=>x[k]===null||(Number.isSafeInteger(x[k])&&x[k]>=0)))return null;
    if(x.timed===0&&(x.totalMs!==0||x.maxMs!==null||x.lastMs!==null))return null;
    if(x.timed>0&&(x.maxMs===null||x.lastMs===null||x.lastMs>x.maxMs||x.maxMs>x.totalMs))return null;
    const result={lifetime:x.lifetime,loading:x.loading,custodyPending:x.custodyPending,maxMs:x.maxMs,lastMs:x.lastMs};
    for(const k of keys)result[k]=x[k];
    return result;
}
function compare(reference,latest) {
    const a=reference&&normalize(reference.reading),b=latest&&normalize(latest.reading);
    const keys=["attempts","successful","failed","expired","timed","totalMs","clockRejects"];
    const elapsed=reference&&latest?latest.atMs-reference.atMs:null;
    let status="no-pair";
    if(a&&b) {
        if(a.lifetime!==b.lifetime)status="lifetime-unknown-or-changed";
        else if(!Number.isSafeInteger(reference.atMs)||!Number.isSafeInteger(latest.atMs)||!Number.isSafeInteger(elapsed)||elapsed<=0)status="invalid-clock";
        else if(keys.some(k=>b[k]<a[k]))status="counter-reset";
        else status="observed";
    }
    const valid=status==="observed";
    const value=(x,k)=>x&&(k!=="totalMs"||x.timed>0)?x[k]:null;
    const metric=(label,k,unit)=>({label,unit,reference:value(a,k),latest:value(b,k),
        difference:valid&&(k!=="totalMs"||b.timed>a.timed)?b[k]-a[k]:null});
    return {status,elapsedMs:valid?elapsed:null,rows:[
        {label:"ACQUISITION OUTCOMES",status,rate:valid?(b.attempts-a.attempts)*1000/elapsed:null,metrics:[
            metric("Attempts","attempts",""),metric("Successful","successful",""),metric("Failed","failed",""),metric("Expired","expired","")]},
        {label:"MEASURED ELAPSED DURATION",status,rate:null,metrics:[metric("Timed outcomes","timed",""),metric("Total elapsed","totalMs","ms"),metric("Clock rejects","clockRejects","")]},
        {label:"PUBLISHED RECORD COUNTS",status,rate:null,metrics:[metric("Thermal rows","thermalRows",""),metric("Fan rows","fanRows",""),metric("System rows","systemRows","")]}
    ]};
}
