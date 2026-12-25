'use strict';
const assert=require('node:assert/strict');
const fs=require('node:fs');
const path=require('node:path');
const src=fs.readFileSync(path.join(__dirname,'../../widgets/MediaDeckW.qml'),'utf8');
const body=src.match(/    function visiblePatchSockets\(snapshot\) \{([\s\S]*?)\n    \}/)?.[1];
assert(body);
const compose=new Function('deck','snapshot',body);
const owner={name:'exact-owner'};
const banks=Array.from({length:10},(_,i)=>[{id:`bank:${i}`,visible:i%2===0,point:{x:i,y:i*2},occupant:`plug:${i}`}]);
const external={id:'external',coverProvider:{name:'external-owner'},audioEpoch:'unchanged'};
const widgets=[{id:'widget',role:'in'}];
const output=compose(owner,{presented:true,banks,external:[null,external,null],widgetRows:widgets});
assert.deepEqual(output.slice(0,10).map(r=>r.id),banks.map(b=>b[0].id));
for(let i=0;i<10;i++) {
    assert.deepEqual(output[i],{...banks[i][0],coverProvider:owner});
    assert(!('coverProvider' in banks[i][0]),'original bank row must remain unchanged');
}
assert.equal(output[10],external);assert.equal(output[11],widgets[0]);
assert.deepEqual(compose(owner,{presented:false,banks,external:[external],widgetRows:widgets}),[]);
assert.deepEqual(compose(owner,null),[]);
assert.match(src,/onCandidateChanged: patchSockets\.publishGeometry\(deck\.visiblePatchSockets\(candidate\)\)/);
assert.match(src,/target: patchGeometry[\s\S]*?property: "candidate"[\s\S]*?delayed: true/);
console.log('PATCH_GEOMETRY_SNAPSHOT_PASS: original bank order, geometry, owner, external identity and closed retirement');
