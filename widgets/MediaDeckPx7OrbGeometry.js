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

// Original radial roll primitive, retained for callers using deltas.
function rollMedia(q,dx,dy,radius) {
    return drag(q,dx*1.75,dy*1.75,radius);
}

// One undivided 3-D pose, with a continuously varying screen-space
// gesture. An outer, tangential sweep turns the current face in place;
// a pull across or towards the centre tips the globe. No mode latch:
// the same held gesture can move between both actions.
function smoothGesture(lo,hi,value) {
    const t=Math.max(0,Math.min(1,(value-lo)/(hi-lo)));
    return t*t*(3-2*t);
}
function gestureMedia(q,x0,y0,x1,y1,radius) {
    if (![x0,y0,x1,y1,radius].every(Number.isFinite) || radius<=0)
        return q;
    const dx=x1-x0,dy=y1-y0,distance=Math.hypot(dx,dy);
    if (!distance) return q;
    const r0=Math.hypot(x0,y0),r1=Math.hypot(x1,y1);
    const mx=(x0+x1)/2,my=(y0+y1)/2,mid=Math.hypot(mx,my);
    const tangent=mid>0 ? Math.abs(mx*dy-my*dx)/(mid*distance) : 0;
    // Radius and motion direction are independent evidence. A straight
    // chord near the rim should still roll unless it follows the rim.
    const spin=smoothGesture(.48,.78,Math.min(r0,r1)/radius)
        *smoothGesture(.75,.98,tangent);
    const lean=1-.99*spin;
    const sweep=Math.atan2(x0*y1-y0*x1,x0*x1+y0*y1);
    const rolled=rollMedia(q,dx*lean,dy*lean,radius);
    return spin>0 ? normalize(multiply(axis(0,0,1,1.03*sweep*spin),rolled)) : rolled;
}

function reverseHome() { return axis(1,0,0,Math.PI); }

function interpolate(from,to,t) {
    const p=Math.max(0,Math.min(1,t));
    const dot=from.reduce((sum,x,i)=>sum+x*to[i],0);
    const target=dot<0 ? to.map(x=>-x) : to;
    const angle=Math.acos(Math.min(1,Math.abs(dot)));
    if (p===1) return target;
    if (angle<1e-5) return normalize(from.map((x,i)=>x*(1-p)+target[i]*p));
    const a=Math.sin((1-p)*angle)/Math.sin(angle), b=Math.sin(p*angle)/Math.sin(angle);
    return normalize(from.map((x,i)=>x*a+target[i]*b));
}

function mediaPlane(q,sign,radius) {
    const origin=point(q,0,0,sign*radius*.16);
    const x=point(q,1,0,0), y=point(q,0,sign,0);
    const depth=face(q,sign).depth;
    return {origin,x,y,depth,alpha:Math.max(0,Math.min(1,depth/.09))};
}

// Calibrate the perspective so a unit sphere projects to the fixed
// circular socket, rather than growing as its near surface gets closer.
const focalRatio=3.8;
const sphereFactor=Math.sqrt(1-1/(focalRatio*focalRatio));
function viewFrame(q,radius) {
    const [w,x,y,z]=q;
    return {matrix:[1-2*(y*y+z*z),2*(x*y-w*z),2*(x*z+w*y),
        2*(x*y+w*z),1-2*(x*x+z*z),2*(y*z-w*x),
        2*(x*z-w*y),2*(y*z+w*x),1-2*(x*x+y*y)], focal:focalRatio*radius};
}
function viewVertex(camera,x,y,z) {
    const m=camera.matrix;
    const depth=m[6]*x+m[7]*y+m[8]*z;
    const scale=sphereFactor/(1-depth/camera.focal);
    return {x:(m[0]*x+m[1]*y+m[2]*z)*scale,
        y:(m[3]*x+m[4]*y+m[5]*z)*scale,z:depth};
}
function viewPoint(q,x,y,z,radius) {
    return viewVertex(viewFrame(q,radius),x,y,z);
}

function shelfCamera(q,sign,radius,depth) {
    const pose=mediaPlane(q,sign,radius);
    return Object.assign(pose,{origin:point(q,0,0,sign*radius*depth),
        focal:Math.max(1,radius*focalRatio), factor:sphereFactor});
}

// The Output plane is at .60 of the sphere radius, and its rectangular
// menu is projected independently of the centered cap. Fit both upper and
// lower bands in that plane's actual circular chord, outside the cap's
// paint AND input radius. Same equations work for the flat legacy reel.
function outputMenuBands(width,height,aperture,capRadius,scale=1) {
    if (![width,height,aperture,capRadius,scale].every(Number.isFinite)
        || Math.min(width,height,aperture,scale)<=0) return {upper:{x:0,y:0,width:0,height:0},lower:{x:0,y:0,width:0,height:0}};
    const cx=width/2,cy=height/2;
    const radius=Math.max(0,(aperture-3)/scale);
    const guard=(Math.max(0,capRadius)+4)/scale;
    const reach=Math.min(cy-1,radius*.78);
    const make=(start,end)=>{
        const h=Math.max(0,end-start);
        const w=h>0 ? Math.floor(Math.min(width*.94,2*Math.sqrt(Math.max(0,radius*radius
            -Math.max(Math.abs(start-cy),Math.abs(end-cy))**2)))) : 0;
        return {x:cx-w/2,y:start,width:w,height:h};
    };
    return {upper:make(Math.ceil(cy-reach),Math.floor(cy-guard)),
        lower:make(Math.ceil(cy+guard),Math.floor(cy+reach))};
}

// Invert the exact perspective used by ArtPlane and the carrier mesh.
// The input is relative to the sphere center, as is its painted projection.
function shelfLocalPoint(p, sx, sy) {
    if (!p || p.alpha<=0 || ![sx,sy].every(Number.isFinite)) return null;
    const f=p.factor, inv=1/p.focal;
    const a=f*p.x.x+sx*p.x.z*inv, b=f*p.y.x+sx*p.y.z*inv;
    const c=f*p.x.y+sy*p.x.z*inv, d=f*p.y.y+sy*p.y.z*inv;
    const e=sx*(1-p.origin.z*inv)-f*p.origin.x;
    const g=sy*(1-p.origin.z*inv)-f*p.origin.y;
    const det=a*d-b*c;
    if (Math.abs(det)<1e-7) return null;
    const x=(d*e-b*g)/det, y=(a*g-c*e)/det;
    return Number.isFinite(x) && Number.isFinite(y) ? {x,y} : null;
}

// The same blue, purple and rose finish already used by the transparent
// dome, sampled on the rotating shell rather than selected per flat face.
// Object-space grain follows the same surface through the equator/meridian.
function skinFinish(normal, light) {
    const z=normal.z, q=Math.abs(z);
    const polar=q*q*(3-2*q);
    const eq=[.23,.48,.71];
    const pole=z<0 ? [.34,.49,.72] : [.26,.62,.79];
    // Fine, shallow turned lines; use Cartesian phase so there is no
    // longitude discontinuity, even when looking directly at either pole.
    const grain=(.65*Math.cos(39*z+3.5*normal.x)
        +.35*Math.cos(56*z-2.8*normal.y))*(1-.70*polar);
    const response=.87+.22*light+.19*grain;
    const shine=Math.pow(light,6);
    return [Math.min(1,(eq[0]+(pole[0]-eq[0])*polar)*response),
            Math.min(1,(eq[1]+(pole[1]-eq[1])*polar)*response),
            Math.min(1,(eq[2]+(pole[2]-eq[2])*polar)*response),
            .21+.11*(1-polar)+.16*shine+.065*grain];
}

// Project names right on the front/back glass, not the flat media inside.
function glassInkPoint(camera,r,sign,x,y) {
    const shell=r*.96, sx=x/shell, sy=y/shell;
    const zz=1-sx*sx-sy*sy;
    if (zz<=0) return null;
    const p=viewVertex(camera,x,y*sign,sign*shell*Math.sqrt(zz));
    return p.z>shell*shell/camera.focal ? p : null;
}

function containsGlobePoint(x,y,r) {
    return Number.isFinite(x) && Number.isFinite(y) && r>0 && x*x+y*y<r*r;
}


// In software Qt leaves MultiEffect inactive. Bound the actual transformed
// glyph and its finite hash texture; fade only where it grazes the edge.
function fitGlassInk(radius,origin,dx,dy,halfWidth,halfHeight,padding) {
    if (!origin || !dx || !dy || radius<=0) return 0;
    const u=(halfWidth+padding)/.6,v=(halfHeight+padding)/.6;
    let maxR=0;
    for (const sx of [-u,u]) for (const sy of [-v,v]) {
        const x=origin.x+(dx.x-origin.x)*sx+(dy.x-origin.x)*sy;
        const y=origin.y+(dx.y-origin.y)*sx+(dy.y-origin.y)*sy;
        maxR=Math.max(maxR,Math.hypot(x,y));
    }
    return Math.max(0,Math.min(1,(radius-.75-maxR)/2));
}


function microphoneHome() { return axis(0,1,0,-Math.PI/2); }
function outputHome() { return axis(0,1,0,Math.PI/2); }
function outputPose(q) { return multiply(q,axis(0,1,0,-Math.PI/2)); }
function faceHome(name) {
    return name==="mic" ? microphoneHome() : name==="output" ? outputHome() : name==="tape" ? reverseHome() : identity();
}
// The physical face and its in-plane roll are separate. Choose the
// nearest cardinal detent using quaternion distance, including 180°.
function nearestFaceDetent(q,name) {
    const home=faceHome(name);
    let best=home, score=-1;
    for (let i=0;i<4;i++) {
        const candidate=multiply(axis(0,0,1,i*Math.PI/2),home);
        const similarity=Math.abs(q.reduce((sum,k,j)=>sum+k*candidate[j],0));
        if (similarity>score+1e-9) { score=similarity; best=candidate; }
    }
    return best;
}
function microphonePose(q) { return multiply(q,axis(0,1,0,Math.PI/2)); }
function nearestFace(q, fallback, allowMic, allowOutput=false) {
    const disc=face(q,1).depth,tape=-disc;
    const mic=allowMic ? face(microphonePose(q),1).depth : -2;
    const out=allowOutput ? face(outputPose(q),1).depth : -2;
    if (out>Math.max(disc,tape,mic)+1e-6) return "output";
    if (mic>Math.max(disc,tape,out)+1e-6) return "mic";
    if (Math.abs(disc-tape)<1e-6) return fallback==="tape" ? "tape" : "disc";
    return disc>tape ? "disc" : "tape";
}


// Track only actual motion around the viewing axis. Consecutive unit
// quaternions give a small relative rotation even at either half-turn.
function viewTwistDelta(previous, next) {
    const local=multiply(next,[previous[0],-previous[1],-previous[2],-previous[3]]);
    const polarity=local[0]<0 ? -1 : 1;
    return Math.hypot(local[0],local[3])>1e-7
        ? 2*Math.atan2(local[3]*polarity,local[0]*polarity) : 0;
}


// Absolute twist is coupled to the actual rolled orientation; around the
// antipodal singularity, use the local delta and reacquire without jumps.
function advanceCapTwist(previous, next, phase) {
    const predicted=phase+viewTwistDelta(previous,next);
    const confidence=Math.hypot(next[0],next[3]);
    if (confidence<.08) return predicted;
    const absolute=2*Math.atan2(next[3],next[0]);
    const error=Math.atan2(Math.sin(absolute-predicted),Math.cos(absolute-predicted));
    const weight=Math.min(1,(confidence-.08)/.22);
    return predicted+Math.max(-.12,Math.min(.12,error))*weight;
}

// The transient stack Loader borrows this session receipt. A completed
// detent is the only writer; settings retain the last actual media pose.
function initialRestState() {
    return {face:"disc", rotation:identity(), mediaFace:"disc", mediaRotation:identity()};
}
function rememberRestState(previous, face, rotation) {
    const pose=rotation.slice();
    const media=face==="disc" || face==="tape";
    return {face,rotation:pose,mediaFace:media ? face : previous.mediaFace,
        mediaRotation:media ? pose.slice() : previous.mediaRotation.slice()};
}

// Side controls ride the same curved outer skin as GlassRibbon. Their
// QQuickItem geometry is kept in the existing ArtPlane coordinate system;
// invert its perspective so native Qt hit mapping and its painted tangent
// share one physical transform. Lay menu distances out as radial arc
// lengths on the sphere instead of flattening them into an orthographic
// XY patch. The center retains the useful scale while peripheral rows
// wrap visibly around the same shell; no separate fake lens or clipping.
function curvedMenuPoint(surface,u,v) {
    if (!surface?.camera || !surface.plane || !(surface.radius>0)) return null;
    const shell=surface.radius*.96, rho=Math.hypot(u,v);
    const arc=rho/surface.radius*1.08;
    const gain=rho>1e-7 ? shell*Math.sin(arc)/rho : shell*1.08/surface.radius;
    const p=viewVertex(surface.camera,u*gain,v*gain,shell*Math.cos(arc));
    if (p.z<=shell*shell/surface.camera.focal) return null;
    const plane=shelfLocalPoint(surface.plane,p.x,p.y);
    return plane ? {x:plane.x,y:plane.y,screenX:p.x,screenY:p.y,margin:p.z-(surface.radius*.96)**2/surface.camera.focal} : null;
}
function curvedMenuFrame(surface,u,v,w,h) {
    if (![u,v,w,h].every(Number.isFinite) || w<=0 || h<=0) return null;
    const c=curvedMenuPoint(surface,u,v), dx=curvedMenuPoint(surface,u+.6,v), dy=curvedMenuPoint(surface,u,v+.6);
    if (!c || !dx || !dy) return null;
    const a=(dx.x-c.x)/.6,b=(dy.x-c.x)/.6,d=(dx.y-c.y)/.6,e=(dy.y-c.y)/.6;
    const det=a*e-b*d;
    if (!Number.isFinite(det) || Math.abs(det)<.0001) return null;
    const outline=[],screen=[]; let clearance=Infinity;
    const edge=(x0,y0,x1,y1)=>{
        for (let i=0;i<8;i++) {
            const x=x0+(x1-x0)*i/8,y=y0+(y1-y0)*i/8;
            const p=curvedMenuPoint(surface,u+x,v+y);
            if (!p) return false;
            const sx=p.x-c.x,sy=p.y-c.y;
            outline.push({x:w/2+(e*sx-b*sy)/det,y:h/2+(a*sy-d*sx)/det});
            screen.push({x:p.screenX,y:p.screenY});
            clearance=Math.min(clearance,p.margin);
        }
        return true;
    };
    const x=w/2,y=h/2;
    if (!edge(-x,-y,x,-y) || !edge(x,-y,x,y) || !edge(x,y,-x,y) || !edge(-x,y,-x,-y)) return null;
    const left=Math.min(...outline.map(p=>p.x)),right=Math.max(...outline.map(p=>p.x));
    const top=Math.min(...outline.map(p=>p.y)),bottom=Math.max(...outline.map(p=>p.y));
    return {a,b,d,e,tx:x+c.x-u-a*x-b*y,ty:y+c.y-v-d*x-e*y,outline,screen,
        bounds:{x:left,y:top,width:right-left,height:bottom-top},
        opacity:Math.max(0,Math.min(1,clearance/(surface.radius*.08)))};
}
// Resolve a glyph or small ink segment through the *same* row tangent
// inverse, then give the ink its own local tangent on the continuous shell.
function curvedMenuChildFrame(surface,parent,u,v,pw,ph,x,y,w,h) {
    if (!parent || ![u,v,pw,ph,x,y,w,h].every(Number.isFinite)) return null;
    const det=parent.a*parent.e-parent.b*parent.d;
    if (Math.abs(det)<1e-7) return null;
    function local(px,py) {
        const p=curvedMenuPoint(surface,u+px-pw/2,v+py-ph/2);
        if (!p) return null;
        const dx=p.x-u+pw/2-parent.tx,dy=p.y-v+ph/2-parent.ty;
        return {x:(parent.e*dx-parent.b*dy)/det,y:(parent.a*dy-parent.d*dx)/det};
    }
    const cx=x+w/2,cy=y+h/2,c=local(cx,cy),dx=local(cx+.6,cy),dy=local(cx,cy+.6);
    if (!c || !dx || !dy) return null;
    const a=(dx.x-c.x)/.6,b=(dy.x-c.x)/.6,d=(dx.y-c.y)/.6,e=(dy.y-c.y)/.6;
    return {a,b,d,e,tx:c.x-x-a*w/2-b*h/2,ty:c.y-y-d*w/2-e*h/2};
}
function curvedMenuContains(points,x,y) {
    if (!points || points.length<3) return false;
    let inside=false;
    for (let i=0,j=points.length-1;i<points.length;j=i++) {
        const a=points[i],b=points[j];
        if ((a.y>y)!==(b.y>y) && x<(b.x-a.x)*(y-a.y)/(b.y-a.y)+a.x) inside=!inside;
    }
    return inside;
}
