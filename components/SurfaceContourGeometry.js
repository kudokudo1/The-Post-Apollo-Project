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
function path(ctx,w,h,ellipse,n,inset) {
    ctx.beginPath();
    if(!validSize(w,h))return false;
    const k=Math.max(0,Math.min(inset||0,w/2,h/2));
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
function horizontalBounds(w,h,ellipse,n,y) {
    if(!validSize(w,h)||!Number.isFinite(y)||y<0||y>h)return null;
    if(ellipse) {
        const r=(w/2)*Math.sqrt(Math.max(0,1-Math.pow((y-h/2)/(h/2),2)));
        return {left:w/2-r,right:w/2+r};
    }
    const points=polygon(w,h,n),xs=[];
    for(let i=0;i<points.length;i++){
        const a=points[i],b=points[(i+1)%points.length];
        if(Math.abs(a[1]-b[1])<1e-8) {
            if(Math.abs(y-a[1])<1e-8)xs.push(a[0],b[0]);
        } else if(y>=Math.min(a[1],b[1])&&y<=Math.max(a[1],b[1])) {
            xs.push(a[0]+(b[0]-a[0])*(y-a[1])/(b[1]-a[1]));
        }
    }
    return xs.length?{left:Math.min(...xs),right:Math.max(...xs)}:null;
}
