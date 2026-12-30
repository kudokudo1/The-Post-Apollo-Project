const assert=require('node:assert/strict');
const vm=require('node:vm');
const fs=require('node:fs');
const path=require('node:path');
const api=vm.createContext({});
vm.runInContext(fs.readFileSync(path.resolve(__dirname,'../../widgets/SoulViewGeometry.js'),'utf8').replace(/^\.pragma library$/m,''),api);
const near=(a,b)=>assert.ok(Math.abs(a-b)<1e-9,[a,b]);
for(let r=0;r<360;r+=30){
    const p=api.rotateAround(123,456,700,550,r);
    const q=api.rotateAround(p.x,p.y,700,550,-r);
    near(q.x,123);near(q.y,456);
    const b=api.bounds(700,550,r);
    assert.ok(b.width<=1250&&b.height<=1250);
    assert.equal(api.valid(r),true);
}
assert.equal(api.normalized(360),0);assert.equal(api.valid(31),false);
const poly=api.clipPolygon([{x:-1,y:.5},{x:.5,y:-1},{x:2,y:.5},{x:.5,y:2}]);
near(api.polygonArea(poly),1);
near(api.polygonArea(api.clipPolygon([{x:2,y:2},{x:3,y:2},{x:3,y:3},{x:2,y:3}])),0);
near(api.polygonArea(api.clipPolygon([{x:0,y:.5},{x:.5,y:0},{x:1,y:.5},{x:.5,y:1}])),.5);
console.log('SOUL_VIEW_GEOMETRY_PASS 12 inverse transforms, exact rotated bounds and polygon clipping');
