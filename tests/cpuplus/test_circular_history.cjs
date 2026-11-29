const {test}=require('node:test');
const assert=require('node:assert/strict');
const fs=require('node:fs');
const vm=require('node:vm');
const path=require('node:path');
const api=vm.createContext({});
vm.runInContext(fs.readFileSync(path.join(__dirname,'../../services/system/CircularHistory.js'),'utf8'),api);
const read=b=>Array.from(api.snapshot(b));
test('startup and exact chronological parity across wrap at real capacities',()=>{
  for(const cap of [1,2,48,132]){
    const b=api.create(cap), legacy=[], slots=b.slots;
    assert.deepEqual(read(b),[]);
    for(let i=0;i<cap*7+3;i++){
      const v=i%2===0?i/7:-i/11;
      api.append(b,v);legacy.push(v);if(legacy.length>cap)legacy.shift();
      assert.deepEqual(read(b),legacy);
      assert.equal(b.slots,slots);assert.equal(b.slots.length,cap);
    }
  }
});
test('snapshots isolated from later writes and caller mutation',()=>{
  const b=api.create(2);api.append(b,1);api.append(b,2);
  const first=api.snapshot(b), second=api.snapshot(b);
  first[0]=99;api.append(b,3);
  assert.deepEqual(Array.from(second),[1,2]);assert.deepEqual(read(b),[2,3]);
});
test('invalid measurements do not mutate storage',()=>{
  const b=api.create(2);api.append(b,0);
  for(const v of [undefined,null,NaN,Infinity,-Infinity,'1',{}])
    assert.throws(()=>api.append(b,v),{name:'TypeError'});
  assert.deepEqual(read(b),[0]);
});
test('reset and reuse cannot expose old values',()=>{
  const b=api.create(2);api.append(b,1);api.append(b,2);api.append(b,3);
  const slots=b.slots;api.clear(b);assert.deepEqual(read(b),[]);
  api.append(b,5);assert.deepEqual(read(b),[5]);assert.equal(b.slots,slots);
});
test('invalid capacities rejected',()=>{
  for(const n of [0,-1,1.1,NaN,Infinity,'48',65537])
    assert.throws(()=>api.create(n),{name:'RangeError'});
});
test('separate rings and aligned batches retain exact double values',()=>{
  const rings=Array.from({length:4},()=>api.create(48));
  for(let i=0;i<200;i++)rings.forEach((b,j)=>api.append(b,i+j/13));
  rings.forEach((b,j)=>assert.deepEqual(read(b),Array.from({length:48},(_,i)=>152+i+j/13)));
  api.clear(rings[0]);assert.equal(read(rings[1]).length,48);
});
