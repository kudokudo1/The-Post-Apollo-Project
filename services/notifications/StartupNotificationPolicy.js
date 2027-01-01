.pragma library
// Fixed internal source and generation; data never contains actions or routes.
function validGeneration(v){return typeof v==="string"&&/^[0-9a-f]{32}$/.test(v);}
function int(v,min,max){return Number.isSafeInteger(v)&&v>=min&&v<=max;}
function minimumSeconds(){return 5;}
function maximumSeconds(){return 1000;}
function timeout(value){return int(value,minimumSeconds(),maximumSeconds())?value:60;}
function isStartup(event){const c=event?.context??{};return event?.sourceId==="apollo-startup"&&c.origin==="apollo"&&c.domain==="system"&&c.eventType==="startup-report"&&validGeneration(c.generation)&&event.id==="apollo-startup-"+c.generation;}
// The native producer knows only this bounded vocabulary; no arbitrary text or data.
const milestoneLabels = {"appcontrol-host":"App Control host","media":"Hi-Fi/media dock","camera":"Camera","hospital":"Hospital","finance-host":"Finance host","git-host":"Git host","company-network":"Company","tasks":"TASKS","forest":"Forest","apollo-hub":"Apollo Hub","network":"Network","cpuplus":"Apollo Console","weather":"Weather","volume":"Volume dock","social":"Social","time":"Time Machine","notifications":"Notifications","trash":"Trash","tomograph":"Tomograph","projector":"Projector","creation-station":"Creation Station","music-creation-station":"Music Creation Station","soul":"Apollo Engine","cherry":"Cherry","credenza":"Credenza","power":"Power","shell-completed":"Shell completion callback","event-loop":"First event-loop turn","top-assigned":"Top output assigned","top-mapped":"Top mapped","top-frame":"Top frame submitted","dock-assigned":"Dock output assigned","dock-mapped":"Dock mapped","dock-frame":"Dock frame submitted","rails-ready":"Both rails verified","finance-prewarm":"Finance explicit prewarm mounted","git-prewarm":"Git explicit prewarm mounted"};
function acceptedMilestones(r){
    if(r.version===1)return [];
    if(!Array.isArray(r.milestones)||!r.milestones.length||r.milestones.length>Object.keys(milestoneLabels).length)return null;
    const seen=new Set();let previous=0;
    if(r.milestones[0]?.elapsedMs!==0)return null;
    for(const row of r.milestones){
        if(!row||Object.keys(row).length!==2||typeof row.id!=="string"||!Object.prototype.hasOwnProperty.call(milestoneLabels,row.id)||seen.has(row.id)||!int(row.elapsedMs,previous,Math.min(600000,r.elapsedMs)))return null;
        seen.add(row.id);previous=row.elapsedMs;
    }
    return r.milestones.map(row=>({id:row.id,elapsedMs:row.elapsedMs}));
}
function payload(r){
    if(!r||![1,2].includes(r.version)||!validGeneration(r.generation)||!int(r.completedAt,1,Number.MAX_SAFE_INTEGER)||!int(r.elapsedMs,0,86400000)||!["ready","failed","incomplete"].includes(r.outcome)||typeof r.popupSuppressed!=="boolean"||typeof r.status!=="string"||!/^[A-Za-z0-9 +/()_-]{1,160}$/.test(r.status)||!Array.isArray(r.rows)||r.rows.length!==4)return null;
    const labels=["Launcher","Configuration","Top Bar","Bottom Dock"],keys=["spawn","config","top","dock"];
    const rows=r.rows.map((x,i)=>x&&x.key===keys[i]&&["ready","failed","unfinished","not-started"].includes(x.status)&&int(x.percent,0,100)&&(x.elapsedMs===null||int(x.elapsedMs,0,r.elapsedMs))&&!(x.status==="ready"&&(x.percent!==100||x.elapsedMs===null))&&!(x.status==="not-started"&&(x.percent!==0||x.elapsedMs!==null))?x:null);
    if(rows.some(x=>!x)||r.outcome==="ready"&&rows.some(x=>x.status!=="ready"))return null;
    const marks=acceptedMilestones(r);if(marks===null)return null;
    function time(ms){return (ms/1000).toFixed(2)+" s";}
    const body=[r.status,"LOAD TIME  //  "+time(r.elapsedMs)].concat(rows.map((x,i)=>labels[i]+": "+(x.status==="ready"?"100%":x.status.toUpperCase()+" ("+x.percent+"%)")+(x.elapsedMs===null?"":" · "+time(x.elapsedMs))));
    if(marks.length){
        body.push("QML CHECKPOINTS // FROM FIRST OBSERVATION (not build durations)");
        for(const mark of marks)body.push(milestoneLabels[mark.id]+": +"+time(mark.elapsedMs));
    }
    return {id:"apollo-startup-"+r.generation,source:"APOLLO",sourceId:"apollo-startup",category:"internal",severity:r.outcome==="ready"?"normal":"warning",title:"APOLLO // "+(r.outcome==="ready"?"STARTUP READY":r.outcome==="failed"?"STARTUP FAILED":"STARTUP NOT VERIFIED"),message:body.join("\n"),createdAt:r.completedAt,updatedAt:r.completedAt,tags:["apollo","startup","reload"],context:{origin:"apollo",domain:"system",eventType:"startup-report",generation:r.generation,elapsedMs:r.elapsedMs,outcome:r.outcome,rows:rows,milestones:marks},metrics:{loadTimeMs:r.elapsedMs}};
}
