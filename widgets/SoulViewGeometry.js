// Camera-only affine geometry. All calculations are bounded by the viewport;
// no artwork or document coordinates are rewritten.
.pragma library
function normalized(angle){return ((angle%360)+360)%360;}
function valid(angle){return Number.isInteger(angle)&&angle>=0&&angle<360&&angle%30===0;}
function trig(angle){
    const rad=normalized(angle)*Math.PI/180;
    const snap=x=>Math.abs(x)<1e-12?0:Math.abs(Math.abs(x)-1)<1e-12?Math.sign(x):x;
    return {c:snap(Math.cos(rad)),s:snap(Math.sin(rad))};
}
function delta(x,y,angle){const t=trig(angle);return {x:t.c*x-t.s*y,y:t.s*x+t.c*y};}
function rotateAround(x,y,w,h,angle){const p=delta(x-w/2,y-h/2,angle);return {x:p.x+w/2,y:p.y+h/2};}
// Reflection is applied AFTER rotation in screen space. All pointer
// transforms apply the matching inverse; artwork remains in logical space.
function toScreen(x,y,w,h,angle,mirrorY=false,mirrorX=false){const p=rotateAround(x,y,w,h,angle);return {x:mirrorX?w-p.x:p.x,y:mirrorY?h-p.y:p.y};}
function fromScreen(x,y,w,h,angle,mirrorY=false,mirrorX=false){return rotateAround(mirrorX?w-x:x,mirrorY?h-y:y,w,h,-angle);}
function fromScreenDelta(x,y,angle,mirrorY=false,mirrorX=false){return delta(mirrorX?-x:x,mirrorY?-y:y,-angle);}
function turn(angle,step,mirrorY=false,mirrorX=false){return normalized(angle+(mirrorY!==mirrorX?-step:step));}
function bounds(w,h,angle){const t=trig(angle);return {width:Math.abs(t.c)*w+Math.abs(t.s)*h,height:Math.abs(t.s)*w+Math.abs(t.c)*h};}
function clipPolygon(points){
    // Clip the normalized camera quadrilateral against the unit board.
    const edges=[{axis:"x",v:0,sign:1},{axis:"x",v:1,sign:-1},{axis:"y",v:0,sign:1},{axis:"y",v:1,sign:-1}];
    let out=points.slice();
    for(const edge of edges){
        const src=out;out=[];if(!src.length)break;
        const inside=p=>edge.sign*(p[edge.axis]-edge.v)>=-1e-10;
        function cross(a,b){const t=(edge.v-a[edge.axis])/(b[edge.axis]-a[edge.axis]);const p={x:a.x+t*(b.x-a.x),y:a.y+t*(b.y-a.y)};p[edge.axis]=edge.v;return p;}
        let prior=src[src.length-1];
        for(const p of src){const a=inside(prior),b=inside(p);if(a!==b)out.push(cross(prior,p));if(b)out.push(p);prior=p;}
    }
    return out.map(p=>({x:Math.max(0,Math.min(1,p.x)),y:Math.max(0,Math.min(1,p.y))}));
}
function polygonArea(points){
    let sum=0;for(let i=0;i<points.length;i++){const a=points[i],b=points[(i+1)%points.length];sum+=a.x*b.y-b.x*a.y;}return Math.abs(sum)/2;
}
