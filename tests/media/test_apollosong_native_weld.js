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

test("moving visible and covered contacts share an immediate welded tangent", () => {
    const a={x:100,y:90},b={x:620,y:200};
    const axisA={x:0,y:1},axisB={x:1,y:0};
    const original=context.solve(a,axisA,b,axisB);
    for(let i=1;i<=40;i++){
        const nowA={x:a.x+i*1.3,y:a.y-i*.8},nowB={x:b.x-i*.5,y:b.y+i*1.5};
        const route=context.weldMovingEnds(original,nowA,nowB,axisA,axisB);
        assert.ok(pointEquals(route.a,nowA));assert.ok(pointEquals(route.b,nowB));
        assert.equal(route.c0.x,nowA.x);assert.ok(route.c0.y>nowA.y);
        assert.equal(route.c3.y,nowB.y);assert.ok(route.c3.x>nowB.x);
        const cut=context.cutNativeWeld(route,24,false);
        assert.ok(pointEquals(cut.local.b,cut.rest.a));
        assert.ok(pointEquals(cut.local.a,nowA));
    }
    const source=fs.readFileSync(path.join(__dirname,"../../widgets/MediaDeckApolloSongCord.qml"),"utf8");
    assert.match(source,/cordEnd: endForFrame\(livePaintHeadFrame\)/);
    assert.match(source,/const first = a.livePaintHeadFrame, second = b.livePaintHeadFrame/);
    assert.match(source,/a.hasClaim \? a.cordEnd : null/);
    assert.match(source,/b.hasClaim \? b.cordEnd : null/);
});


test("a native seat retiring before its frame cannot throw or invent a head", () => {
    const qml = fs.readFileSync(path.join(__dirname,"../../widgets/MediaDeckApolloSongCord.qml"),"utf8");
    const body = qml.slice(qml.indexOf("readonly property var nativeHeadFrame: {")+"readonly property var nativeHeadFrame: {".length,
        qml.indexOf("readonly property bool nativeWeldMoving")).trim().replace(/}\s*$/, "");
    const map = new Function("nativeSeat","headFrame","fitted","Qt",body);
    const Qt={point:(x,y)=>({x,y})}, seat={host:{},point:{x:250,y:176}}, frame={front:{x:105,y:104},length:22}, fitted={seat:{x:100,y:100}};
    assert.deepEqual(map(seat,frame,fitted,Qt),{front:{x:255,y:180},length:22});
    for(const args of [[null,frame,fitted],[seat,null,fitted],[seat,frame,null],[{host:{},point:null},frame,fitted], [seat,{front:null},fitted],[seat,frame,{seat:null}],[{host:null,point:seat.point},frame,fitted],[{host:{},point:{x:NaN,y:1}},frame,fitted]])
        assert.equal(map(...args,Qt),null);
    assert.deepEqual(map(seat,frame,fitted,Qt),{front:{x:255,y:180},length:22},"reacquisition uses the exact same fit");
});
