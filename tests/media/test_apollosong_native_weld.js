const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");
const assert = require("node:assert/strict");
const test = require("node:test");

const context = vm.createContext({});
const file = path.join(__dirname, "../../widgets/MediaDeckCordGeometry.js");
vm.runInContext(fs.readFileSync(file,"utf8").replace(/^\.pragma.*\r?\n/,""),context);
const delta = (a,b) => ({x:b.x-a.x,y:b.y-a.y});
const pointEquals = (a,b) => Math.hypot(a.x-b.x,a.y-b.y)<1e-8;

test("native weld splits original art at the same point and tangent from either socket", () => {
    for (const span of [76,500,1000]) {
        const a={x:100,y:90}, b={x:100+span,y:200};
        const original=context.solve(a,{x:0,y:1},b,{x:.25,y:-1});
        const length=context.routeLength(original);
        for (const end of [false,true]) {
            const {local,rest}=context.cutNativeWeld(original,24,end);
            const left=end ? rest : local;
            const right=end ? local : rest;
            assert.equal(left.a,a);
            assert.equal(right.b,b);
            assert.ok(pointEquals(left.b,right.a));
            const before=delta(left.c3,left.b), after=delta(right.a,right.c0);
            assert.ok(Math.abs(before.x*after.y-before.y*after.x)<1e-8);
            assert.ok(before.x*after.x+before.y*after.y>0);
            assert.ok(Math.abs(context.routeLength(left)+context.routeLength(right)-length)<1);
        }
    }
});

test("short native welds fall back without inventing a path", () => {
    const a={x:0,y:0}, b={x:0,y:19};
    const short=context.solve(a,{x:0,y:1},b,{x:0,y:-1});
    assert.equal(context.cutNativeWeld(short,24),null);
    assert.ok(context.cutNativeWeld(short,6));
    assert.equal(context.cutNativeWeld(null,24),null);
});
