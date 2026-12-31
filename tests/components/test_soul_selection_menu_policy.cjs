const fs=require("node:fs"),vm=require("node:vm"),assert=require("node:assert/strict");
function load(path,extra={}){const ctx={...extra};vm.runInNewContext(fs.readFileSync(path,"utf8").replace(/^\s*\.(?:pragma|import).*$/gm,""),ctx);return ctx;}
const S=load("widgets/SoulSparseRegionPolicy.js"),P=load("widgets/SoulSelectionMenuPolicy.js",{Sparse:S});
function keys(r){assert.equal(r.ok,true,r.reason);const a=[];for(const q of r.runs)for(let x=q.x;x<q.x+q.w;x++)a.push(q.y+":"+x);return a.sort();}
assert.equal(P.all(2480,3508).pixels,8699840);assert.equal(P.all(1000000,1000000).ok,false);
const r=[{x:2,y:2,w:3},{x:2,y:3,w:3},{x:2,y:4,w:3}];
assert.equal(P.step(10,10,r,true).pixels,21);assert.equal(P.step(10,10,r,false).pixels,1);
assert.equal(P.border(10,10,r).pixels,8);assert.equal(P.inverse(10,10,r).pixels,91);
assert.equal(P.inverse(10,10,P.all(10,10).runs).pixels,0);
assert.equal(P.step(1000000,1000000,[{x:999999,y:999999,w:1}],true).pixels,3);
for(let seed=1;seed<40;seed++){
 let mask=new Set(),runs=[];for(let y=0;y<8;y++)for(let x=0;x<9;x++)if((x*31+y*13+seed*17+x*y)%11<4)mask.add(y+":"+x);
 for(let y=0;y<8;y++){let x=0;while(x<9){if(!mask.has(y+":"+x)){x++;continue;}const start=x;while(x<9&&mask.has(y+":"+x))x++;runs.push({x:start,y,w:x-start});}}
 const expected=(expand)=>{let out=[];for(let y=0;y<8;y++)for(let x=0;x<9;x++){const near=[[x,y],[x-1,y],[x+1,y],[x,y-1],[x,y+1]].map(([x,y])=>mask.has(y+":"+x));if(expand?near.some(Boolean):near.every(Boolean))out.push(y+":"+x);}return out.sort();};
 assert.deepEqual(keys(P.step(9,8,runs,true)),expected(true));assert.deepEqual(keys(P.step(9,8,runs,false)),expected(false));
}
console.log("SOUL_SELECTION_MENU_POLICY_PASS logical 4-neighbor mask, exact border, inverse, sparse million offsets and explicit cap");
