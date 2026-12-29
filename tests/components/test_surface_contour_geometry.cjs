const {test}=require("node:test"),assert=require("node:assert/strict");
const fs=require("node:fs"),path=require("node:path"),vm=require("node:vm");
const root=path.resolve(__dirname,"../.."),geometry=vm.createContext({});
vm.runInContext(fs.readFileSync(path.join(root,"components/SurfaceContourGeometry.js"),"utf8").replace(/^\s*\.pragma library\s*/,""),geometry);
test("all 3–64 regular polygons have exact independently scaled bounding vertices",()=>{
    for(let n=3;n<=64;n++){
        const v=geometry.polygon(320,180,n);
        assert.equal(v.length,n);
        assert.equal(new Set(v.map(p=>p.map(x=>x.toFixed(7)).join(","))).size,n);
        assert.ok(Math.abs(Math.min(...v.map(p=>p[0])))<1e-7);
        assert.ok(Math.abs(Math.max(...v.map(p=>p[0]))-320)<1e-7);
        assert.ok(Math.abs(Math.min(...v.map(p=>p[1])))<1e-7);
        assert.ok(Math.abs(Math.max(...v.map(p=>p[1]))-180)<1e-7);
    }
    assert.equal(geometry.polygon(320,180,65).length,0);
    assert.equal(geometry.polygon(320,180,2).length,0);
    assert.equal(geometry.polygon(320,180,7.5).length,0);
});
test("polygon border inset is parallel actual edge intersection",()=>{
    for(const n of [3,5,6,7,8,9,10,12,13,64]){
        const v=geometry.polygon(320,180,n),q=geometry.insetPolygon(320,180,n,4);
        assert.equal(q.length,n);
        for(let i=0;i<n;i++){
            const a=v[i],b=v[(i+1)%n],dx=b[0]-a[0],dy=b[1]-a[1],len=Math.hypot(dx,dy);
            for(const p of [q[i],q[(i+1)%n]])assert.ok(Math.abs((p[0]-a[0])*(-dy/len)+(p[1]-a[1])*(dx/len)-4)<1e-7,[n,i,p]);
        }
    }
});
test("ellipse uses exact independent axes and inset, not rounded rectangle",()=>{
    const ops=[];
    const ctx={beginPath:()=>{},ellipse:(...v)=>ops.push(v)};
    assert.equal(geometry.path(ctx,320,180,true,0,4),true);
    assert.deepEqual(ops,[[4,4,312,172]]);
    const span=geometry.horizontalBounds(320,180,true,0,27);
    assert.ok(Math.abs(span.left-160*(1-Math.sqrt(1-.7*.7)))<1e-7);
    assert.ok(span.left>320*.12);
    assert.equal(geometry.horizontalBounds(320,180,true,0,90).left,0);
});

test("default four-point curved star exactly subdivides shipped Weather celestial quadratics",()=>{
    const seg=geometry.starSegments(10,10,4,453,true);
    const near=(actual,wanted)=>actual.forEach((v,i)=>assert.ok(Math.abs(v-wanted[i])<1e-8,[actual,wanted]));
    near(seg[0].tip,[5,0]);
    near(seg[0].first,[5.35,2.15]);
    near(seg[0].valley,[6.6,3.4]);
    near(seg[0].second,[7.85,4.65]);
    near(seg[0].next,[10,5]);
    assert.equal(geometry.starOutline(320,180,4,453,false).length,8);
});
test("all supported point counts and depth extremes stay finite within declared bounds",()=>{
    for(let n=3;n<=32;n++)for(const inner of [100,453,950])for(const curved of [true,false]){
        const points=geometry.starOutline(320,180,n,inner,curved);
        assert.equal(points.length,n*(curved?16:2));
        for(const [x,y] of points)assert.ok(Number.isFinite(x)&&Number.isFinite(y)&&x>=-1e-7&&x<=320+1e-7&&y>=-1e-7&&y<=180+1e-7,[n,inner,curved,x,y]);
    }
    assert.equal(geometry.starOutline(320,180,33,453,true).length,0);
});
