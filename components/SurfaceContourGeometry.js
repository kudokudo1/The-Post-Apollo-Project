.pragma library

// Shared exact ellipse / bounded regular n-gon contour geometry.
// Polygon vertices are regular in unit space, scaled to the exact requested
// independent bounds; stroke inset intersects parallel inward edge lines.
var maxSides=64;
function validSides(n) { return Number.isInteger(n)&&n>=3&&n<=maxSides; }
function validSize(w,h) {return Number.isFinite(w)&&Number.isFinite(h)&&w>0&&h>0;}
function polygon(w,h,n) {
    if(!validSize(w,h)||!validSides(n))return [];
    const raw=[];
    for(let i=0;i<n;i++) {
        const angle=-Math.PI/2+i*Math.PI*2/n;
        raw.push([Math.cos(angle),Math.sin(angle)]);
    }
    const minX=Math.min(...raw.map(v=>v[0])),maxX=Math.max(...raw.map(v=>v[0]));
    const minY=Math.min(...raw.map(v=>v[1])),maxY=Math.max(...raw.map(v=>v[1]));
    return raw.map(v=>[(v[0]-minX)*w/(maxX-minX),(v[1]-minY)*h/(maxY-minY)]);
}
function edges(points) {
    return points.map((a,i)=>{
        const b=points[(i+1)%points.length],dx=b[0]-a[0],dy=b[1]-a[1],len=Math.hypot(dx,dy);
        return {a:a,dx:dx/len,dy:dy/len,nx:-dy/len,ny:dx/len};
    });
}
function polygonInradius(w,h,n) {
    const points=polygon(w,h,n);
    if(!points.length)return 0;
    const center=points.reduce((a,v)=>[a[0]+v[0]/points.length,a[1]+v[1]/points.length],[0,0]);
    return Math.min(...edges(points).map(e=>(center[0]-e.a[0])*e.nx+(center[1]-e.a[1])*e.ny));
}
function insetPolygon(w,h,n,inset) {
    const points=polygon(w,h,n);
    if(!points.length||!Number.isFinite(inset)||inset<0)return [];
    if(inset===0)return points;
    const limit=polygonInradius(w,h,n)*.95,amount=Math.min(inset,limit),lines=edges(points);
    return lines.map((second,i)=>{
        const first=lines[(i+lines.length-1)%lines.length];
        const a=[first.a[0]+first.nx*amount,first.a[1]+first.ny*amount];
        const b=[second.a[0]+second.nx*amount,second.a[1]+second.ny*amount];
        const det=first.dx*second.dy-first.dy*second.dx;
        const t=((b[0]-a[0])*second.dy-(b[1]-a[1])*second.dx)/det;
        return [a[0]+first.dx*t,a[1]+first.dy*t];
    });
}
// Star geometry is shared by structural fill/border, complete-form mask,
// Positive/Negative contours and the optional relief sampler. The default
// four-point curve has the exact Weather celestial quadratic (control .14,
// valley midpoint .32/.32) documented in MediaDeckCelestialStar.js.
var maxStarPoints=32;
var defaultStarInner=453;
function validStar(n,inner) {
    return Number.isInteger(n)&&n>=3&&n<=maxStarPoints
        && Number.isInteger(inner)&&inner>=100&&inner<=950;
}
function starSegments(w,h,n,inner,curved) {
    if(!validSize(w,h)||!validStar(n,inner))return [];
    const tips=[], step=Math.PI*2/n;
    for(let i=0;i<n;i++){
        const a=-Math.PI/2+i*step;
        tips.push([Math.cos(a),Math.sin(a)]);
    }
    const r=n===4&&inner===defaultStarInner&&curved?Math.SQRT2*.32:inner/1000;
    const out=[];
    for(let i=0;i<n;i++){
        const a=-Math.PI/2+(i+.5)*step;
        const v=[r*Math.cos(a),r*Math.sin(a)];
        // Exact de Casteljau split for the default celestial star. For other
        // depths the tangent handles shrink within each sector, preventing
        // crossover even for deep, numerous points.
        const d=Math.min(Math.sin(step/2)/2, r*Math.tan(step/2)*.90);
        const tangent=[-Math.sin(a)*d,Math.cos(a)*d];
        out.push({tip:tips[i],valley:v,next:tips[(i+1)%n],
            first:[v[0]-tangent[0],v[1]-tangent[1]],second:[v[0]+tangent[0],v[1]+tangent[1]]});
    }
    // Normalize actual extrema, not the control-point envelope. This keeps
    // even odd-point stars and shallow valleys inside the declared bounds.
    const extrema=[];
    function quadraticExtrema(a,c,b){
        for(let j=0;j<2;j++){
            const denominator=a[j]-2*c[j]+b[j],t=denominator?(a[j]-c[j])/denominator:-1;
            if(t>0&&t<1){const k=1-t;extrema.push([k*k*a[0]+2*k*t*c[0]+t*t*b[0],k*k*a[1]+2*k*t*c[1]+t*t*b[1]]);}
        }
    }
    for(const seg of out){
        extrema.push(seg.tip,seg.valley);
        if(curved){quadraticExtrema(seg.tip,seg.first,seg.valley);quadraticExtrema(seg.valley,seg.second,seg.next);}
    }
    const minX=Math.min(...extrema.map(v=>v[0])),maxX=Math.max(...extrema.map(v=>v[0]));
    const minY=Math.min(...extrema.map(v=>v[1])),maxY=Math.max(...extrema.map(v=>v[1]));
    const mapped=v=>[(v[0]-minX)*w/(maxX-minX),(v[1]-minY)*h/(maxY-minY)];
    return out.map(seg=>({tip:mapped(seg.tip),valley:mapped(seg.valley),next:mapped(seg.next),
        first:mapped(seg.first),second:mapped(seg.second)}));
}
function starOutline(w,h,n,inner,curved) {
    const segments=starSegments(w,h,n,inner,curved),out=[];
    function quad(a,c,b,t){const k=1-t;return [k*k*a[0]+2*k*t*c[0]+t*t*b[0],k*k*a[1]+2*k*t*c[1]+t*t*b[1]];}
    for(const seg of segments){
        out.push(seg.tip);
        if(curved) {
            for(let i=1;i<8;i++)out.push(quad(seg.tip,seg.first,seg.valley,i/8));
            out.push(seg.valley);
            for(let i=1;i<8;i++)out.push(quad(seg.valley,seg.second,seg.next,i/8));
        } else out.push(seg.valley);
    }
    return out;
}
function starPath(ctx,w,h,n,inner,curved,inset) {
    const k=Math.max(0,inset||0),segments=starSegments(w-2*k,h-2*k,n,inner,curved);
    if(!segments.length)return false;
    ctx.moveTo(segments[0].tip[0]+k,segments[0].tip[1]+k);
    for(const seg of segments) {
        if(curved){
            ctx.quadraticCurveTo(seg.first[0]+k,seg.first[1]+k,seg.valley[0]+k,seg.valley[1]+k);
            ctx.quadraticCurveTo(seg.second[0]+k,seg.second[1]+k,seg.next[0]+k,seg.next[1]+k);
        } else {ctx.lineTo(seg.valley[0]+k,seg.valley[1]+k);ctx.lineTo(seg.next[0]+k,seg.next[1]+k);}
    }
    ctx.closePath();
    return true;
}
// Actual rounded or chamfered base path for opt-in whole-composite clipping.
function basePath(ctx,w,h,radius,cut) {
    if(!validSize(w,h))return false;
    const r=Math.max(0,Math.min(radius||0,w/2,h/2)),c=Math.max(0,Math.min(cut||0,w/2,h/2));
    ctx.beginPath();
    if(c>0){ctx.moveTo(c,0);ctx.lineTo(w-c,0);ctx.lineTo(w,c);ctx.lineTo(w,h-c);ctx.lineTo(w-c,h);ctx.lineTo(c,h);ctx.lineTo(0,h-c);ctx.lineTo(0,c);ctx.closePath();}
    else if(r>0){ctx.moveTo(r,0);ctx.arcTo(w,0,w,h,r);ctx.arcTo(w,h,0,h,r);ctx.arcTo(0,h,0,0,r);ctx.arcTo(0,0,w,0,r);ctx.closePath();}
    else ctx.rect(0,0,w,h);
    return true;
}
function path(ctx,w,h,ellipse,n,inset,starPoints,starInner,starCurved) {
    ctx.beginPath();
    if(!validSize(w,h))return false;
    const k=Math.max(0,Math.min(inset||0,w/2,h/2));
    if(validStar(starPoints,starInner))return starPath(ctx,w,h,starPoints,starInner,starCurved===true,k);
    if(ellipse) {
        if(w<=2*k||h<=2*k)return false;
        ctx.ellipse(k,k,w-2*k,h-2*k);
        return true;
    }
    const points=insetPolygon(w,h,n,k);
    if(!points.length)return false;
    ctx.moveTo(points[0][0],points[0][1]);
    for(let i=1;i<points.length;i++)ctx.lineTo(points[i][0],points[i][1]);
    ctx.closePath();
    return true;
}
// Horizontal interior cross-section, used to keep Format headings readable.
function horizontalBounds(w,h,ellipse,n,y,starPoints,starInner,starCurved) {
    if(!validSize(w,h)||!Number.isFinite(y)||y<0||y>h)return null;
    if(ellipse) {
        const r=(w/2)*Math.sqrt(Math.max(0,1-Math.pow((y-h/2)/(h/2),2)));
        return {left:w/2-r,right:w/2+r};
    }
    const star=validStar(starPoints,starInner);
    const points=star?starOutline(w,h,starPoints,starInner,starCurved===true):polygon(w,h,n),xs=[];
    for(let i=0;i<points.length;i++){
        const a=points[i],b=points[(i+1)%points.length];
        if(Math.abs(a[1]-b[1])<1e-8) {
            if(Math.abs(y-a[1])<1e-8)xs.push(a[0],b[0]);
        } else if(y>=Math.min(a[1],b[1])&&y<=Math.max(a[1],b[1])) {
            xs.push(a[0]+(b[0]-a[0])*(y-a[1])/(b[1]-a[1]));
        }
    }
    if(star) {
        xs.sort((a,b)=>a-b);
        const unique=xs.filter((x,i)=>i===0||Math.abs(x-xs[i-1])>1e-6);
        for(let i=0;i+1<unique.length;i+=2)if(unique[i]<=w/2&&unique[i+1]>=w/2)
            return {left:unique[i],right:unique[i+1]};
        return null;
    }
    return xs.length?{left:Math.min(...xs),right:Math.max(...xs)}:null;
}
