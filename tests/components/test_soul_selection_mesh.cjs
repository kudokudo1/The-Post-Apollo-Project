const assert=require('node:assert/strict'),fs=require('node:fs'),vm=require('node:vm'),path=require('node:path')
const load=(file,context={})=>{vm.createContext(context);vm.runInContext(fs.readFileSync(path.join(__dirname,'../../widgets',file),'utf8').replace(/^\.(pragma|import).*$/gm,''),context);return context}
const Region=load('SoulRegionPolicy.js'),Selection=load('SoulSelectionTransform.js',{Region}),Mesh=load('SoulSelectionMesh.js',{Region,Selection})
const plain=v=>JSON.parse(JSON.stringify(v))
const w=8,h=6,bytes=new Uint8Array(w*h*4)
for(let y=0;y<h;y++)for(let x=0;x<w;x++){let i=(y*w+x)*4;bytes.set([x*25,y*30,150,(x===3&&y===2)?0:128],i)}
const runs=[{x:1,y:1,w:6},{x:1,y:2,w:6},{x:1,y:3,w:4},{x:1,y:4,w:5}]
const p=Selection.crop(bytes,w,h,runs).payload
const regular=Mesh.defaultPoints(p)
assert.deepEqual(plain(regular),[[1,1],[4,1],[7,1],[1,3],[4,3],[7,3],[1,5],[4,5],[7,5]])
assert(Mesh.validateMesh(regular).ok)
assert.deepEqual(plain(Mesh.transform(p,regular,w,h).payload),plain(p))
const moved=regular.map(([x,y])=>[x+2,y+1])
const affine=Selection.transform(p,{a:1,b:0,c:0,d:1,tx:2,ty:1},12,10)
assert.deepEqual(plain(Mesh.transform(p,moved,12,10).payload),plain(affine.payload))
const stretched=regular.map(([x,y])=>[2*x,2*y])
assert.deepEqual(plain(Mesh.transform(p,stretched,16,12).payload),plain(Selection.transform(p,{a:2,b:0,c:0,d:2,tx:0,ty:0},16,12).payload))
const sheared=regular.map(([x,y])=>[x+.5*y,y])
assert.deepEqual(plain(Mesh.transform(p,sheared,16,12).payload),plain(Selection.transform(p,{a:1,b:0,c:.5,d:1,tx:0,ty:0},16,12).payload))
const warped=plain(regular);warped[4]=[5,2.5]
assert(Mesh.validateMesh(warped).ok)
const result=Mesh.transform(p,warped,12,10)
assert(result.ok&&Selection.validPayload(result.payload))
assert.notDeepEqual(plain(result.payload.rgba),plain(p.rgba))
// Every visible result pixel retains exact source RGB and alpha; never adds an invented color.
const sourceColors=new Set(Array.from({length:p.width*p.height},(_,i)=>p.rgba.slice(i*4,i*4+4).join(',')))
for(let i=0;i<result.payload.rgba.length;i+=4)assert(sourceColors.has(result.payload.rgba.slice(i,i+4).join(',')))
assert(result.payload.maskRuns.some(r=>Array.from({length:r.w},(_,i)=>result.payload.rgba[((r.y*result.payload.width+r.x+i)*4)+3]).some(a=>a===0)))
const clipped=Mesh.transform(p,regular.map(([x,y])=>[x-3,y-2]),8,8)
assert(clipped.ok&&clipped.payload.x===0&&clipped.payload.y===0)
const far={...p,x:999900,y:999900}
assert.deepEqual(plain(Mesh.transform(far,Mesh.defaultPoints(far),1000000,1000000).payload),plain(far))
const huge=regular.map(([x,y])=>[x*200,y*200])
assert.equal(Mesh.transform(p,huge,2000,2000).reason,'SELECTION_TRANSFORM_PATCH_LIMIT')
assert.equal(Mesh.transform(p,regular.map(([x,y])=>[x+100,y+100]),8,8).reason,'SELECTION_EMPTY_TRANSFORM')
for(const invalid of [[],regular.slice(0,8),regular.map((v,i)=>i===4?[NaN,2]:v),regular.map((v,i)=>i===4?regular[0]:v),regular.map((v,i)=>i===4?[-100,3]:v),regular.map(([x,y])=>[-x,y])])
 assert(!Mesh.validateMesh(invalid).ok)
const max=Selection.crop(new Uint8Array(512*512*4),512,512,Array.from({length:512},(_,y)=>({x:0,y,w:512}))).payload
const full=Mesh.transform(max,Mesh.defaultPoints(max),512,512)
assert(full.ok&&full.payload.maskRuns.length===512&&full.payload.rgba.every(x=>x===0))
console.log('SOUL_SELECTION_MESH_PASS identity/affine equivalence, nonlinear deformation, nearest exact RGBA and transparent mask, clipping, million-unit offset, fold and patch limit')
