const fs=require('node:fs'),vm=require('node:vm'),assert=require('node:assert/strict');
const path=require('node:path');const root=path.resolve(__dirname,'../../');
const ctx=vm.createContext({});vm.runInContext(fs.readFileSync(path.join(root,'widgets/MediaDeckPx7OrbGeometry.js'),'utf8').replace(/^\.pragma library\n/,''),ctx);
const surface=(q,r)=>({camera:ctx.viewFrame(q,r),plane:ctx.shelfCamera(q,1,r,.60),radius:r});
function check(q,r,u,v,w,h){
 const mesh=ctx.curvedMenuFrame(surface(q,r),u,v,w,h); assert.ok(mesh);
 assert.equal(mesh.outline.length,32);assert.equal(mesh.screen.length,32);
 assert.ok(ctx.curvedMenuContains(mesh.outline,w/2,h/2));assert.ok(!ctx.curvedMenuContains(mesh.outline,-50,-50));
 for (const p of mesh.screen) assert.ok(Math.hypot(p.x,p.y)<r+.01);
 // A true projected top rim is not straight in the local tangent artwork.
 const [a,b,c]=[mesh.outline[0],mesh.outline[4],mesh.outline[8]];
 assert.ok(Math.abs(b.y-(a.y+c.y)/2)>.05,`flat edge ${JSON.stringify([a,b,c])}`);
 return mesh;
}
for(const r of [72,95,120])for(const sign of [-1,1]){
 const home=ctx.identity(), u=0,v=sign*r*.48,w=r*1.02,h=r*.14;
 const a=check(home,r,u,v,w,h);
 // The old orthographic UV form had only a perspective bow. The new
 // radial arc follows the actual sphere and doubles that curvature.
 const s=surface(home,r), center=ctx.curvedMenuPoint(s,0,v), edge=ctx.curvedMenuPoint(s,w/2,v);
 const oldCenter=ctx.glassInkPoint(s.camera,r,1,0,v*.90), oldEdge=ctx.glassInkPoint(s.camera,r,1,w/2*.90,v*.90);
 assert.ok(Math.abs(center.screenY-edge.screenY)>Math.abs(oldCenter.y-oldEdge.y)*1.8);
 assert.ok(a.bounds.width>0&&a.bounds.height>0);
 const x=w*.12,y=h*.1,gw=w*.08,gh=h*.8;
 const g=ctx.curvedMenuChildFrame(s,a,u,v,w,h,x,y,gw,gh);
 assert.ok(g, "glyph tangent follows exact same skin");
 const lx=x+g.tx+g.a*gw/2+g.b*gh/2,ly=y+g.ty+g.d*gw/2+g.e*gh/2;
 const actual=ctx.curvedMenuPoint(s,u+x+gw/2-w/2,v+y+gh/2-h/2);
 assert.ok(Math.abs(u-w/2+a.tx+a.a*lx+a.b*ly-actual.x)<1e-6);
 assert.ok(Math.abs(v-h/2+a.ty+a.d*lx+a.e*ly-actual.y)<1e-6);
 assert.ok(Math.abs(g.d)>.025,"label must lean, not just its row outline");
 const cap=ctx.viewPoint(home,r*.236,0,r*.695,r).x;
 assert.ok(a.screen.every(p=>Math.hypot(p.x,p.y)>cap+2),'cap exclusion');
 const b=check(ctx.axis(0,1,0,.25*sign),r,u,v,w,h);
 assert.notEqual(b.a,a.a);assert.notEqual(b.tx,a.tx); // same skin follows the quaternion.
}
assert.equal(ctx.curvedMenuFrame(surface(ctx.axis(0,1,0,Math.PI),80),0,40,40,10),null);
console.log('PX7_CURVED_SIDE_SURFACE_PASS actual spherical skin, curved edges, cap/rim, orientation, native tangent inverse');
