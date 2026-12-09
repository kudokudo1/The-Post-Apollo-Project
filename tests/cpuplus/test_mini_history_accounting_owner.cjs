const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const test = require("node:test");
const read = name => fs.readFileSync(path.join(__dirname,"../../services/kill",name),"utf8");
const source = read("TaskGraphController.qml");
const match = source.match(/    function miniHistoryResourceUsage\(\) \{[\s\S]*?\n    \}/);
assert.ok(match);
const call = new Function("sharedMiniController","circularMiniEnabled","miniHistoryBank","MiniBank",match[0]+"\nreturn miniHistoryResourceUsage();");
test("unavailable modes do not scan or fabricate zero usage", () => {
    const bank = {resourceUsage(){throw new Error("unexpected scan");}};
    assert.equal(call(null,false,{},bank).status,"legacy-unaccounted");
    assert.equal(call(null,true,null,bank).status,"not-initialized");
    assert.equal(call(null,true,null,bank).usage,null);
});
test("one explicit owner scan, recipient delegates", () => {
    let scans=0;
    const usage={allocatedSlots:32,heapBytes:null};
    const bank={resourceUsage(){scans++;return {...usage};}};
    const observed=call(null,true,{},bank);
    assert.equal(observed.status,"observed");
    assert.deepEqual(observed.usage,usage);
    assert.equal(scans,1);
    assert.equal(call({miniHistoryResourceUsage:()=>observed},true,{},bank),observed);
    assert.equal(scans,1);
});
test("KillStore delegates explicitly to primary graph", () => {
    assert.match(read("KillStore.qml"),/function miniHistoryResourceUsage\(\) \{\s*return graph\.miniHistoryResourceUsage\(\);\s*\}/);
});
