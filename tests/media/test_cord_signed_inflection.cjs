const fs = require("node:fs");
const vm = require("node:vm");
const test = require("node:test");
const assert = require("node:assert/strict");
const path = require("node:path");
const c = vm.createContext({});
vm.runInContext(fs.readFileSync(path.join(__dirname,"../../widgets/MediaDeckCordGeometry.js"),"utf8").replace(/^.pragma[^\n]*\n/,""),c);
const point=(x,y)=>({x,y});
const lerp=(a,b,t)=>point(a.x+(b.x-a.x)*t,a.y+(b.y-a.y)*t);
function bends(route) {
    const signs=new Set();
    for(const [a,b,c,d] of [[route.a,route.c0,route.c1,route.mid],[route.mid,route.c2,route.c3,route.b]]) {
        for(let i=3;i<=37;i++){
            const t=i/40,u=1-t;
            const v=point(3*(u*u*(b.x-a.x)+2*u*t*(c.x-b.x)+t*t*(d.x-c.x)),3*(u*u*(b.y-a.y)+2*u*t*(c.y-b.y)+t*t*(d.y-c.y)));
            const p=point(6*(u*(c.x-2*b.x+a.x)+t*(d.x-2*c.x+b.x)),6*(u*(c.y-2*b.y+a.y)+t*(d.y-2*c.y+b.y)));
            const k=(v.x*p.y-v.y*p.x)/Math.max(1,Math.hypot(v.x,v.y)**3);
            if(Math.abs(k)>.001) signs.add(Math.sign(k));
        }
    }
    return signs.size;
}
function solve(a,b,aa,bb,len) {
    const raw=c.drape(c.solve(a,aa,b,bb,.12),len,1200,800,1);
    return c.roundMiddleCrest(c.softenMiddleJoin(c.spreadElbow(raw,len,1200,800),len),1200,800);
}

test("the middle can make opposite turns without borrowing cable from either plug throat", () => {
    let changed=0,mixed=0;
    for(const width of [83,170,220,350,420]) for(const slack of [10,18,35,50]){
        const a=point(220,260),b=point(220+width,260);
        const len=width+slack;
        for(const [aa,bb] of [[point(0,1),point(0,-1)],[point(-1,0),point(-1,0)],[point(0,1),point(0,1)]]){
            const raw=solve(a,b,aa,bb,len);
            const lay=c.layMiddleInflection(raw,len,1200,800);
            if(lay!==raw){
                changed++;
                if(bends(lay)===2) mixed++;
            }
            for(const key of ["a","b","c0","c3"]) assert.equal(raw[key],lay[key]);
            assert.ok(Math.abs(c.routeLength(lay)-c.routeLength(raw))<.1);
            assert.ok(Math.abs((lay.mid.x-lay.c1.x)-(lay.c2.x-lay.mid.x))<.001);
            assert.ok(Math.abs((lay.mid.y-lay.c1.y)-(lay.c2.y-lay.mid.y))<.001);
        }
    }
    assert.ok(changed>=25 && mixed===changed,JSON.stringify({changed,mixed}));
});
test("reversing one fixed end and towing two loose ends stay bounded; tight switch routes are untouched", () => {
    for(const oneSeat of [true,false]){
        let prior;
        for(let i=0;i<=180;i++){
            const t=i*Math.PI/90;
            const a=point(520,420),b=point(520+220*Math.cos(t),420+140*Math.sin(t));
            const len=c.visibleLeadLength(a,b,260,oneSeat,true,1);
            const raw=solve(a,b,point(0,1),point(0,1),len);
            const lay=c.layMiddleInflection(raw,len,1200,800);
            assert.ok(Math.abs(c.routeLength(lay)-c.routeLength(raw))<.1);
            if(prior) assert.ok(Math.hypot(lay.mid.x-prior.x,lay.mid.y-prior.y)<16);
            prior=lay.mid;
        }
    }
    const a=point(220,220),b=point(245,240),raw=solve(a,b,point(0,1),point(0,-1),54);
    assert.equal(c.layMiddleInflection(raw,54,1200,800),raw);
});

test("shared resting lay spends actual slack on either side when the exit vectors support it", () => {
    for(const span of [80,150,250,500]) for(const slack of [20,50,100]) {
        const a={point:point(250,400),axis:point(0,1)},b={point:point(250+span,400),axis:point(0,-1)};
        const r=c.sharedLay(a,b,0,span+slack,1400,900,1);
        const base=c.solve(a.point,a.axis,b.point,b.axis,c.cordTension(a.point,b.point,0));
        const laid=c.drape(base,span+slack,1400,900,1);
        const raw=c.roundMiddleCrest(c.softenMiddleJoin(c.spreadElbow(laid,span+slack,1400,900),span+slack),1400,900);
        const prior=c.layMiddleInflection(raw,span+slack,1400,900);
        for(const key of ["a","b","c0","c3"]) assert.deepEqual(r[key],prior[key]);
        assert.ok(Math.abs(c.routeLength(r)-c.routeLength(prior))<.12);
        assert.ok(Math.abs(r.mid.y-400)<3);
        assert.equal(bends(r),2);
        assert.ok(r.c1.y>=r.mid.y && r.c2.y<=r.mid.y);
        assert.ok(Math.abs((r.mid.x-r.c1.x)-(r.c2.x-r.mid.x))<.001);
        assert.ok(Math.abs((r.mid.y-r.c1.y)-(r.c2.y-r.mid.y))<.001);
    }
    const a={point:point(250,400),axis:point(0,1)},b={point:point(500,400),axis:point(0,1)};
    const prior=c.layMiddleInflection(solve(a.point,b.point,a.axis,b.axis,325),325,1200,800);
    assert.equal(c.relaxOpposedLay(prior,a,b,1200,800),prior,"same-side gravity is not forced into alternating turns");
    const tight=c.sharedLay(a,{point:point(500,400),axis:point(0,-1)},0,250,1200,800,1);
    assert.ok(c.routeLength(tight)<251);
});

test("opposing lateral exits change smoothly as the free head travels across the fixed one", () => {
    let before;
    for(let n=-35;n<=35;n++) {
        const t=n*Math.PI/180;
        const a={point:point(250,400),axis:point(0,1)},b={point:point(450,400+n),axis:point(Math.sin(t),-Math.cos(t))};
        const length=c.visibleLeadLength(a.point,b.point,250,true,true,1);
        const r=c.sharedLay(a,b,0,length,1400,900,1,true,1);
        assert.ok(Math.abs(c.routeLength(r)-length)<.9);
        assert.ok(Math.hypot(r.a.x-a.point.x,r.a.y-a.point.y)<.001);
        assert.ok(Math.hypot(r.b.x-b.point.x,r.b.y-b.point.y)<.001);
        if(before) for(const k of ["mid","c1","c2"]) assert.ok(Math.hypot(r[k].x-before[k].x,r[k].y-before[k].y)<12);
        before=r;
    }
});
