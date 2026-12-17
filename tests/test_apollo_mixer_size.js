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
    const start = {rightDistance: 990, topDistance: 690, width: 1000, height: 700};
    const bounds = {width: 1900, height: 1063};
    assert.deepEqual({...policy.drag(990, 690, start, bounds)},
                     {width: 1000, height: 700});
    assert.deepEqual({...policy.drag(1015, 720, start, bounds)},
                     {width: 1025, height: 730});
    assert.deepEqual({...policy.drag(1040, 750, start, bounds)},
                     {width: 1050, height: 760});
    assert.deepEqual({...policy.drag(1000, 710, start, bounds)},
                     {width: 1010, height: 720});
    assert.deepEqual({...policy.drag(1500, 1180, start, bounds)},
                     {width: 1510, height: 1063});
});
test("only finite, bounded integer dimensions are restored", () => {
    assert.deepEqual({...policy.savedSize('{"width":880,"height":543}')},
                     {width: 880, height: 543});
    for (const s of ["[]","null",'{"width":0,"height":102}',
        '{"width":4294967295,"height":102}', '{"width":480.1,"height":320}',
        '{"width":480,"height":320,"unknown":1}', "x".repeat(161)])
        assert.equal(policy.savedSize(s), null);
});

test("resize gesture stays on the focused Mixer chassis and uses configured coordinates", () => {
    const owner = fs.readFileSync(path.join(__dirname,"../widgets/ApolloMixerW.qml"),"utf8");
    assert.match(owner,/if \(key !== Qt.Key_QuoteLeft\) return false/);
    assert.match(owner,/modifiers !== Qt.NoModifier/);
    assert.match(owner,/onActiveFocusChanged: if \(!activeFocus && mixer.resizeKeyHeld\)/);
    assert.match(owner,/width: mixer.resizeKeyHeld \? parent.width : 31/);
    assert.match(owner,/height: mixer.resizeKeyHeld \? 8 : 31/);
    assert.match(owner,/mapToItem\(parent, event.x, event.y\)/);
    assert.match(owner,/right: parent.width - point.x/);
    assert.match(owner,/onReleased:[\s\S]*?previewCustomResize\(point.right, point.top\)[\s\S]*?finishCustomResize\(\)/);
    assert.doesNotMatch(owner,/mapToGlobal|Qt.Key_PowerOff/);
});
