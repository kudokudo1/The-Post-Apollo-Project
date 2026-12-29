// The production paint math is evaluated unchanged, with a deterministic
// batch clock and a 14-cord shared-motion stress case. No live provider.
import assert from "node:assert/strict";
import fs from "node:fs";
const source=fs.readFileSync("widgets/ApolloSongCordBodyWave.js","utf8").replace(/^\.pragma library\s*/,"");
const W=new Function(source+"\nreturn {pose,advance,field,offsetAt,deform};")();
const P=(ax,ay,bx,by)=>W.pose({x:ax,y:ay},{x:bx,y:by});
const flat=()=>Array.from({length:351},(_,i)=>({x:20+i,y:90,distance:i}));
const length=ps=>ps.slice(1).reduce((n,p,i)=>n+Math.hypot(p.x-ps[i].x,p.y-ps[i].y),0);
const baseline=P(20,90,370,90);
let state=W.advance(null,baseline,1000);
state=W.advance(state,P(52,113,402,113),1016);
assert.equal(state.paint,null,"rigid translation has no differential packet");
state=W.advance(state,P(52,130,402,113),1032);
assert.equal(state.packets.length,1);
assert.equal(state.packets[0].source,0);
const impulse=state.packets[0];
const offset=(distance,age)=>W.offsetAt(distance,350,W.field({packets:[impulse],now:impulse.at+age},350));
assert(Math.abs(offset(40,80))>3 && offset(180,80)===0,"wave starts near moved A");
assert(Math.abs(offset(180,290))>3,"later it reaches center");
assert(offset(320,590)<-.5,"far end reflects with inverted sign");
let bState=W.advance(W.advance(null,baseline,1000),P(20,90,370,108),1016);
assert.equal(bState.packets[0].source,1);
assert(Math.abs(W.offsetAt(310,350,W.field({packets:bState.packets,now:1096},350)))>3,
    "moving B starts at B");
for(let age=0;age<1500;age+=16){
    const paint={now:impulse.at+age,packets:[impulse]};
    const points=flat(), result=W.deform(points,350,paint,365,{left:0,top:0,right:400,bottom:200},{x:130,y:90});
    for(const n of [0,1,17,18,332,333,349,350])
        assert.deepEqual(result[n],points[n],"preserve rigid end and tangent");
    for(let n=82;n<=138;n++) assert.deepEqual(result[n],points[n],"barrel and exits stay welded");
    const two=W.deform(points,350,paint,365,null,[{x:130,y:90},{x:255,y:90}]);
    for (const [lo,hi] of [[82,138],[207,263]])
        for(let n=lo;n<=hi;n++) assert.deepEqual(two[n],points[n],"both clip exits stay welded");
    for(let n=0;n<result.length;n++) {
        assert(Math.hypot(result[n].x-points[n].x,result[n].y-points[n].y)<=12.000001);
        assert(result[n].x>=0&&result[n].x<=400&&result[n].y>=0&&result[n].y<=200);
    }
    assert(length(result)<=365.600001);
    assert.deepEqual(W.deform(points,350,paint,350,null,null),points,"taut lead is static");
    const tight=W.deform(points,350,paint,352,null,null);
    assert(length(tight)<=352.600001,"stock fit bounded for tight slack");
}
let states=Array.from({length:14},()=>W.advance(null,baseline,1000));
for(let i=1;i<=400;i++){
    const now=1000+16*i;
    const displacement=i%2?22:-22;
    states=states.map((s,k)=>W.advance(s,P(20,90+displacement,370,90+k*.03),now));
    for(const s of states){
        assert(s.packets.length<=8);
        const field=W.field(s.paint,350);
        for(let j=0;j<=350;j+=10)assert(Math.abs(W.offsetAt(j,350,field))<=12);
    }
}
for(let i=401;i<=500;i++) states=states.map(s=>W.advance(s,s.previous,1000+16*i));
assert(states.every(s=>s.paint===null&&s.packets.length===0),"all 14 owners drain to idle");
const clockSource=fs.readFileSync("components/ApolloSongCordMotionClock.qml","utf8");
const fns=clockSource.slice(clockSource.indexOf("    function request("),clockSource.lastIndexOf("}"));
const clock=new Function("let pending=[],inFlight=[];const ticker={running:false,start(){this.running=true;},stop(){this.running=false;}};"+fns+
    "return {request,forget,step,active:()=>ticker.running,count:()=>pending.length};")();
const calls=[], owners=Array.from({length:14},(_,i)=>({advanceBodyWave(t){calls.push([i,t]);return t<32;}}));
for(const owner of owners){clock.request(owner);clock.request(owner);}
assert.equal(clock.count(),14);
clock.step(16);
assert.equal(calls.length,14);
assert(calls.every(c=>c[1]===16));
clock.step(32);
assert.equal(calls.length,28);
assert(!clock.active());
let never=0;const removed={advanceBodyWave(){never++;return true;}};
const canceller={advanceBodyWave(){clock.forget(removed);clock.forget(canceller);return true;}};
clock.request(canceller);clock.request(removed);clock.step(48);
assert.equal(never,0,"cancelled owner not invoked from stale batch");
assert(!clock.active(),"self-cancel does not requeue");
// Production integration is a paint overlay, not an alternate route or owner.
const lead=fs.readFileSync("widgets/MediaDeckApolloSongCord.qml","utf8");
const rubber=fs.readFileSync("widgets/MediaDeckRubberLead.qml","utf8");
assert(lead.includes("!a.nativeWeldMoving && !b.nativeWeldMoving"));
assert(lead.includes("!previewAcrossOutputs")&&lead.includes("!overlayInsertionPreview"));
assert(lead.includes("run: Cord.svg(rope,x,y)")&&lead.includes("route: lead.nativeWeld?.rest ?? lead.selectorPaintRoute"));
assert(rubber.includes("BodyWave.deform(baseSampleCache.base,total"));
assert(rubber.includes("ribbon(-1, 1, cable.cordRubberEdge)")&&rubber.includes("hideGrip(startGrip)"));
console.log("APOLLOSONG_BODY_WAVE_PASS / alternating endpoints, reflection, stock, 14 owners, one bounded clock");
