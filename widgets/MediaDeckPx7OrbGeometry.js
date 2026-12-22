.pragma library

function identity() { return [1,0,0,0]; }
function normalize(q) { const n=Math.hypot(...q); return q.map(x=>x/n); }
function multiply(p,q) {
    const [a,b,c,d]=p, [e,f,g,h]=q;
    return [a*e-b*f-c*g-d*h,a*f+b*e+c*h-d*g,a*g-b*h+c*e+d*f,a*h+b*g-c*f+d*e];
}
function axis(x,y,z,angle) {
    const n=Math.hypot(x,y,z);
    const s=n ? Math.sin(angle/2)/n : 0;
    return [Math.cos(angle/2),x*s,y*s,z*s];
}
function drag(q,dx,dy,radius) {
    const distance=Math.hypot(dx,dy);
    if (!distance || radius<=0) return q;
    return normalize(multiply(axis(-dy,dx,0,distance/radius),q));
}
function point(q,x,y,z) {
    const v = multiply(multiply(q,[0,x,y,z]),[q[0],-q[1],-q[2],-q[3]]);
    return {x:v[1],y:v[2],z:v[3]};
}
function face(q,sign) {
    const n=point(q,0,0,sign);
    return {depth:n.z, visible:n.z>1e-6};
}

// Unit sphere coordinates (z is the rotor's own front/back axis).
function skin(latitude, longitude) {
    const lat=Math.cos(latitude);
    return {x:lat*Math.cos(longitude), y:lat*Math.sin(longitude), z:Math.sin(latitude)};
}

function settle(start, progress) {
    const p=Math.max(0,Math.min(1,progress));
    const q=start[0]<0 ? start.map(x=>-x) : start;
    const angle=Math.acos(Math.max(-1,Math.min(1,q[0])));
    if (angle<1e-6 || p===1) return identity();
    const ratio=Math.sin((1-p)*angle)/Math.sin(angle);
    return normalize([Math.cos((1-p)*angle),q[1]*ratio,q[2]*ratio,q[3]*ratio]);
}
