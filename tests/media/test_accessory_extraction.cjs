const assert=require("node:assert/strict");
const fs=require("node:fs");
const vm=require("node:vm");
const c={}; vm.createContext(c);
vm.runInContext(fs.readFileSync("widgets/MediaDeckAccessoryExtraction.js","utf8").replace(".pragma library",""),c);
for(const angle of [0,90,180,270]){
    const a=c.axis(angle), origin={x:100,y:100}, clear=c.clearance(13,1);
    const start=c.begin(origin,angle,clear);
    const early=c.drag(start,{x:a.x*6+a.y*4,y:a.y*6-a.x*4});
    assert.equal(early.state.cleared,false);
    assert.ok(Math.abs((early.tip.x-origin.x)*a.y-(early.tip.y-origin.y)*a.x)<1e-6);
    const near=c.drag(early.state,{x:a.x*clear,y:a.y*clear});
    assert.equal(near.state.cleared,true);
    assert.equal(near.state.away,false);
    assert.ok(Math.abs(Math.hypot(near.tip.x-origin.x,near.tip.y-origin.y)-clear)<1e-6);
    const gone=c.drag(near.state,{x:a.x*40+a.y*8,y:a.y*40-a.x*8});
    assert.equal(gone.state.away,true);
    const out=c.eject(origin,angle,30,40,13,1,{width:200,height:200});
    assert.ok(out&&out.distance>=clear);
    assert.ok((out.end.x-origin.x)*a.x+(out.end.y-origin.y)*a.y>=clear-1e-6);
}
assert.equal(c.eject({x:100,y:180},0,30,40,13,1,{width:200,height:200}),null);
assert.equal(c.eject({x:NaN,y:100},0,30,40,13,1,{width:200,height:200}),null);
console.log("ACCESSORY_EXTRACTION_POLICY_PASS");
const edge={x:834.3855421686746,y:734},screen={width:1360,height:768};
assert.equal(c.eject(edge,0,30,32,13*.24096385542168675,.24096385542168675,screen),null);
const turned=c.ejectTurnAtEdge(edge,0,30,32,13*.24096385542168675,.24096385542168675,screen);
assert.ok(turned?.turnSign);
assert.equal(Math.abs(turned.angle),90);
for(let i=0;i<=100;i++){
    const f=c.ejectionFrame(turned,i/100);
    assert.ok(c.visibleBodyFraction(f.tip,f.angle,30,32,screen)>=.75);
    if(i<=55)assert.equal(f.angle,0);
    if(i>=55)assert.equal(f.travel,turned.distance);
}
const finish=c.ejectionFrame(turned,1);
assert.ok(c.visibleBodyFraction(finish.tip,finish.angle,30,32,screen)>.99999);
assert.equal(c.ejectTurnAtEdge({x:100,y:190},0,30,40,13,1,{width:200,height:200}),null);
console.log("ACCESSORY_EDGE_TURN_POLICY_PASS");
