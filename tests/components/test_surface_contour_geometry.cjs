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
