const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");
const test = require("node:test");
const assert = require("node:assert/strict");
const c = vm.createContext({});
vm.runInContext(fs.readFileSync(process.env.GEOMETRY || path.join(__dirname, "../../widgets/MediaDeckCordGeometry.js"), "utf8")
    .replace(".pragma library", ""), c);

const a={point:{x:550,y:430},axis:{x:0,y:1}};
const mate=(x,y)=>({point:{x,y},axis:{x:0,y:-1}});
function neckPeak(r) {
    const list=Array.isArray(r)?r:[r];
    const first=list[0],last=list.at(-1);
    let peak=0;
    for(const [a,b,c,d] of [[first.a,first.c0,first.c1,first.mid],[last.b,last.c3,last.c2,last.mid]]) {
        for(let i=0;i<=100;i++){
            const t=i/100,u=1-t;
            const D=k=>3*(u*u*(b[k]-a[k])+2*u*t*(c[k]-b[k])+t*t*(d[k]-c[k]));
            const E=k=>6*(u*(c[k]-2*b[k]+a[k])+t*(d[k]-2*c[k]+b[k]));
            const x=D("x"),y=D("y");
            peak=Math.max(peak,Math.abs(x*E("y")-y*E("x"))/Math.max(.00001,Math.hypot(x,y)**3));
        }
    }
    return peak;
}
test("opposed single-seat plug throats round rather than stall within the paid-out lay", () => {
    for(const x of [528,592]){
        const b=mate(x,375),lay=c.returnLayLength(a.point,b.point,300);
        const previous=c.sharedLay(a,b,0,lay,1200,900,1);
        const next=c.sharedLay(a,b,0,lay,1200,900,1,true);
        assert.ok(neckPeak(previous)>10);
        assert.ok(neckPeak(next)<.6);
        assert.ok(Math.abs(c.routeLength(next)-lay)<.07);
        assert.deepEqual([next[0].a.x,next[0].a.y],[a.point.x,a.point.y]);
        assert.deepEqual([next.at(-1).b.x,next.at(-1).b.y],[b.point.x,b.point.y]);
        assert.equal(next[0].c0.x,550);
        assert.ok(next[0].c0.y>a.point.y);
        assert.ok(Math.abs(next.at(-1).c3.x-x)<1e-8);
        assert.ok(next.at(-1).c3.y<b.point.y);
    }
});
test("a reversal sweep has no new midpoint pop and ordinary or switch geometry keeps its old route", () => {
    let prior;
    for(let x=490;x<=610;x++){
        const b=mate(x,375),lay=c.returnLayLength(a.point,b.point,300);
        const r=c.sharedLay(a,b,0,lay,1200,900,1,true);
        const m=(Array.isArray(r)?r[1]:r).mid;
        if(prior) assert.ok(Math.hypot(m.x-prior.x,m.y-prior.y)<2);
        assert.ok(c.routeLength(r)<=lay+.3);
        prior=m;
    }
    const b=mate(550,540),lay=120;
    assert.equal(c.svg(c.sharedLay(a,b,0,lay,1200,900,1,true)),
        c.svg(c.sharedLay(a,b,0,lay,1200,900,1,false)));
    assert.equal(c.sharedLay(a,mate(550,430),0,3,1200,900,1,true),null);
});
test("HDMI switches still sit outside both plug heads on a rounded reverse lay", () => {
    const widgetRoot=path.join(__dirname, "../../widgets");
    assert.match(fs.readFileSync(path.join(widgetRoot,"MediaDeckHdmiLead.qml"),"utf8"),/inlineSwitchEnabled:\s*true/);
    const shared=fs.readFileSync(path.join(widgetRoot,"MediaDeckApolloSongCord.qml"),"utf8");
    assert.match(shared,/freeSlackSide,\s*known\(aEnd\) && known\(bEnd\)/);
    const b=mate(528,375),lay=Math.max(c.inlineBerthLength,c.returnLayLength(a.point,b.point,300));
    const round=c.sharedLay(a,b,0,lay,1200,900,1,true);
    assert.ok(Array.isArray(round));
    const heads=[
        c.inlineHeadBox({front:{x:550,y:461},span:27,length:31,axis:{x:0,y:-1}}),
        c.inlineHeadBox({front:{x:528,y:344},span:27,length:31,axis:{x:0,y:1}})];
    const cover={x:535,y:387,width:9,height:22};
    assert.equal(c.inlineBerthMount(round,1200,900,heads,cover),null);
    const reserved=c.reserveInlineBerth(round,1200,900,heads,cover);
    const mount=c.inlineBerthMount(reserved,1200,900,heads,cover);
    assert.ok(mount,"the switch must still have room on the actual rounded wire");
    assert.equal(reserved[0],round[0]);
    assert.equal(reserved.at(-1),round.at(-1));
    assert.ok(neckPeak(reserved)<.6);
    assert.ok(c.routeLength(reserved) <= 300);
});
