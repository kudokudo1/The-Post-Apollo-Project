const assert=require("node:assert/strict"),fs=require("node:fs"),vm=require("node:vm"),path=require("node:path");
const read=n=>fs.readFileSync(path.resolve(__dirname,"../../widgets",n),"utf8");
const g={};vm.runInNewContext(read("MediaDeckCordGeometry.js").replace(/^\.pragma library/,""),g);
for(const [start,target,pull,budget] of [
 [{x:200,y:200},{x:275,y:225},{x:350,y:250},180],
 [{x:200,y:200},{x:340,y:210},{x:450,y:215},120],
 [{x:480,y:240},{x:430,y:300},{x:330,y:340},140]
]){
 let state={...start,vx:0,vy:0};
 let moving=0,wobble=0,maxSpan=0;
 for(let i=0;i<180;i++){
   const next=g.towSpringStep(state,target,pull,budget);
   if(Math.hypot(next.x-state.x,next.y-state.y)>.22)moving++;
   wobble=Math.max(wobble,Math.abs(next.wobble));
   maxSpan=Math.max(maxSpan,Math.hypot(next.x-pull.x,next.y-pull.y));
   state=next;
 }
 assert.ok(moving>2,"mate must respond over multiple frames, not teleport");
 assert.ok(wobble>0,"head receives a finite lateral rotation response");
 assert.ok(maxSpan<=budget+.001,"no extra cable generated");
 assert.ok(state.done,"stationary hand settles");
 const where=g.restrictReach(pull,target,budget);
 assert.ok(Math.hypot(state.x-where.x,state.y-where.y)<.25);
 for(let i=0;i<50;i++)assert.deepEqual(g.towSpringStep(state,target,pull,budget),state);
}
const core=read("MediaDeckApolloSongCord.qml");
assert.match(core,/running:plug.towMotionActive && lead.captured===plug && mate.floatingEnd/);
assert.match(core,/aimTow\(junction,pull\)/);
assert.match(core,/stopTow\(\);\s*if \(!commitDrop && towMoved && towStart\) mate.restoreTow\(towStart\)/);
console.log("PASS damped translation and rotation, finite length, stationary settle and canceled-pickup restore");
