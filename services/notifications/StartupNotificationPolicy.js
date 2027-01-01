.pragma library
// Fixed internal source and generation; data never contains actions or routes.
function validGeneration(v){return typeof v==="string"&&/^[0-9a-f]{32}$/.test(v);}
function int(v,min,max){return Number.isSafeInteger(v)&&v>=min&&v<=max;}
function minimumSeconds(){return 5;}
function maximumSeconds(){return 1000;}
function timeout(value){return int(value,minimumSeconds(),maximumSeconds())?value:60;}
function isStartup(event){const c=event?.context??{};return event?.sourceId==="apollo-startup"&&c.origin==="apollo"&&c.domain==="system"&&c.eventType==="startup-report"&&validGeneration(c.generation)&&event.id==="apollo-startup-"+c.generation;}
function payload(r){
    if(!r||r.version!==1||!validGeneration(r.generation)||!int(r.completedAt,1,Number.MAX_SAFE_INTEGER)||!int(r.elapsedMs,0,86400000)||!["ready","failed","incomplete"].includes(r.outcome)||typeof r.popupSuppressed!=="boolean"||typeof r.status!=="string"||!/^[A-Za-z0-9 +/()_-]{1,160}$/.test(r.status)||!Array.isArray(r.rows)||r.rows.length!==4)return null;
    const labels=["Launcher","Configuration","Top Bar","Bottom Dock"],keys=["spawn","config","top","dock"];
    const rows=r.rows.map((x,i)=>x&&x.key===keys[i]&&["ready","failed","unfinished","not-started"].includes(x.status)&&int(x.percent,0,100)&&(x.elapsedMs===null||int(x.elapsedMs,0,r.elapsedMs))&&!(x.status==="ready"&&(x.percent!==100||x.elapsedMs===null))&&!(x.status==="not-started"&&(x.percent!==0||x.elapsedMs!==null))?x:null);
    if(rows.some(x=>!x)||r.outcome==="ready"&&rows.some(x=>x.status!=="ready"))return null;
    function time(ms){return (ms/1000).toFixed(2)+" s";}
    const body=[r.status,"LOAD TIME  //  "+time(r.elapsedMs)].concat(rows.map((x,i)=>labels[i]+": "+(x.status==="ready"?"100%":x.status.toUpperCase()+" ("+x.percent+"%)")+(x.elapsedMs===null?"":" · "+time(x.elapsedMs))));
    return {id:"apollo-startup-"+r.generation,source:"APOLLO",sourceId:"apollo-startup",category:"internal",severity:r.outcome==="ready"?"normal":"warning",title:"APOLLO // "+(r.outcome==="ready"?"STARTUP READY":r.outcome==="failed"?"STARTUP FAILED":"STARTUP NOT VERIFIED"),message:body.join("\n"),createdAt:r.completedAt,updatedAt:r.completedAt,tags:["apollo","startup","reload"],context:{origin:"apollo",domain:"system",eventType:"startup-report",generation:r.generation,elapsedMs:r.elapsedMs,outcome:r.outcome,rows:rows},metrics:{loadTimeMs:r.elapsedMs}};
}
