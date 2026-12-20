const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");

test("geometry publication preserves the snapshot until a typed socket or owner actually changes", () => {
    const source = fs.readFileSync(path.join(__dirname,"../../widgets/MediaDeckVisualPatchRegistry.qml"),"utf8");
    const method = source.slice(source.indexOf("    function publishGeometry("),source.indexOf("    // Audio uses"));
    const owner = {}, point = { x: 4, y: 11 }, axis = { x: 1, y: 0 };
    const first = [{id:"px6:patch-in",point,visible:true,role:"in",coverProvider:owner,
        coveredContact:{point,axis},audioEpoch:"original"}];
    const ctx = vm.createContext({ rows:first });
    const publish = vm.runInContext("(" + method.trim() + ")",ctx);
    publish([{...first[0], coveredContact:{point,axis}}]);
    assert.equal(ctx.rows,first);
    const hidden = [{...first[0], visible:false}];
    publish(hidden);
    assert.equal(ctx.rows,hidden);
    const covered = [{...hidden[0], coveredContact:{point:{x:5,y:11},axis}}];
    publish(covered);
    assert.equal(ctx.rows,covered);
    const changed = [{...covered[0], audioEpoch:"updated"}];
    publish(changed);
    assert.equal(ctx.rows,changed);
    const otherOwner = [{...changed[0], coverProvider:{}}];
    publish(otherOwner);
    assert.equal(ctx.rows,otherOwner);
    publish([]);
    assert.equal(ctx.rows.length,0);
});
