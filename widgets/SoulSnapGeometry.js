// Document-space ruler geometry. No visual-grid, artwork or camera ownership.
// Logical reference points may live outside the document. One million
// normalized page widths/heights is beyond the editable workspace range;
// it bounds malformed receipts without imposing a page-edge restriction.
var MAX_ANCHOR=1000000;
function anchorCoordinate(x){return Number.isFinite(x)&&x>=-MAX_ANCHOR&&x<=MAX_ANCHOR;}
function validAnchor(p){return Array.isArray(p)&&p.length===2&&p.every(anchorCoordinate);}
function clamp(v,lo,hi){return Math.max(lo,Math.min(hi,v));}
function fixed(v){return Math.round(v*100000)/100000;}
function angle(dx,dy){return (Math.round(Math.atan2(dy,dx)*180/Math.PI)%180+180)%180;}
function calibrate(mode,x,y,w,h,prior){
    if(![2,3,4,9].includes(mode)||!calibrationPoint(x,y,w,h))return null;
    const dx=x-w/2,dy=y-h/2,d=Math.hypot(dx,dy),spacing=d<2?(prior?.spacing??32):clamp(Math.round(d/3),4,512);
    if(mode===2)return {angle:d<2?(prior?.angle??0):angle(dx,dy),spacing:spacing};
    if(mode===3)return {x:fixed(x/w),y:fixed(y/h),spacing:spacing};
    if(mode===9)return {x:fixed(x/w),y:fixed(y/h)};
    return {x:fixed(x/w),y:fixed(y/h),step:prior?.step??30};
}
// Only actual staged points (including the pointer candidate) are marked
// during calibration, not the provisional geometry's completion anchors.
// A committed origin or explicit control points remain in document space.
function anchorPoints(spec){
    if(!spec)return [];
    const source=Array.isArray(spec.calibrationPoints)?spec.calibrationPoints:Array.isArray(spec.points)?spec.points:
        Number.isFinite(spec.x)&&Number.isFinite(spec.y)?[[spec.x,spec.y]]:[];
    return source.filter(validAnchor);
}
function calibrationPoint(x,y,w,h){
    if(![x,y,w,h].every(Number.isFinite)||w<=0||h<=0)return null;
    const p=[fixed(x/w),fixed(y/h)];return validAnchor(p)?p:null;
}
function distance(a,b){return Math.hypot(a[0]-b[0],a[1]-b[1]);}
function documentPoint(p,w,h){return [p[0]*w,p[1]*h];}
function circleFit(points,w,h){
    if(!Array.isArray(points)||points.length!==3||!points.every(validAnchor))return null;
    const [a,b,c]=points.map(p=>documentPoint(p,w,h));
    const u=sub(b,a),v=sub(c,a),cross=u[0]*v[1]-u[1]*v[0],scale=Math.max(distance(a,b),distance(a,c),distance(b,c));
    if(!Number.isFinite(scale)||scale<2||Math.abs(cross)<Math.max(1e-6,scale*scale*.001))return null;
    const uu=dot(u,u),vv=dot(v,v),o=[a[0]+(uu*v[1]-vv*u[1])/(2*cross),a[1]+(u[0]*vv-v[0]*uu)/(2*cross)],r=distance(o,a);
    if(!Number.isFinite(r)||r<1||r>Math.max(w,h)*MAX_ANCHOR)return null;
    const t=p=>Math.atan2(p[1]-o[1],p[0]-o[0]),start=t(a),middle=t(b),end=t(c),tau=2*Math.PI;
    const positive=x=>(x%tau+tau)%tau;
    const sweep=positive(middle-start)<=positive(end-start)?positive(end-start):positive(end-start)-tau;
    return Math.abs(sweep)<1e-4?null:{o:o,r:r,start:start,sweep:sweep};
}
// Point mode has no count-driven completion. The safety bound fits the
// existing 16 KiB layout receipt and keeps all points in the paint budget.
var MAX_PERSPECTIVE_POINTS=256;
function distinctPerspectivePoint(points,p,w,h){
    return Array.isArray(points)&&points.length<MAX_PERSPECTIVE_POINTS
        &&validAnchor(p)&&!points.some(q=>distance(documentPoint(q,w,h),documentPoint(p,w,h))<4);
}
function calibrationValue(mode,points,w,h){
    if(!Array.isArray(points)||!points.every(validAnchor)||![w,h].every(Number.isFinite)||w<=0||h<=0)return null;
    if(mode===5&&points.length===2){
        const d=distance(documentPoint(points[0],w,h),documentPoint(points[1],w,h));
        return Number.isFinite(d)&&d>=4?{points:points.map(p=>p.slice())}:null;
    }
    if(mode===6&&points.length===4&&vanishingGeometry(points,w,h))return {points:points.map(p=>p.slice())};
    if(mode===7&&points.length===3&&circleFit(points,w,h))return {points:points.map(p=>p.slice())};
    if(mode===8&&points.length>=1&&points.length<=MAX_PERSPECTIVE_POINTS){
        if(!points.every(validAnchor))return null;
        const pp=points.map(p=>documentPoint(p,w,h));
        if(pp.some((p,i)=>pp.some((q,j)=>j<i&&distance(p,q)<4)))return null;
        return {points:points.map(p=>p.slice())};
    }
    return null;
}
// Two independent reference segments, extended as infinite lines. The
// intersection is affine-invariant in normalized page coordinates; parallel
// or numerically unstable references are refused rather than invented.
function vanishingGeometry(points,w,h){
    if(!Array.isArray(points)||points.length!==4||!points.every(validAnchor)||!Number.isFinite(w)||!Number.isFinite(h)||w<=0||h<=0)return null;
    const [a,b,c,d]=points,u=sub(b,a),v=sub(d,c),pp=points.map(p=>documentPoint(p,w,h));
    const du=sub(pp[1],pp[0]),dv=sub(pp[3],pp[2]),lu=Math.hypot(...du),lv=Math.hypot(...dv);
    if(lu<4||lv<4)return null;
    const cross=(x,y)=>x[0]*y[1]-x[1]*y[0],det=cross(u,v);
    if(Math.abs(det)>Math.max(1e-12,Math.hypot(...u)*Math.hypot(...v)*1e-7)){
        const t=cross(sub(c,a),v)/det,intersection=pointOn(a,u,t);
        if(validAnchor(intersection))return {kind:"finite",point:documentPoint(intersection,w,h)};
    }
    // Parallel references have a vanishing point at infinity, not an
    // arbitrary distant finite point. Average aligned directions for the
    // numerical near-parallel limit, preserving the two actual references.
    const aDir=du.map(x=>x/lu),bDir=dv.map(x=>x/lv),sign=dot(aDir,bDir)<0?-1:1;
    const sum=[aDir[0]+sign*bDir[0],aDir[1]+sign*bDir[1]],length=Math.hypot(...sum),direction=sum.map(x=>x/length),normal=[-direction[1],direction[0]];
    const separation=Math.abs(dot(sub(pp[2],pp[0]),normal));
    return {kind:"parallel",direction:direction,origin:pp[0],spacing:separation>=4?separation:32};
}
function vanishingIntersection(points,w,h){const g=vanishingGeometry(points,w,h);return g?.kind==="finite"?g.point:null;}
// Curvilinear drawing construction: opposite vanishing poles define two
// circle families; a fifth vanishing point adds the central straight rays.
// The pole axes must cross (not be parallel); no physical lens parameters
// are inferred from arbitrary user-authored pole coordinates.
function curvedCalibrationValue(kind,points,w,h){
    const count=kind==="four"?4:kind==="five"?5:0;
    if(!count||points?.length!==count||!calibrationValue(8,points,w,h))return null;
    const pp=points.map(p=>documentPoint(p,w,h)),u=sub(pp[1],pp[0]),v=sub(pp[3],pp[2]);
    const cross=u[0]*v[1]-u[1]*v[0];
    return Math.abs(cross)>Math.max(1e-8,Math.hypot(...u)*Math.hypot(...v)*1e-9)?{points:points.map(p=>p.slice())}:null;
}
function tentativeCurvedCalibration(kind,staged,hover,w,h,prior){
    const count=kind==="four"?4:5,authored=staged.concat(hover?[hover]:[]);
    if(authored.length>=count)return curvedCalibrationValue(kind,authored,w,h);
    const defaults=[[-.15,.5],[1.15,.5],[.5,-.15],[.5,1.15],[.5,.5]];
    const saved=prior?.points??defaults;
    const candidate=authored.concat(saved.slice(authored.length,count));
    let valid=curvedCalibrationValue(kind,candidate,w,h);if(valid)return valid;
    const fallback=authored.concat(defaults.slice(authored.length,count));
    valid=curvedCalibrationValue(kind,fallback,w,h);if(valid)return valid;
    const alternatives=defaults.concat([[.1,.1],[.9,.1],[.9,.9],[.1,.9],[.25,.5],[.75,.5],[.5,.25],[.5,.75]]);
    for(const base of [candidate,fallback])for(let i=authored.length;i<count;i++)for(const p of alternatives){
        const next=base.slice();next[i]=p;
        valid=curvedCalibrationValue(kind,next,w,h);if(valid)return valid;
    }
    return null;
}
// A provisional full geometry is display-only. Retain the user's staged
// points, move the current hover anchor and fill only not-yet-placed circle
// or arc anchors from the prior saved calibration (with bounded alternatives
// when those positions would make a degenerate preview). Point mode needs no
// invented anchors: each authored/hovered vanishing point is a valid guide.
function tentativeCalibration(mode,staged,hover,count,w,h,prior){
    if(!Array.isArray(staged))return null;
    const points=staged.concat(hover?[hover]:[]);
    if(mode===8)return calibrationValue(8,points.length?points:prior?.points,w,h);
    if(mode===6)return {points:points.map(p=>p.slice())};
    if(![5,7].includes(mode))return null;
    if(points.length>=count)return calibrationValue(mode,points,w,h);
    const alternatives=[[.5,.5],[.25,.25],[.75,.25],[.75,.75],[.25,.75],[0,0],[1,0],[1,1],[0,1],[.5,0],[1,.5],[.5,1],[0,.5]];
    function complete(current){
        if(current.length===count)return calibrationValue(mode,current,w,h);
        const saved=prior?.points?.[current.length],candidates=saved?[saved].concat(alternatives):alternatives;
        for(const p of candidates){
            const result=complete(current.concat([p]));
            if(result)return result;
        }
        return null;
    }
    return complete(points);
}
function curvePoint(o,r,t){return [o[0]+r*Math.cos(t),o[1]+r*Math.sin(t)];}
function nearestAngle(curve,p,last){
    const tau=Math.PI*2,raw=Math.atan2(p[1]-curve.o[1],p[0]-curve.o[0]);
    const nearest=raw+Math.round((last-raw)/tau)*tau;
    if(curve.sweep===undefined)return nearest;
    const low=Math.min(curve.start,curve.start+curve.sweep),high=Math.max(curve.start,curve.start+curve.sweep);
    let best=low,error=Infinity;
    for(const a of [nearest-tau,nearest,nearest+tau]){const q=clamp(a,low,high),err=distance(curvePoint(curve.o,curve.r,q),p);if(err<error){best=q;error=err;}}
    return best;
}
function direction(degrees){const a=degrees*Math.PI/180;return [Math.cos(a),Math.sin(a)];}
function dot(p,d){return p[0]*d[0]+p[1]*d[1];}
function sub(a,b){return [a[0]-b[0],a[1]-b[1]];}
function lineBounds(o,d,rect,ray=false){
    let low=ray?0:-Infinity,high=Infinity;
    for(let i=0;i<2;i++){
        if(Math.abs(d[i])<1e-9){if(o[i]<rect[i]-1e-7||o[i]>rect[i+2]+1e-7)return null;continue;}
        const a=(rect[i]-o[i])/d[i],b=(rect[i+2]-o[i])/d[i];low=Math.max(low,Math.min(a,b));high=Math.min(high,Math.max(a,b));
        if(low>high)return null;
    }
    return [low,high];
}
function pointOn(o,d,t){return [o[0]+d[0]*t,o[1]+d[1]*t];}
function line(o,d,w,h,ray=false){
    const bounds=lineBounds(o,d,[0,0,w,h],ray);
    return bounds?{o:o,d:d,bounds:bounds}:null;
}
function projectLine(l,p){return pointOn(l.o,l.d,clamp(dot(sub(p,l.o),l.d),l.bounds[0],l.bounds[1]));}
function anchor(spec,w,h){return spec.mode===2?[w/2,h/2]:[spec.x*w,spec.y*h];}
function gridCoord(p,o,spacing,max){
    const k=clamp(Math.round((p-o)/spacing),Math.ceil(-o/spacing),Math.floor((max-o)/spacing));return o+k*spacing;
}
function rayLine(o,p,step,w,h){
    const delta=sub(p,o),degrees=Math.atan2(delta[1],delta[0])*180/Math.PI,d=direction(Math.round(degrees/step)*step);
    return line(o,d,w,h,true);
}
function poleCurve(a,b,p,w,h){
    const u=sub(b,a),length=Math.hypot(...u);
    if(!Number.isFinite(length)||length<4||!p.every(Number.isFinite))return null;
    const d=u.map(v=>v/length),n=[-d[1],d[0]],v=sub(p,a),x=dot(v,d),y=dot(v,n);
    // The center axis is an exact straight member of the circle pencil.
    // Numerical zero is measured in document units, not a broad art-space
    // tolerance that would turn genuinely bowed lines into straight ones.
    if(Math.abs(y)<=Math.max(1e-8,length*Number.EPSILON*8)){
        const axis=line(a,d,w,h);return axis?{line:axis}:null;
    }
    const cy=(x*x+y*y-length*x)/(2*y),o=[a[0]+d[0]*length/2+n[0]*cy,a[1]+d[1]*length/2+n[1]*cy],r=Math.hypot(length/2,cy);
    if(!Number.isFinite(r)||!o.every(Number.isFinite)||r<1||r>Math.max(w,h)*MAX_ANCHOR*100)return null;
    const angle=q=>Math.atan2(q[1]-o[1],q[0]-o[0]),start=angle(a),middle=angle(p),end=angle(b),tau=2*Math.PI;
    const positive=q=>(q%tau+tau)%tau,sweep=positive(middle-start)<=positive(end-start)?positive(end-start):positive(end-start)-tau;
    if(Math.abs(sweep)<1e-12)return null;
    return {curve:{o:o,r:r,start:start,sweep:sweep}};
}
function chooseCurved(ctx,p){
    if(!ctx.curved||ctx.curve||ctx.line)return !!(ctx.curve||ctx.line);
    const delta=sub(p,ctx.raw),length=Math.hypot(...delta);
    if(length<.5)return false;
    const motion=delta.map(x=>x/length);
    let best=null,score=-1;
    function admit(candidate){
        if(!candidate)return;
        let fit,t;
        if(candidate.curve){t=nearestAngle(candidate.curve,ctx.raw,candidate.curve.start);fit=Math.abs(dot([-Math.sin(t),Math.cos(t)],motion));}
        else fit=Math.abs(dot(candidate.line.d,motion));
        if(fit>score+1e-10){score=fit;best={line:candidate.line??null,curve:candidate.curve??null,t:t};}
    }
    for(const pair of [[ctx.poles[0],ctx.poles[1]],[ctx.poles[2],ctx.poles[3]]]){
        const onPole=distance(ctx.raw,pair[0])<1e-7||distance(ctx.raw,pair[1])<1e-7;
        admit(poleCurve(pair[0],pair[1],onPole?p:ctx.raw,ctx.w,ctx.h));
    }
    if(ctx.poles.length===5){
        const v=sub(ctx.raw,ctx.poles[4]),norm=Math.hypot(...v);
        const radial=line(ctx.raw,norm>.5?v.map(x=>x/norm):motion,ctx.w,ctx.h);
        if(radial){
            // At the central point every outgoing direction is a legitimate
            // radial line; prefer it on a tangent tie.
            const fit=Math.abs(dot(radial.d,motion));
            if(fit>=score-1e-10){best={line:radial,curve:null,t:undefined};score=fit;}
        }
    }
    if(!best)return false;
    ctx.line=best.line;ctx.curve=best.curve;ctx.t=best.t;return true;
}
// True pinhole camera in XYZ world units. The canvas is the image plane,
// not the camera; rotating/zooming Soul's view never changes this camera.
function perspectiveCamera(rig,w,h){
    if(!rig||![w,h,rig.x,rig.y,rig.yaw,rig.pitch,rig.roll,rig.fov,rig.distance].every(Number.isFinite)||w<=0||h<=0||rig.fov<20||rig.fov>120||rig.distance<2||rig.distance>24)return null;
    const rad=Math.PI/180,y=rig.yaw*rad,p=rig.pitch*rad,r=rig.roll*rad,cy=Math.cos(y),sy=Math.sin(y),cp=Math.cos(p),sp=Math.sin(p);
    const forward=[sy*cp,sp,cy*cp],right=[cy,0,-sy],up=[-sy*sp,cp,-cy*sp],c=Math.cos(r),t=Math.sin(r);
    const R=right.map((v,i)=>v*c+up[i]*t),U=up.map((v,i)=>v*c-right[i]*t),panRight=rig.panRight??0,panUp=rig.panUp??0;
    if(![panRight,panUp].every(v=>Number.isFinite(v)&&Math.abs(v)<=16))return null;
    return {forward,right:R,up:U,distance:rig.distance,panRight,panUp,eye:forward.map((v,i)=>-v*rig.distance+R[i]*panRight+U[i]*panUp),near:.1,focal:Math.min(w,h)*.5*(rig.objectScale??1)/Math.tan(rig.fov*rad/2),center:[rig.x*w,rig.y*h]};
}
function dot3(a,b){return a[0]*b[0]+a[1]*b[1]+a[2]*b[2];}
function cameraPoint(camera,world){return [dot3(world,camera.right)-(camera.panRight??0),dot3(world,camera.up)-(camera.panUp??0),dot3(world,camera.forward)+camera.distance];}
function imagePoint(c,p){return [c.center[0]+c.focal*p[0]/p[2],c.center[1]-c.focal*p[1]/p[2]];}
function projectedSegment(camera,a,b,rect){
    let A=cameraPoint(camera,a),B=cameraPoint(camera,b);
    if(A[2]<camera.near&&B[2]<camera.near)return null;
    function near(P,Q){const t=(camera.near-P[2])/(Q[2]-P[2]);return P.map((v,i)=>v+(Q[i]-v)*t);}
    if(A[2]<camera.near)A=near(A,B);else if(B[2]<camera.near)B=near(B,A);
    const o=imagePoint(camera,A),end=imagePoint(camera,B),d=sub(end,o),bound=lineBounds(o,d,rect);
    if(!bound||!o.concat(end).every(Number.isFinite))return null;
    const lo=Math.max(0,bound[0]),hi=Math.min(1,bound[1]);
    return hi>lo?[pointOn(o,d,lo),pointOn(o,d,hi)]:null;
}
// A horizontal plane's vanishing line. Its equation is the condition
// world direction Y=0 after inverse projection, not a fixed screen stripe.
function perspectiveHorizon(c,w,h){
    if(!c||!Number.isFinite(w)||!Number.isFinite(h))return null;
    const A=c.right[1]/c.focal,B=-c.up[1]/c.focal,C=c.forward[1]-A*c.center[0]-B*c.center[1],norm=A*A+B*B;
    if(norm<1e-18)return null;const o=[-C*A/norm,-C*B/norm],d=[-B,A],bounds=lineBounds(o,d,[0,0,w,h]);
    return bounds?[pointOn(o,d,bounds[0]),pointOn(o,d,bounds[1])]:null;
}
function perspectiveAxes(rig){
    // Classic layer snap may provide an actual orthonormal object-local
    // basis. Advanced XYZ rigs retain their original world-axis controls.
    if(Array.isArray(rig.localAxes)&&rig.localAxes.length>=2&&rig.localAxes.length<=3&&rig.localAxes.every(a=>Array.isArray(a)&&a.length===3&&a.every(Number.isFinite)&&Math.abs(Math.hypot(...a)-1)<1e-6))return rig.localAxes;
    const axes=[];
    if(rig.xy||rig.xz)axes.push([1,0,0]);
    if(rig.xy||rig.yz)axes.push([0,1,0]);
    if(rig.xz||rig.yz)axes.push([0,0,1]);
    return axes;
}
function perspectiveDirections(rig,w,h,p){
    const c=perspectiveCamera(rig,w,h);if(!c)return [];
    return perspectiveAxes(rig).map(axis=>{
        const z=dot3(axis,c.forward),dx=c.focal*dot3(axis,c.right)+(c.center[0]-p[0])*z,dy=-c.focal*dot3(axis,c.up)+(c.center[1]-p[1])*z,l=Math.hypot(dx,dy);
        return l>1e-8?[dx/l,dy/l]:null;
    }).filter(Boolean);
}
function perspectiveSegments(rig,w,h,rect){
    const c=perspectiveCamera(rig,w,h);if(!c)return [];
    const out=[],planes=[[rig.xy,0,1],[rig.xz,0,2],[rig.yz,1,2]],extent=6;
    for(const [on,a,b] of planes)if(on){
        for(let k=-extent;k<=extent;k++){
            for(const [u,v] of [[a,b],[b,a]]){
                const A=[0,0,0],B=[0,0,0];A[u]=k;B[u]=k;A[v]=-extent;B[v]=extent;
                const s=projectedSegment(c,A,B,rect);if(s)out.push(s);
            }
        }
    }
    return out;
}
function begin(spec,p,w,h){
    if(!spec||![2,3,4,5,6,7,8,9,10].includes(spec.mode)||![p[0],p[1],w,h].every(Number.isFinite)||w<=0||h<=0)return null;
    if(spec.mode===10){
        const directions=perspectiveDirections(spec,w,h,p);
        if(!directions.length||p[0]<0||p[0]>w||p[1]<0||p[1]>h)return null;
        return {mode:10,w,h,raw:p.slice(),point:p.slice(),directions,line:null};
    }
    if([5,7].includes(spec.mode)){
        if(!calibrationValue(spec.mode,spec.points,w,h))return null;
        let curve;
        if(spec.mode===5){
            const o=documentPoint(spec.points[0],w,h),spacing=distance(o,documentPoint(spec.points[1],w,h)),r=spacing*Math.max(1,Math.round(distance(o,p)/spacing));
            curve={o:o,r:r};
        }else curve=circleFit(spec.points,w,h);
        const t=nearestAngle(curve,p,curve.start??0),point=curvePoint(curve.o,curve.r,t);
        return {mode:spec.mode,w:w,h:h,curve:curve,t:t,point:point};
    }
    if(spec.mode===6){
        const g=vanishingGeometry(spec.points,w,h);
        if(!g||p[0]<0||p[0]>w||p[1]<0||p[1]>h)return null;
        if(g.kind==="parallel")return {mode:6,w:w,h:h,raw:p.slice(),point:p.slice(),line:line(p,g.direction,w,h)};
        return {mode:6,w:w,h:h,raw:p.slice(),point:p.slice(),vanishing:[g.point],line:null};
    }
    if(spec.mode===9){
        if(!anchorCoordinate(spec.x)||!anchorCoordinate(spec.y))return null;
        return {mode:9,w:w,h:h,raw:p.slice(),point:p.slice(),vanishing:[[spec.x*w,spec.y*h]],line:null};
    }
    if(spec.mode===8){
        if(["four","five"].includes(spec.kind)){
            if(!curvedCalibrationValue(spec.kind,spec.points,w,h)||p[0]<0||p[0]>w||p[1]<0||p[1]>h)return null;
            return {mode:8,curved:true,w:w,h:h,raw:p.slice(),point:p.slice(),poles:spec.points.map(q=>documentPoint(q,w,h)),line:null,curve:null};
        }
        if(!calibrationValue(8,spec.points,w,h))return null;
        return {mode:8,w:w,h:h,raw:p.slice(),point:p.slice(),vanishing:spec.points.map(q=>documentPoint(q,w,h)),line:null};
    }
    const origin=anchor(spec,w,h),ctx={mode:spec.mode,w:w,h:h,origin:origin,raw:p.slice(),line:null,point:null,step:spec.step??30};
    if(spec.mode===2){
        // The visible repeated lines communicate direction, not a required
        // stroke origin. Lock the calibrated axis through the exact press.
        ctx.line=line(p,direction(spec.angle),w,h);
        if(!ctx.line)return null;ctx.point=p.slice();
    }else if(spec.mode===3){
        ctx.point=[gridCoord(p[0],origin[0],spec.spacing,w),gridCoord(p[1],origin[1],spec.spacing,h)];
    }else{
        if(Math.hypot(...sub(p,origin))>.5){ctx.line=rayLine(origin,p,ctx.step,w,h);if(!ctx.line)return null;ctx.point=projectLine(ctx.line,p);}
        else ctx.point=origin.slice();
    }
    return ctx;
}
function project(ctx,p){
    if(!ctx||!p.every(Number.isFinite))return p;
    if(ctx.curved&&!chooseCurved(ctx,p))return ctx.point.slice();
    if(ctx.curve){
        const t=nearestAngle(ctx.curve,p,ctx.t);ctx.t=t;return curvePoint(ctx.curve.o,ctx.curve.r,t);
    }
    if(ctx.mode===10&&!ctx.line){
        const delta=sub(p,ctx.raw),length=Math.hypot(...delta);if(length<.5)return ctx.point.slice();
        let score=-1;for(const d of ctx.directions){const fit=Math.abs(dot(d,delta)/length);if(fit>score){const l=line(ctx.raw,d,ctx.w,ctx.h);if(l){ctx.line=l;score=fit;}}}
        return ctx.line?projectLine(ctx.line,p):ctx.point.slice();
    }
    if([6,8,9].includes(ctx.mode)&&!ctx.line){
        const delta=sub(p,ctx.raw),length=Math.hypot(...delta);if(length<.5)return ctx.point.slice();
        let score=-1;
        if(ctx.mode===9){const axes=[[1,0],[0,1]];for(const d of axes){const fit=Math.abs(dot(d,delta)/length);if(fit>score){const l=line(ctx.raw,d,ctx.w,ctx.h);if(l){ctx.line=l;score=fit;}}}}
        for(const vp of ctx.vanishing){
            const v=sub(vp,ctx.raw),norm=Math.hypot(...v);if(norm<(ctx.mode===6?1e-8:.5)){if(ctx.mode===6){ctx.line=line(vp,delta.map(x=>x/length),ctx.w,ctx.h);score=1;}continue;}
            const d=v.map(n=>n/norm),fit=Math.abs(dot(d,delta)/length);
            if(fit>score){const l=line(ctx.raw,d,ctx.w,ctx.h);if(l){ctx.line=l;score=fit;}}
        }
        return ctx.line?projectLine(ctx.line,p):ctx.point.slice();
    }
    if(!ctx.line){
        const delta=sub(p,ctx.mode===4?ctx.origin:ctx.raw);
        if(Math.hypot(...delta)<.5)return ctx.point.slice();
        ctx.line=ctx.mode===3?line(ctx.point,Math.abs(delta[0])>=Math.abs(delta[1])?[1,0]:[0,1],ctx.w,ctx.h):rayLine(ctx.origin,p,ctx.step,ctx.w,ctx.h);
    }
    return ctx.line?projectLine(ctx.line,p):ctx.point.slice();
}
function projectPath(ctx,p){
    if(ctx?.curved&&!chooseCurved(ctx,p))return [ctx.point.slice()];
    if(!ctx?.curve)return [project(ctx,p)];
    const before=ctx.t,end=project(ctx,p),after=ctx.t;
    const steps=Math.min(32,Math.max(1,Math.ceil(Math.abs(after-before)*Math.max(1,ctx.curve.r)/3)));
    const out=[];let admitted=before;
    for(let i=1;i<=steps;i++){
        const at=before+(after-before)*i/steps,q=curvePoint(ctx.curve.o,ctx.curve.r,at);
        if(q[0]>=0&&q[1]>=0&&q[0]<=ctx.w&&q[1]<=ctx.h){out.push(q);admitted=at;}
        else if(ctx.curved)break; // never bridge an off-page arc with an on-page chord
    }
    if(ctx.curved)ctx.t=admitted;
    return out;
}
function guideSegments(spec,w,h,rect,zoom){
    if(!spec||![2,3,4,5,6,7,8,9,10].includes(spec.mode)||!Number.isFinite(zoom)||zoom<=0)return [];
    const clip=[clamp(rect[0],0,w),clamp(rect[1],0,h),clamp(rect[2],0,w),clamp(rect[3],0,h)];
    if(clip[0]>=clip[2]||clip[1]>=clip[3])return [];
    if(spec.mode===10)return perspectiveSegments(spec,w,h,clip);
    const origin=anchor(spec,w,h),out=[];
    function segment(a,b){const d=sub(b,a),bounds=lineBounds(a,d,clip);if(!bounds)return;const low=Math.max(0,bounds[0]),high=Math.min(1,bounds[1]);if(low<=high&&out.length<1024)out.push([pointOn(a,d,low),pointOn(a,d,high)]);}
    function arc(o,r,start,sweep,maxSegments){
        if(!Number.isFinite(r)||r<=0||!Number.isFinite(sweep)||Math.abs(sweep)<1e-12)return;
        // Find exact angular intervals intersecting the current document
        // viewport before tessellating. A huge circle centered off page can
        // have only a tiny visible arc; sampling its entire circumference
        // with a fixed segment count would miss that real curve entirely.
        const tau=2*Math.PI,lo=Math.min(start,start+sweep),hi=Math.max(start,start+sweep),cuts=[0,1];
        function cut(angle){
            for(let k=Math.ceil((lo-angle)/tau);k<=Math.floor((hi-angle)/tau);k++){
                const t=(angle+k*tau-start)/sweep;if(t>0&&t<1)cuts.push(t);
            }
        }
        for(const x of [clip[0],clip[2]]){
            const q=(x-o[0])/r;if(Math.abs(q)<=1){const a=Math.acos(clamp(q,-1,1));cut(a);cut(-a);}
        }
        for(const y of [clip[1],clip[3]]){
            const q=(y-o[1])/r;if(Math.abs(q)<=1){const a=Math.asin(clamp(q,-1,1));cut(a);cut(Math.PI-a);}
        }
        cuts.sort((a,b)=>a-b);
        const eps=Math.max(1e-7,r*Number.EPSILON*8),spans=[];
        for(let i=1;i<cuts.length;i++){
            const from=cuts[i-1],to=cuts[i];if(to-from<=1e-14)continue;
            const mid=curvePoint(o,r,start+sweep*(from+to)/2);
            if(mid[0]<clip[0]-eps||mid[0]>clip[2]+eps||mid[1]<clip[1]-eps||mid[1]>clip[3]+eps)continue;
            spans.push([from,to]);
        }
        let remaining=maxSegments??1024;
        for(let i=0;i<spans.length&&out.length<1024&&remaining>0;i++){
            const [from,to]=spans[i],budget=maxSegments?Math.max(1,Math.floor(remaining/(spans.length-i))):128;
            const count=Math.min(remaining,budget,Math.max(12,Math.ceil(Math.abs(sweep*(to-from))*Math.sqrt(Math.max(1,r*zoom)))));remaining-=count;
            let last=curvePoint(o,r,start+sweep*from);
            for(let j=1;j<=count&&out.length<1024;j++){
                const q=curvePoint(o,r,start+sweep*(from+(to-from)*j/count));segment(last,q);last=q;
            }
        }
    }
    if(spec.mode===9){
        const o=[spec.x*w,spec.y*h];
        if(!anchorCoordinate(spec.x)||!anchorCoordinate(spec.y)||!o.every(Number.isFinite))return [];
        // One-point room. Horizon through the authored vanishing dot.
        // Equal depths of a floor plane project into reciprocal spacing,
        // densest near the horizon. Bound visible lines, never screen-fake.
        segment([0,o[1]],[w,o[1]]);
        const floor=h-o[1];
        if(floor>0){
            for(let i=0;i<=12;i++)segment(o,[w*i/12,h]);
            for(let i=1;i<5;i++){segment(o,[0,o[1]+floor*i/5]);segment(o,[w,o[1]+floor*i/5]);}
            let previous=h;
            segment([0,h],[w,h]);
            for(let n=1;n<=256;n++){
                const y=o[1]+floor/(1+n*.25);
                if((previous-y)*zoom<6)continue;
                segment([0,y],[w,y]);previous=y;
            }
        }
        return out;
    }
    if(spec.mode===8&&["four","five"].includes(spec.kind)){
        const value=curvedCalibrationValue(spec.kind,spec.points,w,h);if(!value)return [];
        const points=value.points.map(p=>documentPoint(p,w,h));
        function poleFamily(a,b){
            const u=sub(b,a),length=Math.hypot(...u),n=[-u[1]/length,u[0]/length],mid=[(a[0]+b[0])/2,(a[1]+b[1])/2];
            // Sample guide seeds against the entire page, never the moving
            // viewport, so pan/zoom only clips/resamples the same curves.
            const offsets=[[0,0],[w,0],[0,h],[w,h]].map(p=>dot(sub(p,mid),n));
            const low=Math.min(...offsets),high=Math.max(...offsets),seeds=[];
            for(let i=0;i<=8;i++)seeds.push(low+(high-low)*i/8);
            if(!seeds.some(q=>Math.abs(q)<1e-8))seeds.push(0);
            for(const offset of seeds){
                const c=poleCurve(a,b,pointOn(mid,n,offset),w,h);if(!c)continue;
                if(c.curve)arc(c.curve.o,c.curve.r,c.curve.start,c.curve.sweep,48);
                else segment(pointOn(c.line.o,c.line.d,c.line.bounds[0]),pointOn(c.line.o,c.line.d,c.line.bounds[1]));
            }
        }
        poleFamily(points[0],points[1]);poleFamily(points[2],points[3]);
        if(points.length===5){
            const vp=points[4];
            for(let i=0;i<=12;i++){
                const t=i/12;for(const end of [[w*t,0],[w*t,h],[0,h*t],[w,h*t]])if(distance(vp,end)>.5)segment(vp,end);
            }
        }
        return out;
    }
    if(spec.mode===6){
        const points=spec.points??[];
        if(!Array.isArray(points)||points.length>4||!points.every(validAnchor))return [];
        const pp=points.map(p=>documentPoint(p,w,h)),g=vanishingGeometry(points,w,h),vp=g?.kind==="finite"?g.point:null;
        if(g?.kind==="parallel"){
            const d=g.direction,n=[-d[1],d[0]],corners=[[clip[0],clip[1]],[clip[2],clip[1]],[clip[0],clip[3]],[clip[2],clip[3]]].map(p=>dot(sub(p,g.origin),n));
            const lo=Math.min(...corners),hi=Math.max(...corners),stride=Math.max(1,Math.ceil(8/(g.spacing*zoom)),Math.ceil((hi-lo)/g.spacing/110)),step=g.spacing*stride;
            for(let k=Math.ceil(lo/step);k<=Math.floor(hi/step)&&out.length<256;k++){const o=pointOn(g.origin,n,k*step),b=lineBounds(o,d,clip);if(b)out.push([pointOn(o,d,b[0]),pointOn(o,d,b[1])]);}
            return out;
        }
        // Before the fourth point, show only actual staged reference
        // segments, not fabricated future anchors or a prior grid.
        for(let i=0;i+1<pp.length;i+=2){
            if(distance(pp[i],pp[i+1])<4)continue;
            if(vp){
                const d=sub(pp[i+1],pp[i]),b=lineBounds(pp[i],d,clip);
                if(b)out.push([pointOn(pp[i],d,b[0]),pointOn(pp[i],d,b[1])]);
            }else segment(pp[i],pp[i+1]);
        }
        if(!vp)return out;
        for(let i=0;i<=12;i++){
            const t=i/12;
            for(const end of [[w*t,0],[w*t,h],[0,h*t],[w,h*t]])if(distance(vp,end)>.5)segment(vp,end);
        }
        return out;
    }
    if([5,7,8].includes(spec.mode)){
        if(!calibrationValue(spec.mode,spec.points,w,h))return [];
        if(spec.mode===5){
            const o=documentPoint(spec.points[0],w,h),spacing=distance(o,documentPoint(spec.points[1],w,h));
            const far=Math.max(...[[clip[0],clip[1]],[clip[2],clip[1]],[clip[0],clip[3]],[clip[2],clip[3]]].map(p=>distance(o,p)));
            const near=distance(o,[clamp(o[0],clip[0],clip[2]),clamp(o[1],clip[1],clip[3])]);
            const stride=Math.max(1,Math.ceil(8/(spacing*zoom)),Math.ceil((far-near)/spacing/12));
            for(let k=Math.max(stride,Math.ceil(near/(spacing*stride))*stride);k*spacing<=far+spacing&&out.length<1024;k+=stride)arc(o,k*spacing,0,Math.PI*2);
        }else if(spec.mode===7){
            const c=circleFit(spec.points,w,h);arc(c.o,c.r,c.start,c.sweep);
        }else{
            // Share the existing 1024-segment paint budget across all
            // authored vanishing points (not just the first few). At normal
            // counts retain the established 13 perimeter samples per side.
            const samples=Math.max(1,Math.min(13,Math.floor(1024/(4*spec.points.length))));
            for(const vp of spec.points.map(p=>documentPoint(p,w,h))){
                for(let i=0;i<samples;i++){
                    const t=samples===1?.5:i/(samples-1);
                    for(const end of [[w*t,0],[w*t,h],[0,h*t],[w,h*t]])if(distance(vp,end)>.5)segment(vp,end);
                }
            }
        }
        return out;
    }
    function emit(o,d,ray=false){const b=lineBounds(o,d,clip,ray);if(b&&out.length<256)out.push([pointOn(o,d,b[0]),pointOn(o,d,b[1])]);}
    function family(d){
        const n=[-d[1],d[0]],corners=[[clip[0],clip[1]],[clip[2],clip[1]],[clip[0],clip[3]],[clip[2],clip[3]]].map(p=>dot(sub(p,origin),n));
        const lo=Math.min(...corners),hi=Math.max(...corners),base=spec.spacing;
        const stride=Math.max(1,Math.ceil(8/(base*zoom)),Math.ceil((hi-lo)/base/110)),step=base*stride;
        for(let k=Math.ceil(lo/step);k<=Math.floor(hi/step)&&out.length<256;k++)emit(pointOn(origin,n,k*step),d);
    }
    if(spec.mode===2)family(direction(spec.angle));
    else if(spec.mode===3){family([1,0]);family([0,1]);}
    else for(let a=0;a<360;a+=spec.step)emit(origin,direction(a),true);
    return out;
}
if(typeof module!=="undefined")module.exports={anchorPoints,perspectiveCamera,cameraPoint,imagePoint,projectedSegment,perspectiveDirections,perspectiveSegments,vanishingGeometry,vanishingIntersection,calibrate,calibrationPoint,calibrationValue,curvedCalibrationValue,tentativeCalibration,tentativeCurvedCalibration,poleCurve,distinctPerspectivePoint,MAX_PERSPECTIVE_POINTS,MAX_ANCHOR,circleFit,begin,project,projectPath,guideSegments};
