const fs=require("node:fs"),vm=require("node:vm"),assert=require("node:assert/strict");
function load(path,extra={}){const c={...extra};vm.runInNewContext(fs.readFileSync(path,"utf8").replace(/^\s*\.(?:pragma|import).*$/gm,""),c);return c;}
const S=load("widgets/SoulSparseRegionPolicy.js"),P=load("widgets/SoulLayerSelectionPolicy.js",{Sparse:S});
function sample(mode,w,h,fn){
 const j=P.start(w,h,mode);assert.equal(j.state,"sampling");
 while(j.state==="sampling"){
  const t=P.next(j),rgba=new Uint8Array(t.width*t.height*4);
  for(let y=0;y<t.height;y++)for(let x=0;x<t.width;x++)rgba.set(fn(t.x+x,t.y+y),(y*t.width+x)*4);
  assert(P.accept(j,t,rgba),j.reason);
 }
 return P.result(j);
}
const fn=(x,y)=>y===2&&x>=510&&x<=514?[255,0,0,128]:y===3&&x>=510&&x<=514?[255,255,255,255]:y===4&&x===512?[0,0,0,0]:[0,0,0,0];
let v=sample("opacity",1026,8,fn);
assert.equal(v.pixels,10);assert.equal(JSON.stringify(v.runs),JSON.stringify([{x:510,y:2,w:5},{x:510,y:3,w:5}]));
v=sample("brightness",1026,8,fn);assert.equal(v.pixels,5);assert.equal(v.runs.length,1);
assert(P.capacity(2480,3508));assert(!P.capacity(1000000,1000000));
let j=P.start(520,10,"opacity"),t=P.next(j);assert(!P.accept(j,{...t,x:1},new Uint8Array(t.width*t.height*4)));assert.equal(P.result(j).ok,false);
j=P.start(520,10,"opacity");t=P.next(j);assert(P.accept(j,t,new Uint8Array(t.width*t.height*4)));P.cancel(j);assert.equal(P.result(j).ok,false);
assert.equal(sample("opacity",32,32,()=>[0,0,0,0]).pixels,0);
console.log("SOUL_LAYER_SELECTION_POLICY_PASS exact darkness/alpha, white and transparent discrimination, tile seam, refusal and cancellation");
