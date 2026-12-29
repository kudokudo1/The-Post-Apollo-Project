.pragma library

// Visual packets on the already solved cord. No route, stock, seat or
// provider state is written here. A packet is finite-lived, with a signed
// source and fixed-end reflections. At most eight packets per cable.
var maxPackets = 8;
var maxDisplacement = 12;
var lifetime = 1500;

function clamp(value,lo,hi) { return Math.max(lo,Math.min(hi,value)); }
function smooth(value) { const t=clamp(value,0,1); return t*t*(3-2*t); }
function pose(a,b) {
    if (!a || !b || ![a.x,a.y,b.x,b.y].every(Number.isFinite)) return null;
    return {ax:a.x,ay:a.y,bx:b.x,by:b.y};
}
function advance(state, next, now) {
    if (!next || !Number.isFinite(now)) return {previous:null,packets:[],paint:null};
    const before=state?.previous, packets=(state?.packets || []).filter(p=>{
        const age=now-p.at;
        return age>=0 && age<lifetime && Math.abs(p.amount)*Math.exp(-age/450)>.12;
    });
    if (before) {
        const ax=next.ax-before.ax, ay=next.ay-before.ay;
        const bx=next.bx-before.bx, by=next.by-before.by;
        const dx=ax-bx, dy=ay-by, span=Math.hypot(next.bx-next.ax,next.by-next.ay);
        // A rigid common translation introduces no packet: both ends and
        // the current lay moved together, not through one another.
        if (Math.hypot(dx,dy)>.12 && span>8) {
            const nx=-(next.by-next.ay)/span, ny=(next.bx-next.ax)/span;
            const signed=clamp((dx*nx+dy*ny)*.72,-maxDisplacement,maxDisplacement);
            const aTravel=Math.hypot(ax,ay), bTravel=Math.hypot(bx,by);
            const total=aTravel+bTravel;
            if (total>.12) for (const [source,amount] of [
                    [0,signed*aTravel/total],[1,-signed*bTravel/total]]) {
                if (Math.abs(amount)>.18) {
                    // Coalesce extremely close same-source impulses; the
                    // newest move wins rather than accumulating unbounded stock.
                    const index=packets.findIndex(p=>p.source===source && now-p.at<24);
                    if (index>=0) packets.splice(index,1);
                    packets.push({source,amount,at:now});
                }
            }
        }
    }
    const bounded=packets.slice(-maxPackets);
    return {previous:next,packets:bounded,paint:bounded.length?{now,packets:bounded}:null};
}

// Odd periodic image pair on [0,L]. Both physical ends are fixed, and
// an incident bump returns with inverted sign. No phase seam at reflection.
function field(paint,total) {
    if (!paint || !(total>36)) return [];
    const period=2*total, width=clamp(total*.17,14,48);
    return paint.packets.map(p=>{
        const age=paint.now-p.at;
        return {source:p.source,center:((age*.62)%period+period)%period,width,period,
            amount:p.amount*Math.exp(-Math.max(0,age)/450)};
    });
}
function bump(delta, width, period) {
    const d=delta-Math.round(delta/period)*period;
    if (Math.abs(d)>=width) return 0;
    const c=Math.cos(Math.PI*d/width);
    return .5*(1+c)*c;
}
function offsetAt(distance,total,packets) {
    let sum=0;
    for (const p of packets) {
        const s=p.source===0?distance:total-distance;
        sum+=p.amount*(bump(s-p.center,p.width,p.period)
            -bump(s+p.center,p.width,p.period));
    }
    // Protect both straight collar tangents, not only the exact endpoints.
    const clearance=Math.min(distance,total-distance);
    return clamp(sum,-maxDisplacement,maxDisplacement)*smooth((clearance-18)/18);
}
function polylineLength(points, offsets, factor) {
    let length=0, px=points[0].x+factor*offsets[0].x, py=points[0].y+factor*offsets[0].y;
    for (let i=1;i<points.length;i++) {
        const x=points[i].x+factor*offsets[i].x, y=points[i].y+factor*offsets[i].y;
        length+=Math.hypot(x-px,y-py); px=x; py=y;
    }
    return length;
}
function deform(points,total,paint,budget,bounds,barrel) {
    const packets=field(paint,total);
    if (!packets.length || points.length<3) return points;
    const start=points[0], end=points[points.length-1];
    const chord=Math.hypot(end.x-start.x,end.y-start.y);
    // At near-full reach there is no visible slack to animate. The existing
    // solver's .6px measuring tolerance is the only extra visual allowance.
    const stock=Number.isFinite(budget)&&budget>0?budget:total;
    if (stock<=chord+1) return points;
    const limit=Math.max(total,stock)+.6;
    const offsets=points.map((point,i)=>{
        const a=points[Math.max(0,i-1)], b=points[Math.min(points.length-1,i+1)];
        const dx=b.x-a.x,dy=b.y-a.y,n=Math.hypot(dx,dy);
        if (n<.001) return {x:0,y:0};
        let displacement=offsetAt(point.distance,total,packets);
        // Every independently painted clip remains welded to the rope.
        // Accept the old single-frame argument as well as a second clip.
        for (const mounted of Array.isArray(barrel) ? barrel : barrel ? [barrel] : []) {
            const away=Math.hypot(point.x-mounted.x,point.y-mounted.y);
            displacement*=smooth((away-28)/14);
        }
        if (bounds) {
            const clearance=Math.min(point.x-bounds.left,bounds.right-point.x,
                point.y-bounds.top,bounds.bottom-point.y);
            displacement*=smooth((clearance-4)/maxDisplacement);
        }
        return {x:-dy/n*displacement,y:dx/n*displacement};
    });
    let factor=1;
    if (polylineLength(points,offsets,factor)>limit) {
        let lo=0,hi=1;
        for (let i=0;i<6;i++) {
            const mid=(lo+hi)/2;
            if (polylineLength(points,offsets,mid)<=limit) lo=mid;
            else hi=mid;
        }
        factor=lo;
    }
    if (factor===0) return points;
    return points.map((point,i)=>({x:point.x+factor*offsets[i].x,
        y:point.y+factor*offsets[i].y,distance:point.distance}));
}
