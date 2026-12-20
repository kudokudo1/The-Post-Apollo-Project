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
