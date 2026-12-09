const {test}=require("node:test"),assert=require("node:assert/strict"),fs=require("node:fs"),path=require("node:path");
const read=f=>fs.readFileSync(path.join(__dirname,"../..",f),"utf8");
const A=new Function(read("services/tomograph/ResourceAccounting.js")+";return {normalize,read};")();
const owner={ownerId:"kill-store",resourceId:"mini-history-bank"};
const usage={...owner,processRecords:2,discontinuousRecords:1,favoriteRecords:1,numericBuffers:7,observationBuffers:1,allocatedSlots:32,occupiedSlots:8,retainedObservationObjects:1,heapBytes:null};
test("manual owner reader distinguishes unavailable from zero",()=>{
    let calls=0;
    const x=A.read(()=>{calls++;return {...owner,status:"observed",usage};});
    assert.equal(calls,1);assert.equal(x.usage.occupiedSlots,8);assert.equal(x.usage.heapBytes,null);
    assert.equal(A.read(()=>({...owner,status:"legacy-unaccounted",usage:null})).status,"legacy-unaccounted");
    assert.equal(A.read(()=>({...owner,status:"not-initialized",usage:null})).status,"not-initialized");
    assert.equal(A.read(()=>{throw Error("failure");}).usage,null);
    assert.equal(A.normalize({...owner,status:"observed",usage:{...usage,occupiedSlots:33}}).usage,null);
    assert.equal(A.normalize({...owner,status:"observed",usage:{...usage,ownerId:"other"}}).usage,null);
    assert.equal(A.normalize({...owner,status:"observed",usage:{...usage,occupiedSlots:0}}).usage.occupiedSlots,0);
});
test("resource page reads only on explicit demand",()=>{
    const w=read("widgets/TomographW.qml"),p=read("widgets/TomographResourcePane.qml"),s=read("shell.qml");
    assert.match(w,/active: root.menuOpen && root.resourcesView/);
    assert.match(p,/onLeftClicked: root.refresh\(\)/);
    assert.match(s,/resourceReader: function\(\) \{ return KillBackend.KillStore.miniHistoryResourceUsage\(\); \}/);
    assert.doesNotMatch(p,/Timer\s*\{|Process\s*\{|Component.onCompleted/);
});

test("self-accounting is bounded, read-only and distinguishes total from retained",()=>{
    const H=new Function(read("services/tomograph/ActivityHistory.js")+";return {create,append,resourceUsage};")();
    assert.equal(H.resourceUsage(null).status,"not-initialized");
    const b=H.create();
    assert.equal(H.resourceUsage(b).usage.occupiedSlots,0);
    for(let i=0;i<300;i++)H.append(b,"snapshotLoading",i%2===0,i);
    const s=H.resourceUsage(b);
    assert.equal(s.usage.allocatedSlots,256);
    assert.equal(s.usage.occupiedSlots,256);
    assert.equal(s.usage.totalRecorded,300);
    assert.equal(s.usage.overwrittenEvents,44);
    assert.equal(s.usage.observedChannels,1);
    assert.equal(s.usage.heapBytes,null);
    s.usage.occupiedSlots=0;
    assert.equal(H.resourceUsage(b).usage.occupiedSlots,256);
    assert.match(read("widgets/TomographW.qml"),/selfReader: function\(\) \{ return History.resourceUsage\(root.activityBank\); \}/);
});
