const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");
const src = fs.readFileSync(path.join(__dirname, "../widgets/ApolloMixerSizePolicy.js"), "utf8");
const policy = vm.createContext({});
vm.runInContext(src.replace(/^\.pragma library\s*/, ""), policy);
test("custom resize clamps to both minimum and available output", () => {
    assert.deepEqual({...policy.clamp(300, 1000, {width: 900, height: 840})},
                     {width: 480, height: 840});
    assert.deepEqual({...policy.clamp(480, 320, {width: 350, height: 250})},
                     {width: 350, height: 250});
    assert.equal(policy.clamp(NaN, 100, {width: 900, height: 840}), null);
});
test("bottom-left drag tracks fixed right/top distances across motions", () => {
    const start = {x: 10, y: 690, height: 700};
    const bounds = {width: 1900, height: 1063};
    assert.deepEqual({...policy.drag(1000, -70, 740, start, bounds)},
                     {width: 1080, height: 750});
    assert.deepEqual({...policy.drag(1080, 10, 740, start, bounds)},
                     {width: 1080, height: 750});
});
test("only finite, bounded integer dimensions are restored", () => {
    assert.deepEqual({...policy.savedSize('{"width":880,"height":543}')},
                     {width: 880, height: 543});
    for (const s of ["[]","null",'{"width":0,"height":102}',
        '{"width":4294967295,"height":102}', '{"width":480.1,"height":320}',
        '{"width":480,"height":320,"unknown":1}', "x".repeat(161)])
        assert.equal(policy.savedSize(s), null);
});
