.pragma library
// Canonical Raster eraser: a round swept capsule on logical pixel centers.
// Full strength clears every covered cell exactly; no fractional cut seams.
// A stroke's union is applied once, so partial opacity never accumulates at
// individual pointer-event or segment boundaries.
var MAX_ROW_WORK=2000000;
var MAX_RUNS=131072;
var EPS=1e-8;
function admit(points,width){
    if(!points?.length||!Number.isFinite(width)||!Number.isInteger(width*2)||width<1||width>1000)return false;
    var work=0;
    for(var i=0;i<points.length;i++){var p=points[i];if(!p||!Number.isFinite(p[0])||!Number.isFinite(p[1]))return false;
        if(!i)work+=Math.ceil(width+2);else work+=Math.ceil(Math.abs(p[1]-points[i-1][1])+width+2);if(work>MAX_ROW_WORK)return false;}
    return true;
}
function slice(a,b,r,y){
    var lo=Infinity,hi=-Infinity;
    function include(x){lo=Math.min(lo,x);hi=Math.max(hi,x);}
    function disk(p){var d=y-p[1];if(Math.abs(d)>r+EPS)return;var x=Math.sqrt(Math.max(0,r*r-d*d));include(p[0]-x);include(p[0]+x);}
    disk(a);disk(b);
    var dx=b[0]-a[0],dy=b[1]-a[1],len=Math.hypot(dx,dy);
    if(len>EPS){
        var nx=-dy*r/len,ny=dx*r/len,poly=[[a[0]+nx,a[1]+ny],[b[0]+nx,b[1]+ny],[b[0]-nx,b[1]-ny],[a[0]-nx,a[1]-ny]];
        for(var i=0;i<4;i++){var p=poly[i],q=poly[(i+1)%4],d=q[1]-p[1];if(y<Math.min(p[1],q[1])-EPS||y>Math.max(p[1],q[1])+EPS)continue;
            if(Math.abs(d)<=EPS){if(Math.abs(y-p[1])<=EPS){include(p[0]);include(q[0]);}}else{var t=Math.max(0,Math.min(1,(y-p[1])/d));include(p[0]+(q[0]-p[0])*t);}}
    }
    return lo<=hi?[lo,hi]:null;
}
function runs(points,width,x0,y0,x1,y1){
    if(!admit(points,width)||![x0,y0,x1,y1].every(Number.isInteger)||x1<=x0||y1<=y0)return null;
    var rows={},n=0,r=width/2;
    function add(y,a,b){var v=rows[y]??[],i=0;while(i<v.length&&v[i][1]<a)i++;var j=i;while(j<v.length&&v[j][0]<=b){a=Math.min(a,v[j][0]);b=Math.max(b,v[j][1]);j++;}v.splice(i,j-i,[a,b]);n+=1-(j-i);rows[y]=v;return n<=MAX_RUNS;}
    for(var i=0;i<Math.max(1,points.length-1);i++){var a=points[i],b=points[Math.min(i+1,points.length-1)];
        var minY=Math.max(y0,Math.ceil(Math.min(a[1],b[1])-r-.5-EPS)),maxY=Math.min(y1-1,Math.floor(Math.max(a[1],b[1])+r-.5+EPS));
        if(Math.max(a[0],b[0])+r<x0+.5-EPS||Math.min(a[0],b[0])-r>x1-.5+EPS)continue;
        for(var y=minY;y<=maxY;y++){var p=slice(a,b,r,y+.5);if(!p)continue;var x=Math.max(x0,Math.ceil(p[0]-.5-EPS)),end=Math.min(x1,Math.floor(p[1]-.5+EPS)+1);if(end>x&&!add(y,x,end))return null;}
    }
    var out=[];for(var y of Object.keys(rows).map(Number).sort((a,b)=>a-b))for(var p of rows[y])out.push({x:p[0],y:y,w:p[1]-p[0]});return out;
}
