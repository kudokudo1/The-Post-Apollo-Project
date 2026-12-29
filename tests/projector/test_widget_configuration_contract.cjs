const assert=require("node:assert/strict");
const fs=require("node:fs");
const source=fs.readFileSync("services/projector/WidgetConfigurationPolicy.js","utf8");
const p=new Function(source.replace(/^\.pragma library\s*/,"")+"\nreturn {begin,common,stage,applyIntent,disconnect,classify};")();

const cap=(adapterId,overrides={})=>({capabilityId:"level",capabilityRevision:3,
    semanticId:"example.brightness",semanticVersion:1,unit:"canonical-tick",
    domain:{type:"integer",min:0,max:100,step:5},adapterId,available:true,
    preview:true,apply:true,scope:"ordinary-widget-setting",...overrides});
const a={widgetId:"one",lifetime:"lifetime-one",ownerId:"first",ownerRevision:6,capabilities:[cap("slider")]};
const b={widgetId:"two",lifetime:"lifetime-two",ownerId:"second",ownerRevision:8,capabilities:[cap("step-buttons")]};
const begin=(...targets)=>p.begin("session-1","remote",targets);
const s=begin(a,b);
assert.equal(p.common(s).length,1);
const semantic=p.common(s)[0];
assert.equal(p.stage(s,semantic,12),null);
assert.equal(p.stage(s,semantic,"15"),null);
const staged=p.stage(s,semantic,15);
assert.equal(s.staged,null);
assert.equal(p.applyIntent(s,[a,b],"req-1"),null);
const intent=p.applyIntent(staged,[b,a],"req-1");
assert.equal(intent.requests.length,2);
assert.equal(intent.requests[0].capability.adapterId,"slider");
assert.equal(intent.requests[1].capability.adapterId,"step-buttons");
assert.equal(intent.requests[0].value,15);
assert.equal(p.begin("session-1","cord",[a,b]).route,"cord");
assert.equal(begin(a,a),null);
assert.equal(begin(a,{...b,lifetime:a.lifetime}),null);
for (const overrides of [
    {unit:"percent"},{semanticVersion:2},{semanticId:"weather.temp"},
    {domain:{type:"integer",min:0,max:100,step:10}},
    {available:false},{preview:false},{apply:false},{scope:"protected"}
]) assert.deepEqual(p.common(begin(a,{...b,capabilities:[cap("step-buttons",overrides)]})),[]);
assert.deepEqual(p.common(begin(a,{...b,capabilities:[cap("one"),{...cap("two"),capabilityId:"another"}]})),[]);
for(const changed of [{...b,lifetime:"replacement"},{...b,ownerId:"other"},
    {...b,ownerRevision:9},{...b,capabilities:[cap("step-buttons",{capabilityRevision:4})]}])
    assert.equal(p.applyIntent(staged,[a,changed],"req-1"),null);
assert.equal(p.applyIntent(staged,[a],"req-1"),null);
const closed=p.disconnect(staged);
assert.deepEqual(p.common(closed),[]);
assert.equal(closed.staged,null);
assert.equal(p.applyIntent(closed,[a,b],"req-1"),null);
const receipt=(r,outcome,overrides={})=>({sessionId:intent.sessionId,requestId:intent.requestId,
    widgetId:r.widgetId,lifetime:r.lifetime,ownerId:r.ownerId,
    capabilityId:r.capability.capabilityId,expectedRevision:r.expectedRevision,
    newRevision:r.expectedRevision+1,value:r.value,outcome,...overrides});
const ra=receipt(intent.requests[0],"accepted"),rb=receipt(intent.requests[1],"refused");
assert.deepEqual(p.classify(intent,[ra,rb]).map(r=>r.outcome),["accepted","refused"]);
assert.deepEqual(p.classify(intent,[ra]).map(r=>r.outcome),["accepted","unknown"]);
assert.deepEqual(p.classify(intent,[ra,ra,rb]).map(r=>r.outcome),["unknown","refused"]);
assert.deepEqual(p.classify(intent,[{...ra,value:20},rb]).map(r=>r.outcome),["unknown","refused"]);
assert.deepEqual(p.classify(intent,[{...ra,newRevision:6},rb]).map(r=>r.outcome),["unknown","refused"]);
assert.deepEqual(p.classify(intent,[{...ra,lifetime:"replacement"},rb]).map(r=>r.outcome),["unknown","refused"]);
assert.deepEqual(p.classify(intent,[{...ra,requestId:"another"},rb]).map(r=>r.outcome),["unknown","refused"]);
assert.deepEqual(p.classify(intent,[ra,{...rb,outcome:"stale"}]).map(r=>r.outcome),["accepted","stale"]);
console.log("PROJECTOR_CONFIG_CONTRACT_PASS");
