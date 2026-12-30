.pragma library
var SHAPES=["circle","diamond","star","cross","ring"]
var MAX_STAMPS=2048
function valid(r){
    return !!r&&SHAPES.includes(r.shape)&&Number.isInteger(r.spacing)&&r.spacing>=10&&r.spacing<=200&&Number.isInteger(r.density)&&r.density>=1&&r.density<=4&&Number.isInteger(r.scatter)&&r.scatter>=0&&r.scatter<=100&&Number.isInteger(r.rotation)&&Math.abs(r.rotation)<=180&&Number.isInteger(r.jitter)&&r.jitter>=0&&r.jitter<=180&&typeof r.followPath==="boolean"&&Number.isInteger(r.inkAlpha)&&r.inkAlpha>=1&&r.inkAlpha<=255&&Number.isInteger(r.seed)&&r.seed>=1&&r.seed<=2147483647
}
function step(width,r){return Math.max(1,width*r.spacing/100)}
function count(points,width,r){if(!valid(r)||!points?.length||!Number.isFinite(width)||!Number.isInteger(width*2)||width<1||width>1000)return Infinity;var total=0;for(var i=1;i<points.length;i++)total+=Math.hypot(points[i][0]-points[i-1][0],points[i][1]-points[i-1][1]);return (1+Math.floor((total+1e-8)/step(width,r)))*r.density}
function admit(points,width,r){var n=count(points,width,r);return n<=MAX_STAMPS&&(width<=200||n*(width+2)*(width+2)<=64000000);}
function plan(points,width,r){
    if(!admit(points,width,r))return null;
    var out=[],state=r.seed>>>0,spacing=step(width,r),radius=width/2;
    function rand(){state=(Math.imul(state,1664525)+1013904223)>>>0;return state/4294967296;}
    function stamp(x,y,heading){for(var j=0;j<r.density;j++){
        var a=rand()*Math.PI*2,dist=Math.sqrt(rand())*radius*r.scatter/100,angle=(r.rotation+(rand()*2-1)*r.jitter)*Math.PI/180+(r.followPath?heading:0);
        out.push({x:x+Math.cos(a)*dist,y:y+Math.sin(a)*dist,angle:angle});
    }}
    var first=points[0],heading=points.length>1?Math.atan2(points[1][1]-first[1],points[1][0]-first[0]):0;
    stamp(first[0],first[1],heading);var next=spacing,travel=0;
    for(var i=1;i<points.length;i++){var p=points[i-1],q=points[i],dx=q[0]-p[0],dy=q[1]-p[1],len=Math.hypot(dx,dy);if(len<=0)continue;while(next<=travel+len+1e-8){var t=Math.min(1,(next-travel)/len);stamp(p[0]+dx*t,p[1]+dy*t,Math.atan2(dy,dx));next+=spacing;}travel+=len;}
    return out.length<=MAX_STAMPS?out:null;
}
