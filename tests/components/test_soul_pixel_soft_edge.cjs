const fs=require('node:fs'),vm=require('node:vm'),assert=require('node:assert/strict');const c={};vm.createContext(c);vm.runInContext(fs.readFileSync('widgets/SoulPixelBrushPolicy.js','utf8').replace(/^\.pragma library\s*/,''),c);
function cells(r){const m=new Map();for(const q of r)for(let x=q.x;x<q.x+q.w;x++){const k=x+':'+q.y;assert(!m.has(k),'nonoverlap');m.set(k,q.alpha??255)}return m}
for(const size of [1,2,3]){const r=c.softRuns([[10,10]],size),m=cells(r),core=cells(c.runs([[10,10]],size));assert.equal(m.size,(size+2)**2);for(const k of core.keys())assert.equal(m.get(k),255);assert.equal([...m.values()].filter(v=>v===64).length,4*size);assert.equal([...m.values()].filter(v=>v===32).length,4);}
const a=cells(c.softRuns([[10,10],[15,15]],3)),z=cells(c.softRuns([[10,10],[15,15],[10,10]],3));assert.deepEqual([...a].sort(),[...z].sort());
assert(!c.softRuns([[0,0],[8192,0]],1));assert(c.runs([[0,0],[8192,0]],1));
console.log("SOUL_PIXEL_SOFT_EDGE_POLICY_PASS");
