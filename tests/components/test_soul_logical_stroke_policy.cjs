const fs=require('node:fs'),vm=require('node:vm'),assert=require('node:assert/strict');
function load(name,extra={}){const c={...extra};vm.createContext(c);vm.runInContext(fs.readFileSync('widgets/'+name+'.js','utf8').replace(/^\.(?:pragma|import).*$/gm,''),c);return c}
const Capsule=load('SoulRasterEraserPolicy'),hard=load('SoulLogicalStrokePolicy',{Capsule}),brush=load('SoulBrushDabPolicy');
const clip=[0,0,120,120],pts=[[20.2,20.3],[42.8,41.1],[55,20]],key=r=>r.map(v=>[v.x,v.y,v.w]);
assert.equal(JSON.stringify(key(hard.runs(pts,3,clip))),JSON.stringify(key(Capsule.runs(pts,3,...clip))));
const square=hard.runs([[20,20],[40,20]],4,clip,'square');
assert(square.some(r=>r.y===18&&r.x===18&&r.w===24));
const ring=hard.ring(40,40,10,6,clip);assert(!ring.some(r=>r.y===40&&r.x<=40&&r.x+r.w>40));assert(ring.some(r=>r.y===40&&r.x<35));
const poly=hard.polygon([[10,10],[20,10],[20,20],[10,20]],clip);assert.equal(poly.reduce((n,r)=>n+r.w,0),100);
assert(hard.admit([[600,600]],1000));assert(!hard.admit([[0,0],[0,1000000],[0,0]],1000));
const broad=hard.runs([[999900,999900]],50,[999800,999800,1000000,1000000]);assert(broad.length===50);
const whole=hard.runs([[20,20],[80,80]],5,clip,'square'),left=hard.runs([[20,20],[80,80]],5,[0,0,50,120],'square'),right=hard.runs([[20,20],[80,80]],5,[50,0,120,120],'square');
function pixels(r){return r.flatMap(v=>Array.from({length:v.w},(_,i)=>v.y*120+v.x+i)).sort((a,b)=>a-b)}
assert.equal(JSON.stringify(pixels(whole)),JSON.stringify(pixels(left.concat(right))));
assert.equal(brush.coverage(4.9,5,4,1,true),1);assert(brush.coverage(4.9,5,4,1,false)<1);assert.equal(brush.coverage(5.1,5,4,1,true),0);
assert(brush.coverage(3,5,1,1,true)<1&&brush.coverage(3,5,1,1,true)>0);
console.log('SOUL_LOGICAL_STROKE_POLICY_PASS');
