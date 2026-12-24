function limit(value) {
    return Number.isFinite(value) ? Math.max(0, Math.min(1, value)) : 0;
}

// A centered front key with a restrained top-right fill. Raising spreads
// the field and drops peak alpha; it never adds a face-wide dark wash.
function profile(elevation, gap, receivesDeckShade) {
    const lift = limit(elevation);
    const seam = limit(1 - Math.max(0, gap) / 19);
    return {spread: 3.6 + lift * 6,
        alpha: .58 - lift * .25,
        dx: -.45 - lift * .65, dy: 1.15 + lift * 1.65,
        contact: receivesDeckShade ? .31 * seam * (1 - lift) : 0,
        contactReach: 5 + 5 * seam};
}

function elevation(travel, raised) {
    return raised ? 1 : limit(Math.max(0, travel) / 50);
}

// The cord owns its paint crop, never the panel. A stable key excludes
// casters too distant to touch that crop and avoids repainting unrelated
// cables during a module slide. All coordinates are on one attested output.
function cordShadowKey(casters, crop, acceptsGroundShade) {
    const rect=r=>r && [r.x,r.y,r.width,r.height].every(Number.isFinite) && r.width>0 && r.height>0;
    if (!acceptsGroundShade || !rect(crop)) return "[]";
    const overlaps=(a,b)=>a.x<b.x+b.width && a.x+a.width>b.x && a.y<b.y+b.height && a.y+a.height>b.y;
    const local=r=>[r.x-crop.x,r.y-crop.y,r.width,r.height];
    const rows=[];
    for (const c of casters ?? []) {
        if (!rect(c?.face) || !Number.isFinite(c.elevation)) continue;
        const p=profile(c.elevation,0,false), f=c.face;
        const pad=c.kind==="px0" ? 20 : p.spread;
        const bounds={x:f.x-pad+Math.min(0,p.dx),y:f.y-pad+Math.min(0,p.dy),
            width:f.width+2*pad+Math.abs(p.dx),height:f.height+2*pad+Math.abs(p.dy)};
        if (!overlaps(bounds,crop) || (c.clip && (!rect(c.clip)||!overlaps(c.clip,crop)))) continue;
        rows.push({face:local(f),clip:c.clip?local(c.clip):null,profile:p,kind:c.kind??"module",
            corner:Number.isFinite(c.corner)?Math.max(0,c.corner):0,
            rise:Number.isFinite(c.rise)?Math.max(0,c.rise):0,
            topFeather:Number.isFinite(c.topFeather)?Math.max(2,Math.min(12,c.topFeather)):12});
    }
    return JSON.stringify(rows);
}
