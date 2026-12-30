// Document-space ruler geometry. No visual-grid, artwork or camera ownership.
function clamp(v,lo,hi){return Math.max(lo,Math.min(hi,v));}
function fixed(v){return Math.round(v*100000)/100000;}
function angle(dx,dy){return (Math.round(Math.atan2(dy,dx)*180/Math.PI)%180+180)%180;}
function calibrate(mode,x,y,w,h,prior){
    if(![2,3,4].includes(mode)||![x,y,w,h].every(Number.isFinite)||w<=0||h<=0||x<0||y<0||x>w||y>h)return null;
    const dx=x-w/2,dy=y-h/2,d=Math.hypot(dx,dy),spacing=d<2?(prior?.spacing??32):clamp(Math.round(d/3),4,512);
    if(mode===2)return {angle:d<2?(prior?.angle??0):angle(dx,dy),spacing:spacing};
    if(mode===3)return {x:fixed(x/w),y:fixed(y/h),spacing:spacing};
    return {x:fixed(x/w),y:fixed(y/h),step:prior?.step??30};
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
function begin(spec,p,w,h){
    if(!spec||![2,3,4].includes(spec.mode)||![p[0],p[1],w,h].every(Number.isFinite)||w<=0||h<=0)return null;
    const origin=anchor(spec,w,h),ctx={mode:spec.mode,w:w,h:h,origin:origin,raw:p.slice(),line:null,point:null,step:spec.step??30};
    if(spec.mode===2){
        const d=direction(spec.angle),n=[-d[1],d[0]],k=Math.round(dot(sub(p,origin),n)/spec.spacing);
        const offsets=[k,k-1,k+1];for(const i of offsets){ctx.line=line(pointOn(origin,n,i*spec.spacing),d,w,h);if(ctx.line)break;}
        if(!ctx.line)return null;ctx.point=projectLine(ctx.line,p);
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
    if(!ctx.line){
        const delta=sub(p,ctx.mode===4?ctx.origin:ctx.raw);
        if(Math.hypot(...delta)<.5)return ctx.point.slice();
        ctx.line=ctx.mode===3?line(ctx.point,Math.abs(delta[0])>=Math.abs(delta[1])?[1,0]:[0,1],ctx.w,ctx.h):rayLine(ctx.origin,p,ctx.step,ctx.w,ctx.h);
    }
    return ctx.line?projectLine(ctx.line,p):ctx.point.slice();
}
function guideSegments(spec,w,h,rect,zoom){
    if(!spec||![2,3,4].includes(spec.mode)||!Number.isFinite(zoom)||zoom<=0)return [];
    const clip=[clamp(rect[0],0,w),clamp(rect[1],0,h),clamp(rect[2],0,w),clamp(rect[3],0,h)];
    if(clip[0]>=clip[2]||clip[1]>=clip[3])return [];
    const origin=anchor(spec,w,h),out=[];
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
if(typeof module!=="undefined")module.exports={calibrate,begin,project,guideSegments};
