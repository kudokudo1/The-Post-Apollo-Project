.pragma library
.import "SoulRasterEraserPolicy.js" as Capsule
// Pixel-center coverage at logical 1:1 resolution. No screen-sized
// supersampling, no world bitmap. The renderer projects canonical row runs.
var MAX_ROW_WORK=131072;
var MAX_RUNS=131072;
var EPS=1e-8;
function validWidth(width){return Number.isFinite(width)&&width>0&&width<=1000;}
function admit(points,width,cap="round"){
    if(!points?.length||!validWidth(width)||!["round","square"].includes(cap))return false;
    var margin=Math.ceil(width*(cap==="square"?Math.SQRT2:1)+4),work=margin;
    for(var i=0;i<points.length;i++){var p=points[i];if(!p||!Number.isFinite(p[0])||!Number.isFinite(p[1]))return false;
        if(i)work+=Math.ceil(Math.abs(p[1]-points[i-1][1]))+margin;if(work*(cap==="square"?3:1)>MAX_ROW_WORK)return false;}
    return true;
}
function validClip(clip){return Array.isArray(clip)&&clip.length===4&&clip.every(Number.isInteger)&&clip[2]>clip[0]&&clip[3]>clip[1];}
function cells(lo,hi,clip){var x=Math.max(clip[0],Math.ceil(lo-.5-EPS)),end=Math.min(clip[2],Math.floor(hi-.5+EPS)+1);return end>x?[x,end]:null;}
function circleInterval(cx,cy,r,y){const dy=y-cy;if(Math.abs(dy)>r+EPS)return null;const dx=Math.sqrt(Math.max(0,r*r-dy*dy));return [cx-dx,cx+dx];}
function convexInterval(poly,y){
    var lo=Infinity,hi=-Infinity;
    function put(x){lo=Math.min(lo,x);hi=Math.max(hi,x);}
    for(var i=0;i<poly.length;i++){const a=poly[i],b=poly[(i+1)%poly.length],d=b[1]-a[1];if(y<Math.min(a[1],b[1])-EPS||y>Math.max(a[1],b[1])+EPS)continue;
        if(Math.abs(d)<=EPS){if(Math.abs(y-a[1])<=EPS){put(a[0]);put(b[0]);}}
        else put(a[0]+(b[0]-a[0])*Math.max(0,Math.min(1,(y-a[1])/d)));
    }
    return lo<=hi?[lo,hi]:null;
}
function squareBody(a,b,r,start,end){
    let dx=b[0]-a[0],dy=b[1]-a[1],len=Math.hypot(dx,dy);if(len<=EPS)return null;
    dx/=len;dy/=len;const nx=-dy*r,ny=dx*r,ax=a[0]-(start?dx*r:0),ay=a[1]-(start?dy*r:0),bx=b[0]+(end?dx*r:0),by=b[1]+(end?dy*r:0);
    return [[ax+nx,ay+ny],[bx+nx,by+ny],[bx-nx,by-ny],[ax-nx,ay-ny]];
}
function runs(points,width,clip,cap="round"){
    if(!admit(points,width,cap)||!validClip(clip))return null;
    const r=width/2,rows={};let count=0;
    function add(y,interval){if(!interval)return true;const c=cells(interval[0],interval[1],clip);if(!c)return true;
        let a=c[0],b=c[1],row=rows[y]??[],i=0;while(i<row.length&&row[i][1]<a)i++;let j=i;while(j<row.length&&row[j][0]<=b){a=Math.min(a,row[j][0]);b=Math.max(b,row[j][1]);j++;}
        row.splice(i,j-i,[a,b]);count+=1-(j-i);rows[y]=row;return count<=MAX_RUNS;}
    for(let i=0;i<Math.max(1,points.length-1);i++){
        const a=points[i],b=points[Math.min(i+1,points.length-1)],margin=r*(cap==="square"?Math.SQRT2:1);
        if(Math.max(a[0],b[0])+margin<clip[0]+.5-EPS||Math.min(a[0],b[0])-margin>clip[2]-.5+EPS)continue;
        const lo=Math.max(clip[1],Math.ceil(Math.min(a[1],b[1])-margin-.5-EPS)),hi=Math.min(clip[3]-1,Math.floor(Math.max(a[1],b[1])+margin-.5+EPS));
        if(cap==="round"){for(let y=lo;y<=hi;y++)if(!add(y,Capsule.slice(a,b,r,y+.5)))return null;continue;}
        const polygon=squareBody(a,b,r,i===0,i===points.length-2);
        for(let y=lo;y<=hi;y++){
            if(!polygon){if(!add(y,circleInterval(a[0],a[1],r,y+.5)))return null;continue;}
            if(!add(y,convexInterval(polygon,y+.5)))return null;
            if(i>0&&!add(y,circleInterval(a[0],a[1],r,y+.5)))return null;
            if(i<points.length-2&&!add(y,circleInterval(b[0],b[1],r,y+.5)))return null;
        }
    }
    const out=[];for(const y of Object.keys(rows).map(Number).sort((a,b)=>a-b))for(const c of rows[y])out.push({x:c[0],y:y,w:c[1]-c[0]});return out;
}
function ring(cx,cy,r,inner,clip){
    if(![cx,cy,r,inner].every(Number.isFinite)||r<=0||r>500||inner<0||inner>=r||!validClip(clip))return null;
    const out=[],lo=Math.max(clip[1],Math.ceil(cy-r-.5-EPS)),hi=Math.min(clip[3]-1,Math.floor(cy+r-.5+EPS));
    for(let y=lo;y<=hi;y++){let a=circleInterval(cx,cy,r,y+.5);if(!a)continue;let c=cells(a[0],a[1],clip);if(!c)continue;
        let hole=inner>0?circleInterval(cx,cy,inner,y+.5):null,h=hole?cells(hole[0],hole[1],clip):null;
        if(!h){out.push({x:c[0],y:y,w:c[1]-c[0]});continue;}
        if(h[0]>c[0])out.push({x:c[0],y:y,w:Math.min(c[1],h[0])-c[0]});
        if(h[1]<c[1])out.push({x:Math.max(c[0],h[1]),y:y,w:c[1]-Math.max(c[0],h[1])});
    }
    return out;
}
function polygon(points,clip){
    if(!Array.isArray(points)||points.length<3||points.length>64||!points.every(p=>Array.isArray(p)&&p.length===2&&p.every(Number.isFinite))||!validClip(clip))return null;
    const minY=Math.min(...points.map(p=>p[1])),maxY=Math.max(...points.map(p=>p[1]));if(maxY-minY>1500)return null;
    const out=[];
    for(let y=Math.max(clip[1],Math.ceil(minY-.5));y<Math.min(clip[3],Math.ceil(maxY-.5));y++){
        const at=y+.5,xs=[];
        for(let i=0;i<points.length;i++){let a=points[i],b=points[(i+1)%points.length];if((a[1]<=at&&at<b[1])||(b[1]<=at&&at<a[1]))xs.push(a[0]+(b[0]-a[0])*(at-a[1])/(b[1]-a[1]));}
        xs.sort((a,b)=>a-b);for(let i=0;i+1<xs.length;i+=2){const c=cells(xs[i],xs[i+1],clip);if(c)out.push({x:c[0],y:y,w:c[1]-c[0]});}
    }
    return out;
}
