.pragma library

// The first part of a capsule's travel must clear the real socket axis. A
// tangential hand pull also pays out axial travel, rather than snagging.
function axis(angle){const r=angle*Math.PI/180;return {x:-Math.sin(r),y:Math.cos(r)};}
function clearance(pin,scale){return Math.max(8,pin+2*Math.max(.5,scale));}
function begin(origin,angle,clear){
    return {origin:{x:origin.x,y:origin.y},axis:axis(angle),angle,clear,progress:0,cleared:false,away:false,offset:null};
}
function drag(start,delta){
    if(!start||!Number.isFinite(delta?.x)||!Number.isFinite(delta?.y))return null;
    const a=start.axis,ax=delta.x*a.x+delta.y*a.y,ac=delta.x*a.y-delta.y*a.x;
    const progress=Math.max(0,ax,Math.abs(ac)*.65);
    let s=Object.assign({},start),tip;
    if(!s.cleared&&progress<s.clear){
        s.progress=progress;
        tip={x:s.origin.x+a.x*progress,y:s.origin.y+a.y*progress};
    }else{
        if(!s.cleared){
            const fraction=Math.min(1,s.clear/Math.max(.0001,progress));
            s.offset={x:a.x*s.clear-delta.x*fraction,y:a.y*s.clear-delta.y*fraction};
            s.cleared=true;s.progress=s.clear;
        }
        tip={x:s.origin.x+delta.x+s.offset.x,y:s.origin.y+delta.y+s.offset.y};
        if(Math.hypot(tip.x-s.origin.x,tip.y-s.origin.y)>=s.clear+14)s.away=true;
    }
    return {state:s,tip};
}
function eject(origin,angle,span,length,pin,scale,screen){
    if(!origin||!screen||![origin.x,origin.y,angle,span,length,pin,scale,screen.width,screen.height].every(Number.isFinite)||span<=0||length<=0)return null;
    const a=axis(angle),clear=clearance(pin,scale),side=span/2;
    const candidates=[];
    if(Math.abs(a.x)>.0001)candidates.push((a.x>0?screen.width-3-origin.x:origin.x-3)/Math.abs(a.x)-length-side*Math.abs(a.y/a.x));
    if(Math.abs(a.y)>.0001)candidates.push((a.y>0?screen.height-3-origin.y:origin.y-3)/Math.abs(a.y)-length-side*Math.abs(a.x/a.y));
    const max=Math.min(...candidates),travel=Math.min(clear+14,Math.max(0,max));
    if(travel<clear)return null;
    const end={x:origin.x+a.x*travel,y:origin.y+a.y*travel};
    // End pose, including the exposed pin, must stay inside its own output.
    const points=[];
    for(const along of [-pin,length])for(const across of [-side,side])points.push({x:end.x+a.x*along+a.y*across,y:end.y+a.y*along-a.x*across});
    if(points.some(p=>p.x<2||p.y<2||p.x>screen.width-2||p.y>screen.height-2))return null;
    return {origin:{x:origin.x,y:origin.y},end,angle,distance:travel};
}

// A main deck can sit only a few pixels above an output boundary. Keep
// the connector axial until free; only then tip the body into a legal
// resting orientation. A small transient output-edge occlusion is allowed
// solely here; the body must remain predominantly visible and finish fully
// inside its original output. No jump, alternate socket or output moving.
function bodyCorners(point,angle,span,length,forward){
    const a=axis(angle),b={x:a.y,y:-a.x},q=span/2;
    return [[-forward,-q],[-forward,q],[length,q],[length,-q]].map(([l,s])=>({x:point.x+l*a.x+s*b.x,y:point.y+l*a.y+s*b.y}));
}
function clipHalf(poly,key,bound,sign){
    const out=[];
    if(!poly.length)return out;
    for(let i=0;i<poly.length;++i){
        const a=poly[i],b=poly[(i+1)%poly.length],fa=(a[key]-bound)*sign,fb=(b[key]-bound)*sign;
        if(fa>=0)out.push(a);
        if((fa>=0)!==(fb>=0)){const t=fa/(fa-fb);out.push({x:a.x+(b.x-a.x)*t,y:a.y+(b.y-a.y)*t});}
    }
    return out;
}
function visibleBodyFraction(point,angle,span,length,screen){
    let p=bodyCorners(point,angle,span,length,0);
    for(const [k,b,s] of [["x",0,1],["x",screen.width,-1],["y",0,1],["y",screen.height,-1]])p=clipHalf(p,k,b,s);
    let sum=0;
    for(let i=0;i<p.length;++i){const a=p[i],b=p[(i+1)%p.length];sum+=a.x*b.y-a.y*b.x;}
    return Math.abs(sum)/(2*span*length);
}
function ejectTurnAtEdge(origin,angle,span,length,pin,scale,screen){
    const straight=eject(origin,angle,span,length,pin,scale,screen);
    if(straight)return straight;
    if(!origin||!screen||![origin.x,origin.y,angle,span,length,pin,scale,screen.width,screen.height].every(Number.isFinite)||span<=0||length<=0)return null;
    const a=axis(angle),clear=clearance(pin,scale),end={x:origin.x+a.x*clear,y:origin.y+a.y*clear};
    if(visibleBodyFraction(origin,angle,span,length,screen)<.75||visibleBodyFraction(end,angle,span,length,screen)<.75)return null;
    for(const sign of [1,-1]){
        const target=angle+sign*90;
        if(bodyCorners(end,target,span,length,pin).some(p=>p.x<2||p.y<2||p.x>screen.width-2||p.y>screen.height-2))continue;
        // A conservative swept-border area allowance between angle
        // samples protects even unsampled instants of the rigid turn.
        const n=180,r=Math.hypot(length,span/2),d=r*Math.PI/(4*n);
        const margin=(2*(span+length)*d+Math.PI*d*d)/(span*length);
        let valid=true;
        for(let i=0;i<=n;i++)if(visibleBodyFraction(end,angle+sign*90*i/n,span,length,screen)<.75+margin){valid=false;break;}
        if(!valid)continue;
        const canonical=((target+180)%360+360)%360-180;
        return {origin:{x:origin.x,y:origin.y},end,angle:canonical===-180?180:canonical,startAngle:angle,turnSign:sign,distance:clear};
    }
    return null;
}
function ejectionFrame(plan,progress){
    if(!plan)return null;
    const t=Math.max(0,Math.min(1,progress)),travel=plan.turnSign?Math.min(1,t/.55):t;
    const turn=plan.turnSign?Math.max(0,(t-.55)/.45):0;
    return {tip:{x:plan.origin.x+(plan.end.x-plan.origin.x)*travel,y:plan.origin.y+(plan.end.y-plan.origin.y)*travel},
        angle:plan.turnSign?plan.startAngle+plan.turnSign*90*turn:plan.angle,travel:plan.distance*travel};
}
