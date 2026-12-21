const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");
const assert = require("node:assert/strict");
const test = require("node:test");
const C = vm.createContext({});
vm.runInContext(fs.readFileSync(path.join(__dirname,"../../widgets/MediaDeckCordGeometry.js"),"utf8")
    .replace(/^\.pragma.*\r?\n/, ""), C);
const p = (x,y) => ({x,y});
const width=3000, height=2100;
function two(a,u,b,v,length,side=1,tension=0) {
    const draped=C.drape(C.solve(a,u,b,v,C.cordTension(a,b,tension)),length,width,height,side);
    const guide=C.softenMiddleJoin(C.spreadElbow(draped,length,width,height),length);
    return [C.roundMiddleCrest(guide,width,height,false),C.roundMiddleCrest(guide,width,height)];
}
function sameFrame(previous,next){
    for(const k of ["a","b","c0","c3"])
        assert.deepEqual(next[k],previous[k]); // real neck coordinates and exact rear handles.
    assert.equal(next.slackSide,previous.slackSide);
    const x=next.mid.x-next.c1.x,y=next.mid.y-next.c1.y;
    assert.ok(Math.hypot(x-(next.c2.x-next.mid.x),y-(next.c2.y-next.mid.y)) < .0001);
    assert.ok(Math.abs(C.routeLength(next)-C.routeLength(previous)) < .45);
}

test("close heads keep their long lay but do not form a subpixel center crease",()=>{
    const [old,curve]=two(p(1200,700),p(0,1),p(1218,700),p(0,-1),328);
    sameFrame(old,curve);
    assert.ok(C.middleCurvaturePeak(old,.45,24)>4);
    assert.ok(C.middleCurvaturePeak(curve,.45,24)<.40);
    assert.ok(Math.abs(C.routeLength(curve)-328)<1);
});

test("all combinations of eight outward orientations retain geometry and safely round deep lay",()=>{
    let better=0;
    for(const span of [18,36,80,155,350,850,1300])
        for(const extra of [0,1,8,20,70,150,310])
            for(let i=0;i<8;i++) for(let j=0;j<8;j++){
                const a=i*Math.PI/4,b=j*Math.PI/4;
                const [old,curve]=two(p(1200,800),p(Math.cos(a),Math.sin(a)),
                    p(1200+span,800),p(Math.cos(b),Math.sin(b)),span+extra);
                sameFrame(old,curve);
                const base=C.middleCurvaturePeak(old,.45,24), change=C.middleCurvaturePeak(curve,.45,24);
                assert.ok(change<=base+.00002,"no sharper sampled core: "+[span,extra,i,j,base,change]);
                if(change < base*.9)better++;
            }
    assert.ok(better>400);
});

test("Shelf-to-Optical long live scale keeps endpoint orientations near-taut and with slack",()=>{
    const a=p(1692.5,878.621),b=p(664.2,75.17),span=Math.hypot(b.x-a.x,b.y-a.y);
    for(const saved of [span+2, span+30,span+80,span+150,1600]){
        for(const us of [-1,1]) for(const vs of [-1,1]){
            const [old,curve]=two(a,p(0,us),b,p(0,vs),saved,1,1);
            sameFrame(old,curve);
            assert.ok(Math.abs(C.routeLength(curve)-saved)<1.1);
        }
    }
});

test("measured mounted Shelf USB-C holds retain a round U when brought close",()=>{
    const a=p(1692.5,867.3311764705883), u=p(0,-1),length=954.5696942794277;
    // Four published geometry samples from the private native Shelf/Optical
    // pointer fixture. No source data or claims are necessary to replay them.
    for(const [x,y,vx,vy] of [
        [1383,783.4,-.24347466148535277,-.9699072580482079],
        [1548,803.4,-.6323578167687933,-.7746764431499161],
        [1608,798.4,-.8859717255263475,-.4637392603261733],
        [1645,803.4,-.9456487076345065,-.32518997793472604],
    ]){
        const b=p(x,y),v=p(vx,vy),w=1800,h=1440;
        const r=C.drape(C.solve(a,u,b,v,C.cordTension(a,b,0)),length,w,h,-1);
        const guide=C.softenMiddleJoin(C.spreadElbow(r,length,w,h),length);
        const before=C.roundMiddleCrest(guide,w,h,false);
        const after=C.roundMiddleCrest(guide,w,h);
        for(const k of ["a","b","c0","c3"]) assert.deepEqual(after[k],before[k]);
        assert.ok(Math.abs(C.routeLength(after)-C.routeLength(before))<.70);
        assert.ok(C.middleCurvaturePeak(after,.45,24)<C.middleCurvaturePeak(before,.45,24)*.40);
    }
});
