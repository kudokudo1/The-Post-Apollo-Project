const assert = require("node:assert/strict");
const fs = require("node:fs"), path = require("node:path"), vm = require("node:vm");
const root=path.resolve(__dirname,"../../widgets");
const source=fs.readFileSync(path.join(root,"MediaDeckUtilityCaps.js"),"utf8").replace(/^\.pragma library/,"");
const model=vm.runInNewContext(source+"\n({makeCaps,defaultOrder,takeOrSwap,octaveAfter,noteLabel});");
for(const layout of ["op-xy","op1"]) {
    const caps=model.makeCaps(layout);
    assert.equal(new Set(caps.map(cap=>cap.label)).size,32);
    assert.equal(caps.filter(cap=>cap.family==="step").length,16);
    for (let from=0;from<32;from++) for (let to=0;to<32;to++) {
        const initial=model.defaultOrder(), lift=model.takeOrSwap(initial,null,from);
        assert.equal(lift.order[from],null);
        assert.equal(lift.held.id,from);
        const swap=model.takeOrSwap(lift.order,lift.held,to);
        assert.equal(swap.order[to],from);
        assert.equal(swap.order[from],to);
        assert.equal(new Set(swap.order).size,32);
        assert.equal(swap.held,null);
        assert.equal(initial[from],from);
    }
    const lift=model.takeOrSwap(model.defaultOrder(),null,27);
    const swapped=model.takeOrSwap(lift.order,lift.held,7);
    assert.equal(caps[swapped.order[7]].label,"OCT+");
    assert.equal(model.octaveAfter(caps[swapped.order[7]],0),1);
    assert.equal(model.octaveAfter(caps[swapped.order[7]],2),2);
    assert.equal(model.octaveAfter(caps[25],1),1,"STOP remains visual");
    assert.equal(model.octaveAfter(caps[28],2),0,"HOME resets");
    assert.equal(model.noteLabel(0,false,1),"F4");
    assert.equal(model.noteLabel(0,false,0),"F3");
}
const keyboard=fs.readFileSync(path.join(root,"MediaDeckKeyboardPreview.qml"),"utf8");
assert.match(keyboard,/UtilityCaps\.octaveAfter\(cap,previewOctave\)/);
for(const expr of ["slotIndex: index","slotIndex: 4+index","slotIndex: 6+index","slotIndex: 23+index"])
    assert.ok(keyboard.includes(expr));
console.log("PX-1/PX-2 named utility caps: lift, swap, cancel and transferred octave behavior");
