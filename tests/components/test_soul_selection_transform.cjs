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
assert(!T.validPayload({...p,x:512}));assert(!T.validPayload({...p,maskRuns:[{x:1,y:0,w:1}]}))
assert(T.validPayload(JSON.parse(JSON.stringify(p))))
const full=T.crop(new Uint8Array(512*512*4),512,512,Array.from({length:512},(_,y)=>({x:0,y,w:512}))).payload
assert(T.validPayload(full));assert.equal(T.transform(full,mat(-1,0,0,1,512,0),512,512).payload.maskRuns.length,512)
console.log('SOUL_SELECTION_TRANSFORM_PASS identity translation rotation scale mirror shear clip exact RGBA/alpha independent mask strict bounds and max-board')
