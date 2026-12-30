const fs=require('node:fs'),vm=require('node:vm'),assert=require('node:assert/strict'),path=require('node:path')
const load=(n,c={})=>{vm.createContext(c);vm.runInContext(fs.readFileSync(path.join(__dirname,'../../widgets',n),'utf8').replace(/^\.(pragma|import).*$/gm,''),c);return c}
const R=load('SoulRegionPolicy.js'),B=load('SoulBlendBrushPolicy.js',{Region:R}),plain=v=>JSON.parse(JSON.stringify(v))
const w=24,h=12
const make=fn=>Uint8Array.from(Array.from({length:w*h},(_,i)=>fn(i%w,Math.floor(i/w))).flat())
const get=(rgba,x,y)=>Array.from(rgba.slice((y*w+x)*4,(y*w+x)*4+4))
const source=make((x,y)=>x<9?[255,0,0,255]:[0,0,255,0]) // hidden blue must not bleed
const pathA=[[5.5,5.5],[18.5,5.5]],pathB=[[5.5,5.5],[8.5,5.5],[12.5,5.5],[18.5,5.5]]
let result=B.smudge(source,w,h,pathA,3,100)
assert(result.ok&&R.validRuns(w,h,result.changedRuns))
assert.deepEqual(plain(result),plain(B.smudge(source,w,h,pathB,3,100))) // event segmentation invariant
assert.deepEqual(plain(result),plain(B.smudge(source,w,h,pathA,3,100))) // deterministic repeat
assert(get(result.rgba,10,5)[3]>0);assert.equal(get(result.rgba,10,5)[0],255);assert.equal(get(result.rgba,10,5)[2],0)
assert(get(result.rgba,8,5)[3]<255) // α mixing carries opaque pigment into clear territory
assert(get(result.rgba,14,5)[3]>0) // actual transport beyond boundary
for(let y=0;y<h;y++)for(let x=0;x<w;x++){
 const changed=JSON.stringify(get(source,x,y))!==JSON.stringify(get(result.rgba,x,y))
 assert.equal(R.contains(result.changedRuns,x,y),changed)
 if(y===0||y===11||x===0||x===23)assert(!changed)
}
const translucent=make((x,y)=>x<9?[255,20,0,128]:[0,0,255,0])
result=B.smudge(translucent,w,h,pathA,3,80)
assert(result.ok);assert(get(result.rgba,11,5)[3]>0&&get(result.rgba,11,5)[3]<128)
assert.equal(get(result.rgba,11,5)[0],255);assert.equal(get(result.rgba,11,5)[2],0)
const mixed=make(x=>x<9?[255,0,0,255]:[0,0,255,255])
let strong=B.smudge(mixed,w,h,pathA,3,100),light=B.smudge(mixed,w,h,pathA,3,10)
assert(get(strong.rgba,11,5)[0]>get(light.rgba,11,5)[0])
assert(get(strong.rgba,11,5)[0]>0&&get(strong.rgba,11,5)[2]>0&&get(strong.rgba,11,5)[3]===255)
const reverse=B.smudge(mixed,w,h,pathA.slice().reverse(),3,100)
assert(get(reverse.rgba,7,5)[2]>0)
assert.notDeepEqual(plain(strong.rgba),plain(reverse.rgba))
for(let x=0;x<w;x++)assert.equal(get(reverse.rgba,x,0)[3],255)
let uniform=make(()=>[20,40,60,128]);assert.deepEqual(plain(B.smudge(uniform,w,h,pathA,3,100).changedRuns),[])
assert.deepEqual(plain(B.smudge(source,w,h,pathA,3,0).rgba),Array.from(source))
assert.deepEqual(plain(B.smudge(source,w,h,[pathA[0]],3,100).changedRuns),[])
assert(B.smudge(source,w,h,pathA,.5,100).ok)
assert.equal(B.smudge(source,w,h,[[0,0],[-1,4]],3,100).reason,'BLEND_INVALID_PATH')
assert.equal(B.smudge(source,w,h,pathA,0,100).reason,'BLEND_INVALID_BRUSH')
assert.equal(B.smudge(source,w,h,pathA,3,101).reason,'BLEND_INVALID_BRUSH')
assert.equal(B.smudge([],1000000,1000000,pathA,3,100).reason,'BLEND_TILE_LIMIT')
let zig=Array.from({length:300},(_,i)=>[i%2?512:0,256])
assert.equal(B.smudge(new Uint8Array(512*512*4),512,512,zig,128,100).reason,'BLEND_OPERATION_LIMIT')
console.log('SOUL_BLEND_BRUSH_POLICY_PASS canonical exact changed mask, premultiplied alpha, directional pigment transport, no hidden RGB/outside mutation, segmentation invariance and bounded refusal')
