const assert=require("node:assert/strict"),fs=require("node:fs"),vm=require("node:vm"),path=require("node:path");
const root=path.resolve(__dirname,"../..");
const g=vm.createContext({});
vm.runInContext(fs.readFileSync(root+"/widgets/CredenzaFileSizes.js","utf8").replace(/^\.pragma library/m,""),g);
const parent="/fixture/Folder";
const row=(name,kind,n,id=1)=>({name,kind,path:parent+"/"+name,isDir:kind==="d",
    identity:["17",String(id)],sizeBytes:n,changeExact:"179.1234567890"});
const a=row("A","d",1,21), b=row("B","d",99,22), c=row("C","d",900,23);
const small=row("a.m4a","f",1024,30),large=row("b.wav","f",8096,31);
const raw=[a,b,c,small,large];
const names=xs=>Array.from(xs,x=>x.name).join(",");
assert.equal(g.changeNs(a.changeExact),"179123456789");
assert.equal(g.changeNs("179.1234567891"),"");
assert.equal(g.destination(a,parent).revision,"179123456789");
assert.equal(g.destination({...a,name:"../Other"},parent),null);
assert.equal(g.destination({...a,kind:"l"},parent),null);
assert.equal(g.destination({...a,path:"/not/this/listing/A"},parent),null);
assert.equal(g.destination({...a,changeExact:""},parent),null);
assert.equal(g.destination(a,"/not/current"),null);
const totals={[g.key(a)]:{state:"ready",bytes:512},[g.key(b)]:{state:"ready",bytes:10240},
    [g.key(c)]:{state:"partial",bytes:90000}};
assert.equal(names(g.list(raw,"",0,totals)),"A,B,C,a.m4a,b.wav");
assert.equal(names(g.list(raw,"",1,totals)),"B,A,C,b.wav,a.m4a");
assert.equal(names(g.list(raw,"",2,totals)),"A,B,C,a.m4a,b.wav");
assert.equal(names(g.list(raw,".WAV",1,totals)),"b.wav");
assert.strictEqual(g.list(raw,"",1,totals)[3],large);
assert.notEqual(g.key(a),g.key({...a,changeExact:"179.1234567900"}));
assert.equal(g.resultLabel(totals[g.key(c)]),"AT LEAST 87.9 KiB ON DISK");
const packet={state:"ready",path:a.path,dev:"17",ino:"21",bytes:10240,files:2,folders:1,
    limited:false,entries:3,basis:"allocated"};
const selected=g.destination(a,parent);
assert.equal(g.measured(packet,selected,5).bytes,10240);
assert.equal(g.measured({...packet,basis:"apparent"},selected,5),null);
assert.equal(g.measured({...packet,ino:"99"},selected,5),null);
assert.equal(g.measured({...packet,state:"ready",limited:true},selected,5),null);
assert.equal(g.measured({...packet,entries:8},selected,5),null);
assert.equal(g.measured({...packet,state:"stale"},selected,5).bytes,undefined);

// Evaluate the actual coordinator function bodies against a fake worker
// and clock. This covers sequencing/budget only, not mounted QML input.
const source=fs.readFileSync(root+"/widgets/CredenzaFolderMeasurements.qml","utf8");
function declaration(name) {
    const start=source.indexOf("    function "+name+"(");
    const first=source.indexOf("{",start);
    let level=1,i=first+1;
    while(level) {
        if (source[i]==="{") level++;
        if (source[i]==="}") level--;
        i++;
    }
    return source.slice(start,i);
}
let now=100, starts=[], stops=0;
const batch=vm.createContext({Sizes:g, Date:{now:()=>now},generation:0,context:"listing",job:null,results:{},
    ready:true,probe:{running:false,exec(args){starts.push(args);}},
    wallLimit:{restart(){},stop(){stops++;}},Quickshell:{shellPath:s=>s}});
for(const name of ["abandon","start","finish","runNext"]) vm.runInContext(declaration(name),batch);
const many=Array.from({length:14},(_,i)=>row("Folder"+i,"d",0,50+i));
assert.equal(batch.start(many,parent,["17","13"],true),true);
assert.equal(starts.length,1);
assert.equal(batch.queue.length,11);
assert.equal(batch.total,14);
assert.ok(starts[0].includes("--max-entries=3000")&&starts[0].includes("--max-ms=1200"));
batch.job=null;batch.attempted=1;batch.leftEntries=183;now=4990;
batch.runNext();
assert.ok(starts[1].includes("--max-entries=183")&&starts[1].includes("--max-ms=110"));
batch.job=null;batch.attempted=2;batch.leftEntries=0;
batch.runNext();
assert.equal(starts.length,2);
assert.equal(batch.active,false);
assert.match(batch.notice,/12 NOT FULLY MEASURED.*LIMIT REACHED/);
assert.equal(batch.start([a],parent,["17","13"],false),true);
batch.probe.running=true;
batch.abandon("CANCEL");
assert.equal(batch.probe.running,false);
assert.equal(batch.active,false);
assert.equal(batch.queue.length,0);
assert.ok(stops>0);
console.log("SHELF_FILE_SIZE_POLICY_PASS");
assert.equal(g.resultLabel(undefined,true),"NOT MEASURED");
assert.equal(g.resultLabel({state:"error"},true),"UNAVAILABLE");
assert.equal(g.resultLabel({state:"stale"},true),"CHANGED");
assert.equal(g.resultLabel({state:"ready",bytes:0},true),"0 B");
assert.equal(g.resultLabel(totals[g.key(c)],true),"≥ 87.9 KiB");

// Automatic visible batches share the listing's remaining entry/time budget;
// canceled in-flight allowance is charged, never refunded or retried.
let autoNow=100,autoRuns=[],receipts=[];
const auto=vm.createContext({Sizes:g,Date:{now:()=>autoNow},generation:0,context:"visible-listing",job:null,results:{},mode:"",
    ready:true,probe:{running:false,exec(args){autoRuns.push(args);}},wallLimit:{restart(){},stop(){}},
    Quickshell:{shellPath:s=>s},automaticSettled:(scope,entries,ms)=>receipts.push([scope,entries,ms])});
for(const name of ["settleAutomatic","abandon","start","finish","runNext"])vm.runInContext(declaration(name),auto);
assert.equal(auto.start([a,b],parent,["17","13"],true,{entries:500,ms:400}),true);
assert.ok(autoRuns[0].includes("--max-entries=500")&&autoRuns[0].includes("--max-ms=400"));
auto.job=null;auto.leftEntries=420;auto.attempted=1;autoNow=200;auto.finish(false);
assert.deepEqual(receipts[0],["visible-listing",80,100]);
assert.equal(auto.start([a],parent,["17","13"],true,{entries:420,ms:300}),true);
autoNow=230;auto.probe.running=true;auto.abandon("SELECTION CHANGED");
assert.deepEqual(receipts[1],["visible-listing",420,30]);
auto.job=null;auto.probe.running=false;
assert.equal(auto.start([a],parent,["17","13"],false,null,true),true);
assert.ok(autoRuns[2].includes("--max-entries=20000")&&autoRuns[2].includes("--max-ms=1200"));
console.log("CREDENZA_VISIBLE_MEASUREMENT_BUDGET_PASS");

const immediate={state:"ready",path:a.path,dev:"17",ino:"21",entries:2,items:2,folders:1,limited:false,basis:"immediate"};
assert.equal(g.countLabel(g.counted(immediate,selected,2)),"2 ITEMS / 1 FOLDER");
assert.equal(g.countLabel(g.counted({...immediate,state:"partial",limited:true},selected,2)),"≥2 ITEMS / ≥1 FOLDER");
assert.equal(g.counted({...immediate,folders:3},selected,2),null);
assert.equal(g.counted({...immediate,basis:"allocated"},selected,2),null);
assert.equal(g.counted({...immediate,ino:"99"},selected,2),null);
assert.equal(g.countLabel({state:"error"}),"COUNT UNAVAILABLE");
assert.equal(g.countLabel({state:"stale"}),"COUNT CHANGED");
const visible=Array.from({length:40},(_,i)=>row("Visible"+i,"d",0,100+i));
let found={}, countJobs=g.visibleCountCandidates(visible,parent,found,0,24,null);
assert.equal(countJobs.length,12);
for(const item of countJobs)found[g.key(item)]={state:"ready",items:0,folders:0};
countJobs=g.visibleCountCandidates(visible,parent,found,0,24,visible[0]);
assert.equal(countJobs[0].name,"Visible12");
for(const item of countJobs)found[g.key(item)]={state:"ready",items:0,folders:0};
countJobs=g.visibleCountCandidates(visible,parent,found,24,40,visible[0]);
assert.equal(countJobs[0].name,"Visible24");
assert.equal(countJobs.length,12);
assert.equal(g.visibleCountCandidates(visible,parent,found,0,24,null).length,0);
const changed={...visible[0],changeExact:"179.1234567900"};
assert.equal(g.visibleCountCandidates([changed],parent,found,0,1,null)[0].name,"Visible0");
const countBatch=vm.createContext({Sizes:g,Date:{now:()=>100},generation:0,context:"listing",job:null,results:{},countResults:{},
    ready:true,probe:{running:false,exec(args){countRuns.push(args);}},wallLimit:{restart(){},stop(){}},Quickshell:{shellPath:s=>s}});
const countRuns=[];
for(const name of ["start","runNext"])vm.runInContext(declaration(name),countBatch);
assert.equal(countBatch.start(visible,parent,["17","13"],true,null,false,true),true);
assert.equal(countBatch.mode,"contents");
assert.equal(countBatch.queue.length,11);
assert.ok(countRuns[0].includes("scripts/credenza_folder_contents.py"));
assert.ok(countRuns[0].includes("--max-entries=10000")&&countRuns[0].includes("--max-ms=600"));
console.log("CREDENZA_IMMEDIATE_COUNT_VISIBLE_BACKLOG_PASS");
