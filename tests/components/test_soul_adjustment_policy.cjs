const assert=require("node:assert/strict"),A=require("../../widgets/SoulAdjustmentPolicy.js");
const d=A.defaults(),rgba=new Uint8Array([255,0,0,127,0,0,0,0,100,100,100,255]);
assert(A.apply(rgba,{...d,hue:120},1));assert.deepEqual([...rgba],[0,255,0,127,0,0,0,0,100,100,100,255]);
assert(A.apply(rgba,{...d,saturation:-100},.5));assert.deepEqual([...rgba],[128,255,128,127,0,0,0,0,100,100,100,255]);
assert(A.apply(rgba,{...d,brightness:20},1));assert.deepEqual([...rgba],[179,255,179,127,0,0,0,0,151,151,151,255]);
assert(A.apply(rgba,{...d,contrast:-100},1));assert.deepEqual([...rgba],[128,128,128,127,0,0,0,0,128,128,128,255]);
assert(!A.apply(rgba,{...d,hue:181},1));
assert(A.validLayer({storageType:"adjustment",adjustment:d,content:[],clipBaseId:"layer-1"}));
assert(!A.validLayer({storageType:"adjustment",adjustment:d,content:[],clipBaseId:"invalid"}));
assert(A.validLayer({storageType:"adjustment",adjustment:d,content:[]}));
assert(!A.validLayer({adjustment:d,content:[]}));
console.log("SOUL_ADJUSTMENT_POLICY_PASS alpha, exact HSV channels, opacity and typed refusal");

const base=new Uint8Array([255,0,0,127,255,0,0,127,255,0,0,127]),mask=new Uint8Array([0,0,0,255,128,128,128,255,255,255,255,255]);
assert(A.apply(base,{...d,hue:120},1,mask));assert.deepEqual([...base],[255,0,0,127,127,128,0,127,0,255,0,127]);
const prior=base.slice();mask[0]=2;assert(!A.apply(base,{...d,hue:120},1,mask));assert.deepEqual(base,prior);
console.log("SOUL_ADJUSTMENT_MASK_POLICY_PASS grayscale weights preserve destination alpha and malformed refusal");
