const assert=require('node:assert/strict');
const fs=require('node:fs');
const vm=require('node:vm');
const c={};
vm.createContext(c);
vm.runInContext(fs.readFileSync('services/tesseract/NativeSpatialObservationPolicy.js','utf8').replace(/^\.pragma library\s*/,''),c);
const producer={}, owner={}, wrongOwner={}, wrongProducer={};
const session='session-1', generation='generation-1', output='HEADLESS-2';
const gate=c.createGate(producer,owner,'projector',session,generation,output);
function r(rev, changes={}) {
  return {widgetMountId:'projector',compositorSession:session,mountGeneration:generation,
    outputName:output,geometryRevision:rev,state:'MAPPED_CONFIGURED',
    configuredGlobalRect:{x:-1280,y:36,width:200,height:140},
    committedClientSize:{width:198,height:138},...changes};
}
assert.equal(gate.snapshot(),null);
assert.equal(gate.read(wrongProducer,owner,r(1)),false);
assert.equal(gate.read(producer,wrongOwner,r(1)),false);
assert.equal(gate.read(producer,owner,r(1,{mountGeneration:'new-generation'})),false);
assert.equal(gate.read(producer,owner,r(1,{outputName:'HEADLESS-1'})),false);
assert.equal(gate.read(producer,owner,r(1,{compositorSession:'restart'})),false);
assert.equal(gate.read(producer,owner,r(1,{state:'PRESENTED'})),false);
assert.equal(gate.read(producer,owner,r(1,{configuredGlobalRect:{x:Infinity,y:0,width:100,height:100}})),false);
assert.equal(gate.read(producer,owner,r(1)),true);
assert.equal(gate.snapshot().configuredGlobalRect.x,-1280);
assert.equal(gate.snapshot().committedClientSize.width,198);
assert.equal(gate.snapshot().presentation,'unverified');
gate.snapshot().configuredGlobalRect.x=999;
assert.equal(gate.snapshot().configuredGlobalRect.x,-1280);
assert.equal(gate.read(producer,owner,r(1)),false);
assert.equal(gate.read(producer,owner,r(2)),true);
assert.equal(gate.read(producer,owner,r(3,{state:'REVOKED'})),true);
assert.equal(gate.snapshot(),null);
assert.equal(gate.read(producer,owner,r(4)),false);
const rebuilt=c.createGate(producer,owner,'projector',session,'generation-2',output);
assert.equal(rebuilt.read(producer,owner,r(5)),false);
assert.equal(rebuilt.read(producer,owner,r(1,{mountGeneration:'generation-2'})),true);
rebuilt.retire();
assert.equal(rebuilt.snapshot(),null);
assert.equal(rebuilt.read(producer,owner,r(2,{mountGeneration:'generation-2'})),false);
console.log('NATIVE_SPATIAL_RECEIPT_POLICY_PASS (synthetic receipts; no native producer)');
