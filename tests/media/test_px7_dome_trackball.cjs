const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const root = path.join(__dirname, '../..');
const read = pathName => fs.readFileSync(path.join(root,pathName),'utf8');
const m = vm.runInNewContext(read('components/Px7DomeTrackball.js')+
    '\n({home,move,bound,projection,wheel,legitimateDrag,nearestDegreeOffset,speed,wantsReverse,decay,spring})');
const p = m.home(), r=125;
const n = m.projection(p,r);
assert.deepEqual(Object.values(n).map(x=>x+0),[1,0,0,1,0,0]);
const d = m.move(p,0,0,38,-27,r);
assert.ok(d.yaw>0 && d.pitch<0);
const w = m.wheel(d,120);
assert.ok(w.pitch>d.pitch && w.yaw===d.yaw && w.twist===d.twist);
assert.ok(!m.legitimateDrag(0,0,3,4) && m.legitimateDrag(0,0,6,0));
assert.ok(m.move(p,r,0,0,r,r).twist>1);
const edge = m.projection(m.bound(1000,-500,800),r);
assert.ok(Math.hypot(edge.x,edge.y)<=r*.32);
assert.ok(edge.a*edge.d-edge.b*edge.c>.70);
assert.equal(m.move(p,0,0,NaN,20,r),p);
assert.equal(m.wheel(p,0),p);
assert.ok(Math.abs(m.nearestDegreeOffset(355,5)+10)<1e-8);

assert.ok(!m.wantsReverse(m.bound(.45,0,0),m.home(),true)); // exact tie stays
assert.ok(!m.wantsReverse(m.bound(.58,0,0),m.home(),false)); // open/capture remains same
assert.ok(m.wantsReverse(m.bound(.15,0,0),{pitch:4},true)); // fast throw crosses
assert.ok(m.wantsReverse(m.bound(-.56,0,0),m.home(),true)); // other direction also crosses
assert.ok(m.decay({pitch:4,yaw:-4,twist:9},.3).pitch<.03);
let f={pose:m.bound(.33,.30,1.25),velocity:{pitch:4,yaw:4,twist:9}};
let prior=f.pose;
f=m.spring(f.pose,f.velocity,.016);
assert.ok(f.pose.twist>prior.twist && Math.abs(f.pose.twist-prior.twist)<.16);
for (let i=0;i<55 && !f.done;i++) f=m.spring(f.pose,f.velocity,.016);
assert.ok(f.done);
assert.deepEqual(Object.values(f.pose),[0,0,0]);

const q = read('widgets/MediaDeckW.qml');
const shutter = q.slice(q.indexOf('const aperture=wellRadius-1.5'),q.indexOf('// Paint the stationary inside lip'));
assert.ok(shutter.indexOf('ctx.arc(c,c,aperture')<shutter.indexOf('ctx.rotate(pose)'));
const angle = vm.runInNewContext(q.match(/readonly property real reelSeamAngle: ([^\n]+)/)[1]);
assert.match(q,/function paintReelEtching[\s\S]*?ctx\.rotate\(reelSeamAngle\)/);
const platePaint = q.slice(q.indexOf('                if (faceSplit <= 0) {'), q.indexOf('// Paint the stationary inside lip'));
assert.doesNotMatch(platePaint,/ctx\.stroke/);
const halves = shutter.slice(shutter.indexOf('for (const dir'), shutter.lastIndexOf('}')) + '}';
for (const c of [70,125]) for (const phase of [-721,-90,0,71,180,359,410]) {
    for (const faceSplit of [0,.00001,.25,1]) {
        let x=0,y=0,a=0;
        const clips=[],painted=[],stack=[]; let path=[];
        const project=(u,v)=>[x+Math.cos(a)*u-Math.sin(a)*v,y+Math.sin(a)*u+Math.cos(a)*v];
        const ctx={
            save(){stack.push([x,y,a]);}, restore(){[x,y,a]=stack.pop();},
            translate(u,v){[x,y]=project(u,v);}, rotate(r){a+=r;}, beginPath(){path=[];},
            moveTo(u,v){path.push(project(u,v));},
            lineTo(u,v){path.push(project(u,v));}, closePath(){},
            clip(){
                const mid=(p,q)=>p.map((v,i)=>(v+q[i])/2);
                const origin=mid(path[0],path[1]);
                clips.push([origin,path[1],mid(origin,mid(path[2],path[3])),a]);
            }
        };
        vm.runInNewContext(halves,{ctx,c,breakawayDegrees:phase,reelSeamAngle:angle,faceSplit,
            paintRegularPlate:()=>painted.push([...project(c,c),a])});
        const axis=phase*Math.PI/180+angle;
        const expectedShift=c*1.05*faceSplit;
        const near=(p,t)=>assert.ok(Math.abs(p-t)<1e-8);
        assert.equal(clips.length,2);
        clips.forEach(([origin,leading,inside,rotation],i)=>{
            const dir=i===0?-1:1;
            near(origin[0],c-dir*Math.sin(axis)*expectedShift);
            near(origin[1],c+dir*Math.cos(axis)*expectedShift);
            near(leading[0]-origin[0],c*Math.cos(axis));
            near(leading[1]-origin[1],c*Math.sin(axis));
            near(inside[0]-origin[0],-dir*c/2*Math.sin(axis));
            near(inside[1]-origin[1],dir*c/2*Math.cos(axis));
            near(painted[i][2],rotation); near(painted[i][0],origin[0]); near(painted[i][1],origin[1]);
        });
    }
}
assert.match(q,/breakawayDegrees = rotation/);
const gesture=q.slice(q.indexOf('id: domeTrackball'),q.indexOf('// Keep the same short-middle gesture'));
assert.match(gesture,/acceptedButtons: Qt.LeftButton/);
assert.match(gesture,/disc.diameter\/2[\s\S]*mouse.accepted=false/);
assert.match(gesture,/!domeTrackball\.rackControls/);
assert.doesNotMatch(gesture,/eject|takePort|reelPointer|playback/);
assert.match(q,/if \(savedTakeHub\) \{\s+ctx.beginPath\(\);\s+ctx.arc\(c,c,takeReel.wellRadius,[^\n]+\);\s+ctx.clip\(\);\s+reelTakeScreen\.item\.applySurfacePose/);
assert.match(q,/id: reverseCap[\s\S]*anchors\.horizontalCenterOffset: takeMenu\.surfaceProjection\.x/);
console.log('PASS PX-7 bounded trackball, shared crown and cap, separate media ownership, rolled seam and fixed aperture');
