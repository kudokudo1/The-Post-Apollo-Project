const assert=require('node:assert/strict'),fs=require('node:fs'),vm=require('node:vm'),path=require('node:path')
const source=name=>fs.readFileSync(path.join(__dirname,'../../widgets',name),'utf8').replace(/^\.(pragma|import).*$/gm,'')
const Region={};vm.createContext(Region);vm.runInContext(source('SoulRegionPolicy.js'),Region)
const T={Region};vm.createContext(T);vm.runInContext(source('SoulSelectionTransform.js'),T)
const plain=v=>JSON.parse(JSON.stringify(v))
const rgba=Array.from({length:16},(_,i)=>[i,100,200,128]).flat()
rgba.splice(5*4,4,255,255,255,0)
const runs=[{x:1,y:1,w:2},{x:1,y:2,w:1}]
let r=T.crop(rgba,4,4,runs)
assert(r.ok);let p=r.payload
assert(T.validPayload(p));assert.deepEqual([p.x,p.y,p.width,p.height],[1,1,2,2])
assert.deepEqual(plain(p.rgba),[0,0,0,0,6,100,200,128,9,100,200,128,0,0,0,0])
assert.deepEqual(plain(T.boardRuns(p).runs),runs)
const mat=(a,b,c,d,tx,ty)=>({a,b,c,d,tx,ty})
assert.deepEqual(plain(T.transform(p,mat(1,0,0,1,0,0),4,4).payload),plain(p))
let move=T.transform(p,mat(1,0,0,1,1,0),4,4).payload
assert.deepEqual([move.x,move.y],[2,1]);assert.deepEqual(plain(move.rgba),plain(p.rgba))
let rotate=T.transform(p,mat(0,1,-1,0,4,0),4,4).payload
assert.deepEqual([rotate.x,rotate.y,rotate.width,rotate.height],[1,1,2,2])
assert.deepEqual(plain(rotate.rgba),[9,100,200,128,0,0,0,0,0,0,0,0,6,100,200,128])
assert.deepEqual(plain(rotate.maskRuns),[{x:0,y:0,w:2},{x:1,y:1,w:1}])
let scale=T.transform(p,mat(2,0,0,2,0,0),8,8).payload
assert.deepEqual([scale.x,scale.y,scale.width,scale.height],[2,2,4,4]);assert.equal(Region.finish(4,4,scale.maskRuns).pixels,12)
let mirror=T.transform(p,mat(-1,0,0,1,4,0),4,4).payload
assert.deepEqual(plain(mirror.rgba),[6,100,200,128,0,0,0,0,0,0,0,0,9,100,200,128])
let clipped=T.transform(p,mat(1,0,0,1,-2,0),4,4).payload
assert.deepEqual([clipped.x,clipped.y,clipped.width,clipped.height],[0,1,1,1])
assert.deepEqual(plain(clipped.rgba),[6,100,200,128])
assert(T.transform(p,mat(1,.4,.5,1,0,0),8,8).ok)
assert.equal(T.transform(p,mat(0,0,0,0,0,0),4,4).reason,'SELECTION_SINGULAR_MATRIX')
assert.equal(T.transform(p,mat(1,0,0,1,10,10),4,4).reason,'SELECTION_EMPTY_TRANSFORM')
assert.equal(T.crop([],1000000,1000000,[]).reason,'SELECTION_BOARD_LIMIT')
assert(!T.validPayload({...p,rgba:rgba}));assert(!T.validPayload({...p,rgba:[...p.rgba.slice(0,12),4,0,0,0]}))
assert(T.validPayload({...p,x:512}));assert(!T.validPayload({...p,x:999999}));assert(!T.validPayload({...p,maskRuns:[{x:1,y:0,w:1}]}))
assert(T.validPayload(JSON.parse(JSON.stringify(p))))
const full=T.crop(new Uint8Array(512*512*4),512,512,Array.from({length:512},(_,y)=>({x:0,y,w:512}))).payload
assert(T.validPayload(full));assert.equal(T.transform(full,mat(-1,0,0,1,512,0),512,512).payload.maskRuns.length,512)
const distant={...p,x:998000,y:998000}
assert(T.validPayload(distant))
const far=T.transform(distant,mat(1,0,0,1,100,100),1000000,1000000)
assert(far.ok);assert.deepEqual([far.payload.x,far.payload.y],[998100,998100]);assert.deepEqual(plain(far.payload.rgba),plain(p.rgba))
assert.equal(T.transform(p,mat(512,0,0,512,0,0),1000000,1000000).reason,'SELECTION_TRANSFORM_PATCH_LIMIT')
console.log('SOUL_SELECTION_TRANSFORM_PASS identity translation rotation scale mirror shear clip exact RGBA/alpha independent mask strict bounds and max-board')
let encoded=T.encodeRasterRuns(p)
assert(encoded.ok);assert.deepEqual(plain(encoded.runs),[{x:1,y:0,w:1,r:6,g:100,b:200,a:128},{x:0,y:1,w:1,r:9,g:100,b:200,a:128}])
assert.deepEqual(plain(T.decodeRasterRuns(p.width,p.height,encoded.runs).rgba),plain(p.rgba))
assert.deepEqual(plain(T.encodeRasterRuns(full).runs),[])
const equal=T.crop([1,2,3,4,1,2,3,4,1,2,3,5],3,1,[{x:0,y:0,w:3}]).payload
assert.deepEqual(plain(T.encodeRasterRuns(equal).runs),[{x:0,y:0,w:2,r:1,g:2,b:3,a:4},{x:2,y:0,w:1,r:1,g:2,b:3,a:5}])
assert(!T.validRasterRuns(3,1,[{x:0,y:0,w:1,r:1,g:2,b:3,a:4},{x:1,y:0,w:1,r:1,g:2,b:3,a:4}]))
assert(!T.validRasterRuns(3,1,[{x:0,y:0,w:3,r:1,g:2,b:3,a:4},{x:2,y:0,w:1,r:5,g:2,b:3,a:4}]))
assert(!T.validRasterRuns(3,1,[{x:0,y:0,w:1,r:1,g:2,b:3,a:0}]))
assert(!T.validRasterRuns(3,1,[{x:0,y:0,w:1,r:256,g:2,b:3,a:4}]))
assert(!T.validRasterRuns(3,1,[{x:0,y:0,w:1,r:1,g:2,b:3,a:4,secret:1}]))
const noise=new Uint8Array(512*512*4)
for(let i=0;i<noise.length;i+=4){noise[i]=(i/4)%2?0:255;noise[i+3]=255}
const dense=T.crop(noise,512,512,Array.from({length:512},(_,y)=>({x:0,y,w:512}))).payload
assert.equal(T.encodeRasterRuns(dense).reason,'SELECTION_RASTER_RUN_LIMIT')
console.log('SOUL_RASTER_RUN_PASS exact compact color runs, alpha transparency, canonical validation and complexity refusal')
