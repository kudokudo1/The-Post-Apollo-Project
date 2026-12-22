// Screen-local arcball: pitch/yaw are deliberately bounded by the rim.
// Twist wraps at 2pi, and no coordinate comes from the recording motor.
const maxLean = .60;
const dragThreshold = 5;
function home() { return {pitch:0, yaw:0, twist:0}; }
function finite(v) { return Number.isFinite(v) ? v : 0; }
function clamp(v,lo,hi) { return Math.max(lo,Math.min(hi,v)); }
function wrap(a) { return Math.atan2(Math.sin(a),Math.cos(a)); }
function legitimateDrag(x0,y0,x1,y1) {
    return Math.hypot(x1-x0,y1-y0)>dragThreshold;
}
function move(pose,x0,y0,x1,y1,radius) {
    if (![x0,y0,x1,y1,radius].every(Number.isFinite) || radius<1) return pose;
    const centerWeight=clamp((Math.min(Math.hypot(x0,y0),Math.hypot(x1,y1))/radius-.42)/.57,0,1);
    const sweep=wrap(Math.atan2(y1,x1)-Math.atan2(y0,x0));
    // Around the edge favour twist; a radial or central pull tips the face.
    return bound(pose.pitch+(y1-y0)*(.96-.50*centerWeight)/radius,
        pose.yaw+(x1-x0)*(.96-.50*centerWeight)/radius,
        pose.twist+sweep*centerWeight);
}
function bound(pitch,yaw,twist) {
    pitch=finite(pitch); yaw=finite(yaw);
    const length=Math.hypot(pitch,yaw), scale=length>maxLean ? maxLean/length : 1;
    return {pitch:pitch*scale,yaw:yaw*scale,twist:wrap(finite(twist))};
}
function wheel(pose,amount) {
    if (!Number.isFinite(amount) || amount===0) return pose;
    return bound(pose.pitch+clamp(amount,-180,180)/780,pose.yaw,pose.twist);
}
function projection(pose,radius,plane=.32) {
    const p=pose.pitch, y=pose.yaw, t=pose.twist;
    const sx=Math.sin(y), sy=Math.sin(p), cx=Math.cos(y), cy=Math.cos(p);
    const ct=Math.cos(t), st=Math.sin(t);
    // Rotated crown basis, orthographic under a fixed circular socket.
    const skew=-sx*sy, depth=Math.max(0,finite(radius))*plane;
    return {a:cx*ct+skew*st,b:cy*st,c:-cx*st+skew*ct,d:cy*ct,
        x:depth*sx*cy,y:depth*sy};
}
// Sample the same rotor on a curved glass crown rather than on its
// tangent plane. The disc and the physical cap have their own seat depths.
function glassPoint(pose,radius,u,v) {
    const sag=Math.sqrt(Math.max(0,1-u*u-v*v));
    const m=projection(pose,radius,.42+.32*(sag-1));
    return {x:radius*(m.a*u+m.c*v)+m.x,
        y:radius*(m.b*u+m.d*v)+m.y};
}
function nearestDegreeOffset(from,to) { return wrap((from-to)*Math.PI/180)*180/Math.PI; }

// The two face detents share one small optical free-play envelope; faster
// throws can cross the latch without letting the crown leave its recess.
function speed(previous,next,seconds) {
    const dt=clamp(finite(seconds),.016,.085);
    return {pitch:clamp((next.pitch-previous.pitch)/dt,-4,4),
        yaw:clamp((next.yaw-previous.yaw)/dt,-4,4),
        twist:clamp(wrap(next.twist-previous.twist)/dt,-9,9)};
}
function wantsReverse(pose,velocity,allowed) {
    if (!allowed) return false;
    const forecast=finite(pose.pitch)+clamp(finite(velocity.pitch),-4,4)*.12;
    return Math.abs(forecast)>.45;
}
function decay(velocity,seconds) {
    const keep=Math.exp(-17*clamp(finite(seconds),0,.35));
    return {pitch:velocity.pitch*keep,yaw:velocity.yaw*keep,twist:velocity.twist*keep};
}
function spring(pose,velocity,seconds) {
    const dt=clamp(finite(seconds),0,.022);
    const step=(x,v)=>v+(-175*x-23*v)*dt;
    const v={pitch:step(pose.pitch,velocity.pitch),yaw:step(pose.yaw,velocity.yaw),
        twist:step(pose.twist,velocity.twist)};
    const next=bound(pose.pitch+v.pitch*dt,pose.yaw+v.yaw*dt,pose.twist+v.twist*dt);
    const done=Math.max(Math.abs(next.pitch),Math.abs(next.yaw),Math.abs(next.twist))<.004
        && Math.max(Math.abs(v.pitch),Math.abs(v.yaw),Math.abs(v.twist))<.035;
    return {pose:done ? home() : next,velocity:done ? home() : v,done};
}
