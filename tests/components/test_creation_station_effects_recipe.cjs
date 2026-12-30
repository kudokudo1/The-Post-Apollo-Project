const test=require("node:test"),assert=require("node:assert/strict");
const E=require("../../widgets/CreationStationEffectsRecipe.js");
test("independent bounded composition",()=>{
 const original=E.initial();let v=E.edit(original,"flash","enabled",true);v=E.edit(v,"glitter","enabled",true);
 assert.equal(original.flash.enabled,false);assert.equal(v.glow.opacity,550);assert.equal(E.edit(v,"flash","opacity",701),null);
 assert.equal(E.edit(v,"glitter","count",11),null);assert.equal(E.edit(v,"glow","color","#aabbcc").glow.color,"#AABBCC");
 assert.equal(E.edit(v,"glow","extra",2),null);assert.equal(E.valid({...v,extra:true}),false);
});
test("one bounded local pulse and combined sampling",()=>{
 let v=E.initial();v=E.edit(v,"flash","enabled",true);v=E.edit(v,"glitter","enabled",true);
 assert.deepEqual(E.sample(v,0),{glow:.55,flash:0,glitter:0});assert.ok(E.sample(v,150).flash>0&&E.sample(v,150).glitter>0);
 assert.deepEqual(E.sample(v,650),{glow:.55,flash:0,glitter:0});assert.equal(E.duration(v),650);
});
