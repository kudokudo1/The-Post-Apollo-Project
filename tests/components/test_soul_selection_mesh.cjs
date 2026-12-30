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
// Real selected ink (not selection bounding box): concave L, disconnected
// ring with transparent hole, and unused transparent selected background.
const cw=24,ch=18,ink=new Uint8Array(cw*ch*4)
const rect=(x,y,w,h,r,g,b)=>{for(let yy=y;yy<y+h;yy++)for(let xx=x;xx<x+w;xx++)ink.set([r,g,b,255],(yy*cw+xx)*4)}
rect(2,2,3,10,255,0,0);rect(5,9,5,3,255,0,0)
rect(14,3,7,2,0,255,0);rect(14,5,2,6,0,255,0);rect(19,5,2,6,0,255,0);rect(14,11,7,2,0,255,0)
const cp=Selection.crop(ink,cw,ch,Array.from({length:ch},(_,y)=>({x:0,y,w:cw}))).payload
const plan=Mesh.planFor(cp)
assert(plan.ok&&plan.kind==='contour'&&plan.points.length!==9)
assert(Mesh.validateMesh(plan.points,plan).ok)
assert(plan.points.some(q=>q[0]===5&&q[1]===9),'concave corner is a genuine node')
assert(plan.points.some(q=>q[0]===16&&q[1]===5),'hole corner is a genuine node')
const inside=(q,t)=>t.every((i,k)=>Mesh.cross(plan.points[i],plan.points[t[(k+1)%3]],q)>=-1e-7)
assert(!plan.triangles.some(t=>inside([7,4],t)),'concave gap not triangulated')
assert(!plan.triangles.some(t=>inside([17.5,7.5],t)),'ring hole not triangulated')
assert(!plan.triangles.some(t=>inside([12,7],t)),'disconnected gap not triangulated')
const area=plan.triangles.reduce((n,t)=>n+Mesh.cross(...t.map(i=>plan.points[i]))/2,0)
assert.equal(area,ink.filter((v,i)=>i%4===3&&v>0).length,'exact alpha footprint triangulated')
const identity=Mesh.transform(cp,plan.points,cw,ch,plan)
assert(identity.ok)
const expanded=Mesh.transform(cp,plan.points.map(([x,y])=>[x*2,y*2]),cw*2,ch*2,plan);assert(expanded.ok)
const sample=(out,x,y)=>{const q=out.payload,ix=x-q.x,iy=y-q.y;if(ix<0||iy<0||ix>=q.width||iy>=q.height)return [0,0,0,0];return plain(q.rgba.slice((iy*q.width+ix)*4,(iy*q.width+ix)*4+4))}
assert.deepEqual(sample(identity,7,4),[0,0,0,0]);assert.deepEqual(sample(identity,17,7),[0,0,0,0]);assert.deepEqual(sample(expanded,35,15),[0,0,0,0])
for(let y=0;y<ch;y++)for(let x=0;x<cw;x++)assert.deepEqual(sample(identity,x,y),plain(Array.from(ink.slice((y*cw+x)*4,(y*cw+x)*4+4))))
const edited=plain(plan.points),tip=edited.findIndex(q=>q[0]===10&&q[1]===9);assert(tip>=0)
edited[tip]=[12,8]
assert(Mesh.validateMesh(edited,plan).ok)
const warpedShape=Mesh.transform(cp,edited,cw,ch,plan);assert(warpedShape.ok)
assert.deepEqual(sample(warpedShape,10,9),[255,0,0,255])
assert.deepEqual(sample(warpedShape,17,7),[0,0,0,0])
for(let y=0;y<ch;y++)for(let x=14;x<cw;x++)assert.deepEqual(sample(warpedShape,x,y),sample(identity,x,y),'disconnected component does not move')
const folded=plain(edited);folded[tip]=[2,2];assert(!Mesh.validateMesh(folded,plan).ok)
const fullRect=Selection.crop(new Uint8Array(8*6*4).fill(255),8,6,Array.from({length:6},(_,y)=>({x:0,y,w:8}))).payload
const rp=Mesh.planFor(fullRect);assert(rp.kind==='rectangle'&&rp.points.length===9)
const noisy=new Uint8Array(32*32*4);for(let y=0;y<32;y++)for(let x=0;x<32;x++)if((x+y)%2===0)noisy[(y*32+x)*4+3]=255
const np=Selection.crop(noisy,32,32,Array.from({length:32},(_,y)=>({x:0,y,w:32}))).payload
assert(!Mesh.planFor(np).ok)
console.log('SOUL_CONTOUR_MESH_PASS exact alpha area, concavity, hole, separate islands, local nonlinear influence, identity, fold and complexity refusal, rectangle legacy')
