const assert=require("node:assert/strict");
const fs=require("node:fs");
const source=fs.readFileSync("services/projector/WidgetConfigurationPolicy.js","utf8");
const p=new Function(source.replace(/^\.pragma library\s*/,"")+"\nreturn {begin,common,stage,applyIntent,disconnect,classify};")();

const cap=(adapterId,overrides={})=>({capabilityId:"level",capabilityRevision:3,
    semanticId:"example.brightness",semanticVersion:1,unit:"canonical-tick",
    domain:{type:"integer",min:0,max:100,step:5},adapterId,available:true,
    preview:true,apply:true,scope:"ordinary-surface-setting",...overrides});
const a={surfaceKind:"widget",surfaceId:"one",adapterFamily:"quickshell-widget",lifetime:"lifetime-one",ownerId:"first",ownerRevision:6,capabilities:[cap("slider")]};
const b={surfaceKind:"widget",surfaceId:"two",adapterFamily:"quickshell-widget",lifetime:"lifetime-two",ownerId:"second",ownerRevision:8,capabilities:[cap("step-buttons")]};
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
    surfaceKind:r.surfaceKind,surfaceId:r.surfaceId,adapterFamily:r.adapterFamily,lifetime:r.lifetime,ownerId:r.ownerId,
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
// Module and expanded widget may share one owner and stable logical name;
// each enrollment still has a distinct surface kind and exact lifetime.
const mod={...a,surfaceKind:"module",adapterFamily:"quickshell-module",
    lifetime:"module-lifetime",capabilities:[cap("dock-button")]};
assert.equal(p.common(begin(a,mod)).length,1);
const sm=p.stage(begin(a,mod),p.common(begin(a,mod))[0],15);
const im=p.applyIntent(sm,[mod,a],"mixed-module");
assert.deepEqual(im.requests.map(r=>r.surfaceKind),["widget","module"]);
assert.equal(im.requests[0].surfaceId,im.requests[1].surfaceId);
assert.equal(im.requests[0].ownerId,im.requests[1].ownerId);
assert.equal(p.applyIntent(sm,[a,{...mod,surfaceKind:"widget",adapterFamily:"quickshell-widget"}],"wrong-surface"),null);
assert.equal(p.applyIntent(sm,[a,{...mod,lifetime:"new-module"}],"stale-module"),null);
assert.equal(begin(a,{...a,ownerId:"duplicate"}),null);
assert.equal(begin({...mod,adapterFamily:"quickshell-widget"}),null);
// App-specific approved adapter types, only declared appearance scope.
const app=(family,scope="ordinary-appearance-setting")=>({
    ...b,surfaceKind:"native-app",surfaceId:family,adapterFamily:family,
    lifetime:"native-"+family,capabilities:[cap("appearance-level",{scope})]});
for(const family of ["lunar-landing","pretty-kitty","gtk3","gtk4"]) {
    const native=app(family);
    const ss=begin(a,native);
    assert.equal(p.common(ss).length,1);
    assert.equal(p.applyIntent(p.stage(ss,p.common(ss)[0],15),[a,native],"native")
        .requests[1].adapterFamily,family);
    assert.deepEqual(p.common(begin(a,app(family,"ordinary-surface-setting"))),[]);
}
assert.equal(begin(app("unknown-exec-adapter")),null);
const native=app("gtk3"), nn=begin(a,native), ns=p.stage(nn,p.common(nn)[0],15);
assert.equal(p.applyIntent(ns,[a,{...native,adapterFamily:"gtk4"}],"toolkit-change"),null);
assert.deepEqual(p.classify(intent,[{...ra,surfaceKind:"module"},rb]).map(r=>r.outcome),["unknown","refused"]);
console.log("PROJECTOR_CONFIG_CONTRACT_PASS");
