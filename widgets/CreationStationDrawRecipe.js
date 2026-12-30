.pragma library
.import "CreationStationVectorContourRecipe.js" as Vector
var maxSamples=1024
function distance(a,b){return Math.hypot(a.x-b.x,a.y-b.y)}
function segmentDistance(p,a,b){
    const dx=b.x-a.x,dy=b.y-a.y,d=dx*dx+dy*dy;
    const t=d?Math.max(0,Math.min(1,((p.x-a.x)*dx+(p.y-a.y)*dy)/d)):0;
    return Math.hypot(p.x-a.x-t*dx,p.y-a.y-t*dy);
}
function simplify(points,epsilon){
    if(points.length<=2)return points.slice();
    const keep=new Set([0,points.length-1]),stack=[[0,points.length-1]];
    while(stack.length){
        const pair=stack.pop();let far=epsilon,index=-1;
        for(let i=pair[0]+1;i<pair[1];i++){
            const d=segmentDistance(points[i],points[pair[0]],points[pair[1]]);
            if(d>far){far=d;index=i;}
        }
        if(index>=0){keep.add(index);stack.push([pair[0],index],[index,pair[1]]);}
    }
    return points.filter((_,i)=>keep.has(i));
}
function corrected(raw,enabled,amount,closed){
    if(raw.length<2)return [];
    let points=raw.slice();
    if(enabled&&amount>0){
        // Gentle weighted smoothing with fixed open endpoints, then bounded
        // line simplification. Higher correction removes larger wobbles.
        const weight=amount/200;
        points=points.map((p,i)=>{
            if(!closed&&(i===0||i===points.length-1))return p;
            const a=points[(i+points.length-1)%points.length],b=points[(i+1)%points.length];
            return {x:p.x*(1-weight)+(a.x+b.x)*weight/2,y:p.y*(1-weight)+(a.y+b.y)*weight/2};
        });
        points=simplify(points,amount*.12);
    }
    return points;
}
function materialize(raw,enabled,amount,closed,color,strokeWidth){
    if(!Array.isArray(raw)||raw.length<2||raw.length>maxSamples||!raw.every(p=>Number.isFinite(p.x)&&Number.isFinite(p.y)&&Math.abs(p.x)<=320&&Math.abs(p.y)<=210)
       ||!Number.isInteger(amount)||amount<0||amount>100||!/^#[0-9a-fA-F]{6}$/.test(color)
       ||!Number.isInteger(strokeWidth)||strokeWidth<2||strokeWidth>40)return null;
    // A filled outline requires a deliberate closure near the first point.
    if(closed&&(raw.length<4||distance(raw[0],raw[raw.length-1])>24))return null;
    let points=raw.slice();
    if(closed&&distance(points[0],points[points.length-1])<2)points.pop();
    points=corrected(points,enabled,amount,closed);
    const max=Vector.maxCommands-(closed?1:0);
    if(points.length>max||points.length<(closed?3:2))return null;
    const xmin=Math.min(...points.map(p=>p.x)),xmax=Math.max(...points.map(p=>p.x));
    const ymin=Math.min(...points.map(p=>p.y)),ymax=Math.max(...points.map(p=>p.y));
    if(Math.hypot(xmax-xmin,ymax-ymin)<8)return null;
    if(closed){
        let area=0;for(let i=0;i<points.length;i++){const a=points[i],b=points[(i+1)%points.length];area+=a.x*b.y-b.x*a.y;}
        if(Math.abs(area)<32)return null;
    }
    const cx=Math.round((xmin+xmax)/2),cy=Math.round((ymin+ymax)/2);
    const pad=closed?1:Math.ceil(strokeWidth*.33)+1;
    const w=Math.max(80,Math.ceil(2*Math.max(cx-xmin,xmax-cx))+2*pad);
    const h=Math.max(60,Math.ceil(2*Math.max(cy-ymin,ymax-cy))+2*pad);
    if(w>640||h>420)return null;
    const commands=points.map((p,i)=>[i?"L":"M",Math.round((p.x-cx+w/2)*Vector.grid/w),Math.round((p.y-cy+h/2)*Vector.grid/h)]);
    if(closed)commands.push(["Z"]);
    const vectorContour={version:2,sourceKind:"draw",commands,fillRule:"nonzero",color:color.toUpperCase(),opacity:1000,strokeWidth:closed?0:strokeWidth};
    return Vector.valid(vectorContour)?{logicalWidth:w,logicalHeight:h,centerX:cx,centerY:cy,vectorContour}:null;
}
