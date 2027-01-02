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
