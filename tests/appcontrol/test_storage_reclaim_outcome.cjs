const assert=require("node:assert/strict");
const fs=require("node:fs");
const path=require("node:path");
const vm=require("node:vm");
const {test}=require("node:test");
const root=path.resolve(__dirname,"../..");
const source=fs.readFileSync(path.join(root,"services/storage/StorageReclaim.qml"),"utf8");
const control=fs.readFileSync(path.join(root,"widgets/cpuplus/CpuPlusStorageReclaimControl.qml"),"utf8");
const finish=source.match(/function finish\(\) \{([\s\S]*?)\n    \}\n    Timer/);
assert.ok(finish,"actual QML completion owner");
const fsid="aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee";
function evaluate(receipt,exit=0){
    const ctx={outputDone:true,exitDone:true,output:JSON.stringify(receipt),exitCode:exit,targetFsid:fsid,targetMountId:71,
        validCount:n=>Number.isSafeInteger(n)&&n>=0,bytes:n=>String(n)+" B",
        feedback:"",capacityOutcome:"",busy:true,TimeSettings:{externalSystemAuthBusy:true},revision:0};
    vm.runInNewContext("function finish(){"+finish[1]+"\n} finish();",ctx);
    assert.equal(ctx.busy,false);
    assert.equal(ctx.TimeSettings.externalSystemAuthBusy,false);
    assert.equal(ctx.revision,1);
    return ctx;
}
function receipt(before,after,completed=1){
    const delta=after-before;
    return {version:2,state:"completed",fsid,mountId:71,beforeBytes:before,afterBytes:after,deltaBytes:delta,
            capacityOutcome:delta>0?"gained":delta<0?"decreased":"no-change",dataUsedBytes:32768,
            expectedGroups:completed,consideredGroups:3,completedGroups:completed};
}
test("positive physical capacity independently classified",()=>{
    const r=evaluate(receipt(100,200));
    assert.equal(r.capacityOutcome,"gained");
    assert.match(r.feedback,/UNALLOCATED GAINED \+100 B/);
    assert.match(r.feedback,/100 B → 200 B/);
});
test("one completed group can consume physical unallocated space",()=>{
    const r=evaluate(receipt(8027897856,7163871232));
    assert.equal(r.capacityOutcome,"decreased");
    assert.match(r.feedback,/GROUPS PROCESSED.*UNALLOCATED DECREASED -864026624 B/);
    assert.match(r.feedback,/NO AUTOMATIC RETRY/);
    assert.match(control,/capacityOutcome==="decreased" \? Colors\.red/);
});
test("no progress is not capacity gained",()=>{
    const r=evaluate(receipt(100,100,0));
    assert.equal(r.capacityOutcome,"no-change");
    assert.match(r.feedback,/NO UNALLOCATED SPACE GAINED/);
});
test("zero data pool refusal and receipt version compatibility",()=>{
    const r=evaluate({version:2,state:"empty-data-pool",dataUsedBytes:0,unallocatedBytes:8027897856},1);
    assert.equal(r.capacityOutcome,"refused");
    assert.match(r.feedback,/NOT STARTED/);
    assert.match(r.feedback,/KERNEL MAY ALLOCATE/);
    const old=evaluate({...receipt(1,2),version:1});
    assert.match(old.feedback,/NOT VERIFIED/);
    assert.match(source,/r==\{'version':2,'state':'ready'\}/);
});
test("forged delta, state or volume is refused; no retry",()=>{
    for(const altered of [
        {...receipt(1,2),deltaBytes:-1},
        {...receipt(1,2),capacityOutcome:"decreased"},
        {...receipt(1,2),mountId:72},
        {...receipt(1,2),dataUsedBytes:0}
    ]){
        const r=evaluate(altered);
        assert.equal(r.capacityOutcome,"");
        assert.match(r.feedback,/NOT VERIFIED/);
        assert.match(r.feedback,/NO AUTO RETRY/);
    }
    assert.doesNotMatch(finish[1],/operation\.exec|agentReady|press\(/);
});
