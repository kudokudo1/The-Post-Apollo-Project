const fs=require('node:fs'), vm=require('node:vm'), assert=require('node:assert/strict');
const {mountedSocketFrame}=vm.runInNewContext(fs.readFileSync(require('node:path').join(__dirname,'../../widgets/MediaDeckCordGeometry.js'),'utf8').replace(/^\.pragma library/,'')+'\n({mountedSocketFrame})');
const local={x:7,y:6.4}, socket={};
for (const degrees of [0,-90,90,180,45]) for (const move of [0,137]) {
  const t=degrees*Math.PI/180, c=Math.cos(t),s=Math.sin(t);
  function project(object,x,y) {assert.equal(object,socket); return {x:50+move+1.3*(x*c-y*s),y:300+1.3*(x*s+y*c)};}
  const pose=mountedSocketFrame(socket,local,project);
  assert.deepEqual(pose.point,project(socket,local.x,local.y));
  assert(Math.abs(pose.angle-degrees)<1e-9);
  if (degrees%90===0) assert.equal(pose.angle,degrees);
}
assert.equal(mountedSocketFrame(socket,local,()=>null),null);
assert.equal(mountedSocketFrame(socket,local,()=>({x:1,y:2})),null);
console.log('socket-owned contact, cardinal and diagonal pose, moving parent, absent and degenerate pose pass');
