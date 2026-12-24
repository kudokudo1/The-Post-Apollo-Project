.pragma library

// Shared held-direction math formerly local to the analog patch registry.
function startingMotion(angle) {
    return {x: 0, y: 0, vx: 0, vy: 0, angle};
}
function followMotion(previous, delta) {
    const dx = delta.x - previous.x, dy = delta.y - previous.y;
    if (Math.hypot(dx, dy) < 3) return previous;
    const oldLength = Math.hypot(previous.vx, previous.vy);
    const length = Math.hypot(dx, dy);
    // Directional smoothing, not distance smoothing. A fast pixel jump
    // cannot outweigh several recent samples just because it was large.
    const weight = oldLength && (previous.vx * dx + previous.vy * dy) / (oldLength * length) > -.7 ? .62 : 0;
    const vx = previous.vx * weight + dx / length * (1 - weight);
    const vy = previous.vy * weight + dy / length * (1 - weight);
    return {x: delta.x, y: delta.y, vx, vy,
        angle: Math.hypot(vx, vy) > .15 ? Math.atan2(vx, -vy) * 180 / Math.PI : previous.angle};
}

// All positions are in one output-local pixel space. The grip is anchored
// at its original local contact point, not at an inferred center.
function rotate(x,y,angle) {
    const r=angle*Math.PI/180, c=Math.cos(r), s=Math.sin(r);
    return {x:c*x-s*y,y:s*x+c*y};
}
function originAt(pointer,contact,angle) {
    const q=rotate(contact.x,contact.y,angle);
    return {x:pointer.x-q.x,y:pointer.y-q.y};
}
function worldPoint(origin,local,angle) {
    const p=rotate(local.x,local.y,angle);
    return {x:origin.x+p.x,y:origin.y+p.y};
}
function bounds(width,height,angle) {
    const p=[[0,0],[width,0],[width,height],[0,height]].map(([x,y])=>rotate(x,y,angle));
    return {left:Math.min(...p.map(q=>q.x)),right:Math.max(...p.map(q=>q.x)),
        top:Math.min(...p.map(q=>q.y)),bottom:Math.max(...p.map(q=>q.y))};
}
function clampOrigin(origin,width,height,angle,outWidth,outHeight,minY=null) {
    const b=bounds(width,height,angle);
    return {x:Math.max(-b.left,Math.min(outWidth-b.right,origin.x)),
        y:Math.max(minY===null ? -b.top : Math.min(-b.top,minY),
            Math.min(outHeight-b.bottom,origin.y))};
}
function shortArc(from,to) { return ((to-from+540)%360)-180; }
function guidedAngle(angle, target, distance, range=58, exact=14) {
    const fraction=Math.max(0,Math.min(1,(range-distance)/(range-exact)));
    return angle+fraction*fraction*(3-2*fraction)*shortArc(angle,target);
}

// Rasterize the actual transformed input silhouette, not its bounding box.
// Each source band is an axis-aligned solid rectangle in art-local space.
// One scan sample per output row, then merge only intersecting intervals.
function inputRows(bands,origin,angle,clipHeight) {
    const polygons=[];
    for(const [l,t,r,b] of bands) {
        const bottom=Math.min(b,clipHeight);
        if(bottom<=t) continue;
        polygons.push([[l,t],[r,t],[r,bottom],[l,bottom]].map(([x,y])=>
            worldPoint(origin,{x,y},angle)));
    }
    if(!polygons.length) return [];
    const points=[];
    for (const polygon of polygons) for (const point of polygon) points.push(point);
    const minY=Math.floor(Math.min(...points.map(p=>p.y)));
    const maxY=Math.ceil(Math.max(...points.map(p=>p.y)));
    const rows=[];
    for(let y=minY;y<maxY;++y) {
        const sample=y+.5, spans=[];
        for(const poly of polygons) {
            const cuts=[];
            for(let i=0;i<poly.length;++i) {
                const a=poly[i],b=poly[(i+1)%poly.length];
                if((a.y<=sample && b.y>sample)||(b.y<=sample && a.y>sample))
                    cuts.push(a.x+(sample-a.y)*(b.x-a.x)/(b.y-a.y));
            }
            if(cuts.length===2) spans.push([Math.floor(Math.min(...cuts)),Math.ceil(Math.max(...cuts))]);
        }
        spans.sort((a,b)=>a[0]-b[0]);
        const merged=[];
        for(const span of spans) {
            const last=merged[merged.length-1];
            if(last && span[0]<=last[1]) last[1]=Math.max(last[1],span[1]);
            else merged.push(span.slice());
        }
        for(const [left,right] of merged) if(right>left) {
            const last=rows[rows.length-1];
            if(last && last.x===left && last.width===right-left && last.y+last.height===y)
                last.height++;
            else rows.push({x:left,y,width:right-left,height:1});
        }
    }
    return rows;
}
