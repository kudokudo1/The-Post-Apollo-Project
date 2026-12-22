const assert=require("node:assert/strict"), fs=require("node:fs"), p=require("node:path"), vm=require("node:vm");
const root=p.join(__dirname,"../..");
const ctx={};vm.runInNewContext(fs.readFileSync(p.join(root,"widgets/MediaDeckCordGeometry.js"),"utf8").replace(/^\.pragma library\n/,""),ctx);
const pt=(x,y)=>({x,y});
const delta=(a,b)=>Math.hypot(a.x-b.x,a.y-b.y);
const origin=pt(300,320);
for(const rotate of [0,45,90,180,270]){
    const angle=rotate*Math.PI/180,v=pt(Math.cos(angle),Math.sin(angle));
    const at=d=>pt(origin.x+v.x*d,origin.y+v.y*d);
    let s={...at(32),vx:v.x*20,vy:v.y*20};
    const next=ctx.towSpringStep(s,at(30),origin,160);
    assert.ok((next.x-s.x)*v.x+(next.y-s.y)*v.y<0,"reverse immediately, not one more step away");
    assert.ok(delta(next,at(30))<delta(s,at(30)));
    s={...at(100),vx:-v.x*40,vy:-v.y*40};
    const clipped=ctx.towSpringStep(s,at(55),origin,65);
    assert.ok(delta(clipped,origin)<=65+1e-8);
    assert.ok(Math.hypot(clipped.vx,clipped.vy)<3,"position correction is not added to momentum");
    let prev=s=clipped; let settled=false;
    for(let i=0;i<80;i++){
        s=ctx.towSpringStep(prev,at(55),origin,65);
        assert.ok(delta(s,at(55))<=delta(prev,at(55))+1e-8);
        assert.ok(delta(s,origin)<=65+1e-8);
        prev=s;
        if(s.done) { settled=true;break; }
    }
    assert.ok(settled);
    assert.ok(delta(s,at(55))<.001);
}
const almostAhead=pt(10,50),almostBack=pt(-10,50);
const a=ctx.towardYaw(pt(0,0),almostAhead,0,.75);
const b=ctx.towardYaw(pt(0,0),almostBack,0,.75);
assert.ok(Math.abs(a-b)<18,"passing straight behind the plug must not snap across the 180° angle seam");
assert.equal(ctx.towSpringStep({x:NaN,y:0,vx:0,vy:0},origin,origin,140),null);
const qml=fs.readFileSync(p.join(root,"widgets/MediaDeckApolloSongCord.qml"),"utf8");
assert.match(qml,/const current=mate.tail;\s+const previous=towState \?\? \{x:current.x,y:current.y,vx:0,vy:0\}/);
console.log("PASS loose follower reverses immediately across five headings, stays on-leash, settles without overshoot, wraps yaw smoothly");
