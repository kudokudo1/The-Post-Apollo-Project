const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const test = require("node:test");
const root = path.join(__dirname, "../../services/system");
const read = name => fs.readFileSync(path.join(root,name),"utf8");
const Ring = new Function(read("CircularHistory.js")+"\nreturn {create,append,clear,snapshot};")();
const B = new Function("Ring",read("MiniHistoryBank.js").replace(/^\.import.*$/m,"")+"\nreturn {create,appendBatch,resourceUsage};")(Ring);
const row = {pid:10,startTicks:20,comm:"test"};
function sample(r, t) {
    return {...r,values:{cpu:5,mem:6,io:7,age:8,combined:9},
        observations:{"memory.process.rss":{value:100,startUs:t,endUs:t+1,clock:"monotonic",windowMs:null,quality:"observed"}}};
}
test("counts allocated and occupied slots independently, including cleared observation objects", () => {
    const bank=B.create(4);
    B.appendBatch(bank,[row],[sample(row,1)],[],1);
    const a=B.resourceUsage(bank);
    assert.equal(a.allocatedSlots,32);
    assert.equal(a.occupiedSlots,8);
    assert.equal(a.numericBuffers,7);
    assert.equal(a.observationBuffers,1);
    assert.equal(a.retainedObservationObjects,1);
    assert.equal(a.heapBytes,null);
    B.appendBatch(bank,[row],[],[],2);
    const gap=B.resourceUsage(bank);
    assert.equal(gap.allocatedSlots,28);
    assert.equal(gap.occupiedSlots,0);
    assert.equal(gap.retainedObservationObjects,1);
    B.appendBatch(bank,[],[],[row],3);
    assert.equal(B.resourceUsage(bank).discontinuousRecords,1);
    B.appendBatch(bank,[],[],[],4);
    assert.equal(B.resourceUsage(bank).allocatedSlots,0);
});
test("wrap and PID reuse preserve exact ownership and do not retain obsolete records", () => {
    const bank=B.create(4);
    for(let n=1;n<=1000;n++) B.appendBatch(bank,[row],[sample(row,n*2)],[],n);
    const a=B.resourceUsage(bank);
    assert.equal(a.allocatedSlots,32);
    assert.equal(a.occupiedSlots,32);
    assert.equal(a.retainedObservationObjects,4);
    const replacement={...row,startTicks:21};
    B.appendBatch(bank,[replacement],[sample(replacement,2002)],[],1001);
    const b=B.resourceUsage(bank);
    assert.equal(b.processRecords,1);
    assert.equal(b.retainedObservationObjects,1);
    assert.equal(b.occupiedSlots,11); // favorite aggregate retains four samples, process has seven
});
test("reader does not mutate bank or retain its returned summary", () => {
    const bank=B.create(4);
    B.appendBatch(bank,[row],[sample(row,1)],[],1);
    const before=JSON.stringify(bank);
    B.resourceUsage(bank).allocatedSlots=999;
    assert.equal(JSON.stringify(bank),before);
    assert.equal(B.resourceUsage(bank).allocatedSlots,32);
});
