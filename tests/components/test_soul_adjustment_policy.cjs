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

const levels={...A.defaultsFor("levels"),inputBlack:64,inputWhite:192,gamma:200,outputBlack:16,outputWhite:240};
const levelsPixel=new Uint8Array([64,96,192,117,128,128,128,0]);
assert(A.apply(levelsPixel,levels,1));assert.deepEqual([...levelsPixel],[16,128,240,117,128,128,128,0]);
const curves={...A.defaultsFor("curves"),points:[255,191,127,63,0]};
const curvePixel=new Uint8Array([0,64,255,120,25,50,80,0]);
assert(A.apply(curvePixel,curves,.5));assert.deepEqual([...curvePixel],[128,128,128,120,25,50,80,0]);
const bw={...A.defaultsFor("black-white")};
const bwPixel=new Uint8Array([255,0,0,127,0,255,0,200,0,0,255,255]);
assert(A.apply(bwPixel,bw,1));assert.deepEqual([...bwPixel],[54,54,54,127,184,184,184,200,18,18,18,255]);
for(const wrong of [{...levels,inputBlack:192},{...levels,gamma:0},{...levels,outputBlack:241},{...curves,points:[0,64,128,192]},{...curves,points:[0,64,128,192,256]},{...bw,red:0,green:0,blue:0},{...bw,green:true},{...bw,unexpected:1}]){
  assert(!A.valid(wrong));let a=levelsPixel.slice();assert(!A.apply(a,wrong,1));assert.deepEqual(a,levelsPixel);
}
const muted=new Uint8Array([0,0,255,99]);assert(A.apply(muted,bw,1,new Uint8Array([128,128,128,255])));assert.deepEqual([...muted],[9,9,136,99]);
console.log("SOUL_CORRECTION_V2_POLICY_PASS Levels gamma/black-white, Curves interpolation, weighted B&W, masks and exact alpha");
