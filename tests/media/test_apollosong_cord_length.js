const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");
const assert = require("node:assert/strict");
const test = require("node:test");

const ctx = vm.createContext({});
const filename = path.join(__dirname, "../../widgets/MediaDeckCordGeometry.js");
vm.runInContext(fs.readFileSync(filename, "utf8").replace(/^\.pragma.*\r?\n/, ""), ctx);
const p = (x,y) => ({x,y});
const v = p(0,1);
const tolerance = (value,length) => assert.ok(Math.abs(value-length)<1,`${value} outside ${length}`);

test("nearer ends retain either a long or a short cable's slack without shifting welds", () => {
    for(const span of [155,870]){
        const old = ctx.solve(p(180,180),v,p(180+span,180),v);
        const length = ctx.routeLength(old);
        const near = ctx.solve(p(180,180),v,p(180+span*.42,225),v);
        const draped = ctx.drape(near,length,1366,980);
        tolerance(ctx.routeLength(draped),length);
        assert.equal(draped.a,near.a);
        assert.equal(draped.b,near.b);
        assert.equal(draped.c0,near.c0);
        assert.equal(draped.c3,near.c3);
    }
});

test("full reach is taut, doesn't add handling loops, and leaves a valid shorter move alone", () => {
    const anchor=p(180,200);
    const far=ctx.restrictReach(anchor,p(630,200),160);
    assert.equal(far.x,340); assert.equal(far.y,200);
    const within=p(300,218);
    assert.equal(ctx.restrictReach(anchor,within,160),within);
    const old=ctx.solve(anchor,v,far,v);
    const taut=ctx.drape(old,160,1366,980);
    tolerance(ctx.routeLength(taut),160);
    assert.equal(taut.a,anchor);
    assert.equal(taut.b,far);
    assert.ok(taut.c0.y>anchor.y);
    assert.ok(taut.c3.y>far.y);
});


test("a fully loose moving lay stays on the same side through the gravity flip", () => {
    const a = p(420,400), target = 325;
    let last, side = 0;
    for (let k = 0; k <= 720; k++) {
        const t = k * Math.PI / 360;
        const b = p(a.x + 160*Math.cos(t), a.y + 160*Math.sin(t));
        const lay = ctx.drape(ctx.solve(a,v,b,v),target,1366,980,side);
        assert.ok(lay.slackSide);
        if (last) {
            assert.equal(lay.slackSide,side);
            assert.ok(Math.hypot(lay.mid.x-last.mid.x,lay.mid.y-last.mid.y)<6);
        }
        tolerance(ctx.routeLength(lay),target);
        last = lay; side = lay.slackSide;
    }
});


test("ordinary grabs use one pre-existing material length without paying out", () => {
    const a=p(300,300), b=p(352,300);
    assert.equal(ctx.grabReach(0,63,a,b,1366,980,1),63);
    assert.equal(ctx.grabReach(74,140,a,b,1366,980,1),74);
    assert.equal(ctx.grabReach(24,300,a,b,1366,980,1),52);
    for(let i=0;i<100;i++){
        const reach=ctx.grabReach(74,63,a,b,1366,980,1);
        const tip=ctx.restrictReach(a,p(375+i*12,350),reach);
        tolerance(Math.hypot(tip.x-a.x,tip.y-a.y),74);
    }
});

test("deliberate payout extends to a distant socket without changing ordinary reach", () => {
    const resize=reach=>ctx.manualPayoutReach(74,74,reach,900,600,1);
    assert.equal(resize(81),74);
    assert.equal(resize(305),305);
    assert.equal(resize(Infinity),74);
    assert.equal(resize(1e10),ctx.outputLeadLimit(900,600,1));
    assert.equal(ctx.manualPayoutReach(74,305,100,900,600,1),305);
});

test("live weld follows each rotated rear axis without flattening the interior", () => {
    const a=p(300,300), b=p(424,340), r=ctx.solve(a,v,b,v);
    for(let i=0;i<360;i+=5){
        const angle=i*Math.PI/180;
        const first=p(a.x+4,a.y-3), last=p(b.x-6,b.y+2);
        const ua=p(Math.cos(angle),Math.sin(angle)), ub=p(-ua.y,ua.x);
        const lay=ctx.weldMovingEnds(r,first,last,ua,ub);
        tolerance(Math.hypot(lay.a.x-first.x,lay.a.y-first.y),0);
        tolerance(Math.hypot(lay.b.x-last.x,lay.b.y-last.y),0);
        assert.ok((lay.c0.x-first.x)*ua.x+(lay.c0.y-first.y)*ua.y>.5);
        assert.ok((lay.c3.x-last.x)*ub.x+(lay.c3.y-last.y)*ub.y>.5);
        assert.ok(Math.abs((lay.c0.x-first.x)*ua.y-(lay.c0.y-first.y)*ua.x)<.001);
        assert.ok(Math.abs((lay.c3.x-last.x)*ub.y-(lay.c3.y-last.y)*ub.x)<.001);
    }
});

test("an anchored cord retains its preset sag through a lateral move", () => {
    const anchor=p(540,727), paid=435.66;
    let previous,side=0;
    for(let offset=-80;offset<=80;offset++){
        const held=p(540+offset,493);
        const lay=ctx.drape(ctx.solve(anchor,v,held,p(-1,0)),paid,1366,980,side);
        if(previous) assert.ok(Math.hypot(lay.mid.x-previous.mid.x,lay.mid.y-previous.mid.y)<4);
        assert.equal(lay.a,anchor);
        assert.equal(lay.b,held);
        tolerance(ctx.routeLength(lay),paid);
        previous=lay;side=lay.slackSide || side;
    }
});


test("reverse exits use available slack for a short rear-directed throat", () => {
    const a=p(200,120), b=p(340,120), back=p(-1,0);
    const base=ctx.solve(a,back,b,v);
    const exact=ctx.drape(base,140,1366,980);
    const eased=ctx.drape(base,143,1366,980);
    assert.equal(exact.a,a);
    assert.equal(eased.b.x,b.x);
    assert.equal(eased.b.y,b.y);
    assert.ok(eased.c0.x<a.x-2 && eased.c0.y===a.y);
    assert.ok(eased.c3.y>b.y && eased.c3.x===b.x);
    tolerance(ctx.routeLength(exact),140);
    tolerance(ctx.routeLength(eased),143);
});


test("very close opposite plugs keep outward derivatives and do not spend unavailable length", () => {
    const a=p(200,120), b=p(218,120);
    const base=ctx.solve(a,p(-1,0),b,p(1,0));
    for (const length of [18,19.1,21]) {
        const fit=ctx.drape(base,length,1366,980);
        assert.ok(fit.c0.x < a.x && fit.c3.x > b.x);
        assert.equal(fit.c0.y,a.y);
        assert.equal(fit.c3.y,b.y);
        tolerance(ctx.routeLength(fit),length);
    }
});

test("a vertical reversed lead curves beside the sleeve rather than retracing its axis", () => {
    const a=p(500,350), b=p(500,610), up=p(0,-1), budget=263;
    const transverse=(r,depth) => {
        for (let i=1;i<=1024;i++) {
            const t=i/1024,u=1-t;
            const at=key => u*u*u*r.a[key]+3*u*u*t*r.c0[key]+3*u*t*t*r.c1[key]+t*t*t*r.mid[key];
            if(at("y")>=a.y+depth) return at("x")-a.x;
        }
        assert.fail("turn never reached sleeve depth");
    };
    for(const side of [-1,1]) {
        const r=ctx.drape(ctx.solve(a,up,b,up),budget,1366,980,side);
        assert.ok(r.c0.y < a.y && r.c0.x === a.x);
        assert.ok(Math.abs(transverse(r,24)) > 6.5);
        assert.equal(Math.sign(transverse(r,24)),-side);
        assert.ok(Math.abs((r.mid.x-r.c1.x)-(r.c2.x-r.mid.x))<.001);
        assert.ok(Math.abs((r.mid.y-r.c1.y)-(r.c2.y-r.mid.y))<.001);
        tolerance(ctx.routeLength(r),budget);
    }
});

test("an asymmetric outlet sweeps broadly while positive slack stays fixed", () => {
    function maxTurn(r) {
        const samples=[];
        let prior=r.a,distance=0,next=0;
        for(const [a,b,c,d] of [[r.a,r.c0,r.c1,r.mid],[r.mid,r.c2,r.c3,r.b]]) {
            for(let i=0;i<=256;i++){
                const t=i/256,u=1-t;
                const at=k=>u*u*u*a[k]+3*u*u*t*b[k]+3*u*t*t*c[k]+t*t*t*d[k];
                const x=at("x"),y=at("y");
                distance+=Math.hypot(x-prior.x,y-prior.y);
                if(distance>=next){samples.push(p(x,y));next+=2;}
                prior=p(x,y);
            }
        }
        const headings=samples.slice(1).map((f,i)=>Math.atan2(f.y-samples[i].y,f.x-samples[i].x));
        const changes=headings.slice(1).map((v,i)=>Math.abs(Math.atan2(Math.sin(v-headings[i]),Math.cos(v-headings[i]))));
        return Math.max(...changes.map((_,i)=>changes.slice(i,i+5).reduce((a,b)=>a+b,0)));
    }
    for (const [span,slack] of [[60,30],[130,60],[650,60]]) {
        const a=p(300,400),b=p(300+span,400),length=span+slack;
        const base=ctx.drape(ctx.solve(a,v,b,p(-1,0)),length,1366,980,1);
        const broad=ctx.spreadElbow(base,length,1366,980);
        assert.equal(broad.a,a);
        assert.equal(broad.b,b);
        assert.equal(broad.c0.x,a.x);
        assert.ok(broad.c0.y>a.y && broad.c3.x<b.x && broad.c3.y===b.y);
        assert.equal(broad.slackSide,base.slackSide);
        assert.ok(maxTurn(broad)<.81*maxTurn(base),`turn not broadly distributed at ${span}`);
        tolerance(ctx.routeLength(broad),length);
        const exact=ctx.drape(ctx.solve(a,v,b,p(-1,0)),span,1366,980,1);
        assert.equal(ctx.spreadElbow(exact,span,1366,980),exact);
    }
});


test("a lifted occupied head and repeated stationary pulls do not inflate the paid-out cord", () => {
    const a=p(320,310), b=p(360,310);
    let retained=760;
    const oneSeat = () => ctx.visibleLeadLength(a,b,retained,true,true,1);
    assert.equal(oneSeat(), 50);
    for(let i=0;i<80;i++) {
        assert.equal(ctx.grabReach(retained,50,a,b,1366,980,1),760);
        assert.equal(oneSeat(),50);
    }
    assert.equal(ctx.visibleLeadLength(a,b,retained,false,true,1),136);
});


test("retained lay survives a near-taut reversal without a mid-line jump", () => {
    const a=p(1100,900), span=650, length=680;
    let last;
    for(let i=438;i<=498;i++){
        const t=i*Math.PI/360, b=p(a.x+span*Math.cos(t),a.y+span*Math.sin(t));
        const r=ctx.drape(ctx.solve(a,v,b,p(-.6,.8)),length,2500,1800,1);
        assert.equal(r.a,a);
        assert.equal(r.b,b);
        tolerance(ctx.routeLength(r),length);
        if(last) assert.ok(Math.hypot(r.mid.x-last.x,r.mid.y-last.y)<7,`step at ${i/2}°`);
        last=r.mid;
    }
});
