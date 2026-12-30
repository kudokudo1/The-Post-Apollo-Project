const fs=require('node:fs'),vm=require('node:vm'),assert=require('node:assert/strict');const c={};vm.createContext(c);vm.runInContext(fs.readFileSync('widgets/SoulStrokeStabilizer.js','utf8').replace(/^\.pragma library\s*/,''),c);
const raw=Array.from({length:41},(_,i)=>[10+i*2,50+(i%2?4:-4)]);
function path(strength){let p=[raw[0]];for(const x of raw.slice(1))p=c.advance(p,x,strength,5);return JSON.parse(JSON.stringify(p))}
function deviation(p){return p.slice(1,-1).reduce((n,v)=>n+Math.abs(v[1]-50),0)/(p.length-2)}
assert.deepEqual(path(0),raw);const mid=path(50),strong=path(100);
assert(deviation(strong)<deviation(mid)&&deviation(mid)<deviation(raw));
assert.deepEqual(strong[0],raw[0]);assert.deepEqual(strong.at(-1),raw.at(-1));assert.equal(strong.length,raw.length);
const line=Array.from({length:10},(_,i)=>[i*2,i*3]);let out=[line[0]];for(const p of line.slice(1))out=c.advance(out,p,100,1);assert.deepEqual(JSON.parse(JSON.stringify(out)),line);
assert(c.supported('brush')&&!c.supported('pixel')&&!c.supported('line')&&!c.supported('figure'));
assert(!c.valid(-1)&&!c.valid(101)&&!c.valid(.5));
console.log('SOUL_STABILIZER_POLICY_PASS',deviation(raw),deviation(mid),deviation(strong));
