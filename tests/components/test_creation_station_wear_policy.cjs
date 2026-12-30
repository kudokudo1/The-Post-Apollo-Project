const fs=require("fs"),path=require("path"),vm=require("vm"),test=require("node:test"),assert=require("node:assert/strict");
const ctx={};vm.createContext(ctx);
vm.runInContext(fs.readFileSync(path.resolve(__dirname,"../../widgets/CreationStationWearPolicy.js"),"utf8").replace(/^\.pragma library\s*/,""),ctx);
const q=x=>JSON.parse(JSON.stringify(x));
test("wear deterministic, bounded and local; hover not represented",()=>{
    const config=ctx.recipe("plastic"),empty=ctx.blank();
    assert.equal(empty.length,384);assert.equal(ctx.total(empty),0);
    const a=ctx.stroke(empty,config,.2,.25,1),b=ctx.stroke(empty,config,.2,.25,1);
    assert.deepEqual(q(a),q(b));assert.equal(ctx.total(empty),0);
    assert.ok(ctx.sample(a,.2,.25)>0);assert.equal(ctx.sample(a,.8,.8),0);
    let full=a;for(let i=0;i<100;i++)full=ctx.stroke(full,config,.2,.25,1);
    assert.equal(ctx.peak(full),1);assert.equal(ctx.sample(full,.8,.8),0);
    assert.ok(ctx.affected(full)<ctx.columns*ctx.rows);
});
test("rubbing traverses only path; recovery independent of recipe",()=>{
    const config=ctx.recipe("fur"),empty=ctx.blank();
    const worn=ctx.rub(empty,config,.2,.25,.7,.25);
    assert.ok(ctx.sample(worn,.5,.25)>0);assert.equal(ctx.sample(worn,.5,.8),0);
    assert.ok(ctx.total(ctx.recover(worn,config))<ctx.total(worn));
    assert.deepEqual(q(ctx.rub(worn,config,.5,.5,.5001,.5001)),q(worn));
    assert.equal(config.response,"thin");assert.equal(ctx.recipe("plastic").response,"lighten");
});
test("invalid and unbounded recipes or exposure refused",()=>{
    const config=ctx.recipe("plastic"),empty=ctx.blank();
    assert.equal(ctx.stroke(empty,config,NaN,.5,1),null);
    assert.equal(ctx.stroke(empty,config,-1,.5,1),null);
    assert.equal(ctx.stroke([],config,.5,.5,1),null);
    assert.equal(ctx.stroke(empty,{...config,radius:99},.5,.5,1),null);
    assert.equal(ctx.stroke(empty,{...config,path:"private"},.5,.5,1),null);
    assert.equal(ctx.validRecipe({...config,response:"thin"}),false);
});
