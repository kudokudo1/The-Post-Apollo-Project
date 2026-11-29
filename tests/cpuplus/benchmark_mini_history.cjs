'use strict';
// Manual isolated algorithm benchmark, not a native shell or desktop measurement.
// Run: node tests/cpuplus/benchmark_mini_history.cjs
const fs=require('node:fs'),path=require('node:path');
const root=path.resolve(__dirname,'../..');
const read=p=>fs.readFileSync(path.join(root,p),'utf8');
const graph=read('services/kill/TaskGraphController.qml');
const hunter=read('services/system/HunterPresentation.qml');
const bank=read('services/system/MiniHistoryBank.js');
const ring=read('services/system/CircularHistory.js');
const extract=(s,a,b)=>{
    const start=s.indexOf("    function "+a+"(");
    const end=s.indexOf("    function "+b+"(",start+1);
    if(start<0||end<=start)throw Error("Missing source boundary "+a+"/"+b);
    return s.slice(start,end);
};
const Ring=new Function(ring+"\nreturn {create,append,clear,snapshot};")();
let snapshots=0;
const api=new Function("Ring",bank.replace(/^\.import[^\n]*\n/m,"")
    +"\nreturn {create,appendBatch,readProcess,readFavorite,cpuStats:typeof cpuStats==='function'?cpuStats:null};")
    ({...Ring,snapshot(b){snapshots++;return Ring.snapshot(b);}});
const legacyText=extract(graph,"sourceItem","buildMiniTaskLookup")
    +extract(graph,"updateMiniCpuHistories","miniCpuHistoryByIdentity");
const ringText=extract(graph,"normalizedMiniSample","circularProcessHistory");
const scoreText=extract(hunter,"taskHistoryValues","detailMetricKey");
const age={elapsedSeconds:()=>{throw Error("fixture must have observed age");}};
const makeLegacy=state=>new Function("presentationState","hunterPresentation",legacyText+
    "\nreturn {update(rows){updateMiniCpuHistories(rows);updateMiniHunterMetricHistories(rows);}};")(state,age);
const makeRing=state=>new Function("MiniBank","presentationState","hunterPresentation",
    "let circularMiniEnabled=true,sharedMiniController=null,miniHistoryBank=null;"+ringText+
    "\nreturn {update(rows,seq){return appendCircularMiniBatch(rows,rows,[],seq,false);},get bank(){return miniHistoryBank;}};")(api,state,age);
const scorer=(state,reader)=>new Function("presentationState","miniHistoryReader",
    "const metricCombined=0,metricCpu=1,metricMemory=2,metricIo=3,metricAge=4,metricMode=0;"
    +scoreText+"\nreturn taskMetricScore;")(state,reader);
const count=600,rounds=80,trials=3;
const samples=Array.from({length:rounds},(_,n)=>Array.from({length:count},(_,i)=>({
    pid:i+2,startTicks:10000+i,comm:"app-"+(i%100),cpuInstant:(i*3+n*7)%101,
    rss:1024+(i%100)*1024,rssObserved:true,mem:(i%100)/4,memObserved:true,
    ioRate:(i+n)*1024,ioRateObserved:true,ageSeconds:60+n+i
})));
const modes=["legacy-hidden","legacy-visible","ring-visible"];
const results=Object.fromEntries(modes.map(m=>[m,[]]));
const near=(a,b)=>Math.abs(a-b)<=1e-9*Math.max(1,Math.abs(a),Math.abs(b));
function run(mode){
    const state={taskMiniHistoryLimit:48,taskHistoryPid:0,taskMiniHistoryKeepImmutable:mode!=="legacy-hidden",
        taskMiniCpuHistories:{},taskMiniCpuIdentityHistories:{},taskMiniHunterMetricHistories:{}};
    const isRing=mode==="ring-visible",store=isRing?makeRing(state):makeLegacy(state);
    const reader=isRing?{circularMiniEnabled:true,circularProcessHistory:(row,m)=>api.readProcess(store.bank,row,m),
        circularCpuStats:row=>api.cpuStats?api.cpuStats(store.bank,row):null}:null;
    const score=scorer(state,reader); let writeMs=0,readMs=0,checksum=0,scoreSum=0;
    snapshots=0;
    for(let n=0;n<samples.length;n++){
        const rows=samples[n],start=Date.now();
        const accepted=store.update(rows,n+1);
        if(isRing&&!accepted)throw Error("ring rejected "+n);
        writeMs+=Date.now()-start;
        if(mode!=="legacy-hidden"){
            const rs=Date.now();
            for(const row of rows)scoreSum+=score(row,0);
            for(const row of rows.slice(0,20)){
                for(const metric of ["cpu","mem","io","age","combined"]){
                    const values=isRing?api.readProcess(store.bank,row,metric):state.taskMiniHunterMetricHistories[metric+":pid:"+row.pid];
                    checksum+=values[values.length-1];
                }
            }
            readMs+=Date.now()-rs;
        }
    }
    const demandSnapshots=snapshots;
    const row=samples.at(-1)[0];
    const histories=Object.fromEntries(["cpu","mem","io","age","combined"].map(metric=>[metric,
        isRing?api.readProcess(store.bank,row,metric):state.taskMiniHunterMetricHistories[metric+":pid:"+row.pid]]));
    const favorite=isRing?api.readFavorite(store.bank,"app-0"):state.taskMiniCpuIdentityHistories["identity:app-0"];
    return {writeMs,readMs,scoreSum,checksum,snapshots:demandSnapshots,histories,favorite};
}
for(let trial=0;trial<trials;trial++){
    // Rotate execution order to reduce systematic warm-up bias.
    for(let i=0;i<modes.length;i++){
        const mode=modes[(trial+i)%modes.length];
        results[mode].push(run(mode));
    }
    const [h,v,c]=modes.map(m=>results[m].at(-1));
    for(const key of Object.keys(v.histories)){
        for(const other of [h,c]){
            if(v.histories[key].length!==other.histories[key].length
                ||v.histories[key].some((x,i)=>!near(x,other.histories[key][i])))throw Error("History parity "+key);
        }
    }
    if(v.favorite.length!==c.favorite.length||v.favorite.some((x,i)=>!near(x,c.favorite[i])))throw Error("Favorite parity");
    if(!near(v.scoreSum,c.scoreSum)||!near(v.checksum,c.checksum))throw Error("Read parity");
}
const median=a=>a.slice().sort((x,y)=>x-y)[Math.floor(a.length/2)];
console.log(JSON.stringify({count,rounds,trials,node:process.version,platform:process.platform,arch:process.arch,
    scoreImplementation:api.cpuStats?"direct-slot":"snapshot",parity:"PASS",
    results:Object.fromEntries(modes.map(m=>[m,{
        writeMs:results[m].map(x=>x.writeMs),readMs:results[m].map(x=>x.readMs),
        medianWriteMs:median(results[m].map(x=>x.writeMs)),medianReadMs:median(results[m].map(x=>x.readMs)),
        ringSnapshotsPerTrial:results[m].map(x=>x.snapshots)
    }]))},null,2));
