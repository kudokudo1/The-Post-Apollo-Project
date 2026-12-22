.pragma library
.import "MediaDeckCordGeometry.js" as Cord

// Prep only: these are logical coordinates for a future native renderer.
// Only its compositor transaction may acknowledge a buffer or present this
// proposal. A successful return says nothing about authority or display state.
function point(p) { return p && Number.isFinite(p.x) && Number.isFinite(p.y); }
function same(p,q) { return point(p) && point(q) && Math.hypot(p.x-q.x,p.y-q.y)<.01; }
function inside(p,w,h) { return point(p) && p.x>=0 && p.y>=0 && p.x<w && p.y<h; }
function rect(r,w,h) {
    return r && [r.x,r.y,r.width,r.height].every(Number.isFinite)
        && r.x>=0 && r.y>=0 && r.width>0 && r.height>0
        && r.x+r.width<=w && r.y+r.height<=h;
}
function request(output,proposal) {
    if (!output || typeof output.name !== "string" || !output.name
            || !Number.isFinite(output.width) || !Number.isFinite(output.height)
            || !Number.isSafeInteger(proposal?.serial) || proposal.serial<=0
            || proposal.output!==output.name
            || !rect(proposal.from,output.width,output.height) || !rect(proposal.to,output.width,output.height)
            || proposal.from.width!==proposal.to.width || proposal.from.height!==proposal.to.height)
        return null;
    return {serial:proposal.serial,output:output.name,from:proposal.from,to:proposal.to,
        dx:proposal.to.x-proposal.from.x,dy:proposal.to.y-proposal.from.y,
        width:output.width,height:output.height};
}
function translated(frame,dx,dy) {
    if (!point(frame?.front) || !point(frame?.junction) || !point(frame?.axis)
            || !Number.isFinite(frame.angle) || !(frame.scale>0 && Number.isFinite(frame.scale))) return null;
    const shift=p=>({x:p.x+dx,y:p.y+dy});
    return {front:shift(frame.front),junction:shift(frame.junction),
        axis:{x:frame.axis.x,y:frame.axis.y},angle:frame.angle,scale:frame.scale,
        seated:frame.seated === true,depth:frame.depth,span:frame.span,length:frame.length,pivot:frame.pivot};
}
function compose(job,first,second,movingFirst,length,preferredSide) {
    if (!job || !Number.isFinite(length) || length<=0) return null;
    const a=translated(first,movingFirst ? job.dx : 0,movingFirst ? job.dy : 0);
    const b=translated(second,movingFirst ? 0 : job.dx,movingFirst ? 0 : job.dy);
    if (!a || !b || ![a.front,a.junction,b.front,b.junction].every(p=>inside(p,job.width,job.height))
            || Math.hypot(a.junction.x-b.junction.x,a.junction.y-b.junction.y)>length+.01)
        return null;
    const route=Cord.sharedLay({point:a.junction,axis:a.axis},{point:b.junction,axis:b.axis},1,
        length,job.width,job.height,preferredSide);
    if (!same(Cord.routeEndpoint(route,false),a.junction) || !same(Cord.routeEndpoint(route,true),b.junction))
        return null;
    return {serial:job.serial,output:job.output,first:a,second:b,route};
}
