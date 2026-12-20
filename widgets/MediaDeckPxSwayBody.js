.pragma library

// Read-only Sway IPC witness; no window selection from names alone and
// no operations on general windows. A bare chassis has no server-frame
// offset: refuse decorated or incompatible sizes instead of guessing.
function read(raw, pid, title, width, height) {
    if (typeof raw !== "string" || raw.length > 4000000 || !Number.isInteger(pid)
            || pid <= 0 || !title || width <= 0 || height <= 0) return null;
    let tree;
    try { tree = JSON.parse(raw); } catch (_) { return null; }
    const matches = [];
    function walk(node, output) {
        if (!node || typeof node !== "object") return;
        if (node.type === "output") output = node.name;
        if (node.name === title && node.pid === pid) {
            const r = node.rect;
            const g = node.geometry;
            const bare = (node.border === "none" || node.border === "csd")
                && r?.width === width && r?.height === height
                && g?.width === width && g?.height === height;
            matches.push(node.type === "floating_con" && node.visible === true
                && node.app_id === "org.quickshell" && output && bare
                && Number.isInteger(node.id) && Number.isFinite(r?.x) && Number.isFinite(r?.y)
                ? {id: node.id, output, x:r.x, y:r.y, width:r.width, height:r.height} : null);
        }
        for (const child of node.nodes ?? []) walk(child, output);
        for (const child of node.floating_nodes ?? []) walk(child, output);
    }
    walk(tree, null);
    return matches.length === 1 ? matches[0] : null;
}

// Leave the compositor's placement unchanged when the actual drag grip is
// already reachable. The candidate stays on the same logical output.
function uncoveredPosition(body, viewport, grip, occluders, dock) {
    const valid = r => r && [r.x,r.y,r.width,r.height].every(Number.isFinite) && r.width > 0 && r.height > 0;
    if (![body,viewport,grip].every(valid) || !Array.isArray(occluders)) return null;
    const blocks = occluders.filter(valid);
    const overlaps = (a,b) => a.x < b.x + b.width && a.x + a.width > b.x
        && a.y < b.y + b.height && a.y + a.height > b.y;
    const gripAt = (x,y) => ({x:x+grip.x,y:y+grip.y,width:grip.width,height:grip.height});
    if (!blocks.some(b => overlaps(gripAt(body.x, body.y), b))) return null;
    const loX = viewport.x + 8, hiX = viewport.x + viewport.width - body.width - 8;
    const loY = viewport.y + 8, hiY = viewport.y + viewport.height - body.height - 8;
    if (hiX < loX || hiY < loY) return null;
    const xs = [body.x,loX,hiX];
    const ys = [body.y,loY,hiY];
    for (const r of blocks) {
        xs.push(r.x-body.width-12, r.x+r.width+12, r.x-grip.x-grip.width-12, r.x+r.width-grip.x+12);
        ys.push(r.y-body.height-12, r.y+r.height+12, r.y-grip.y-grip.height-12, r.y+r.height-grip.y+12);
    }
    let best = null, score = Infinity;
    for (const xx of xs) for (const yy of ys) {
        const x = Math.round(Math.max(loX, Math.min(hiX, xx)));
        const y = Math.round(Math.max(loY, Math.min(hiY, yy)));
        if (blocks.some(r => overlaps(gripAt(x,y), r))) continue;
        const box = {x,y,width:body.width,height:body.height};
        const occlusion = blocks.reduce((area,r) => area + Math.max(0,Math.min(x+box.width,r.x+r.width)-Math.max(x,r.x))
            * Math.max(0,Math.min(y+box.height,r.y+r.height)-Math.max(y,r.y)), 0);
        const away = valid(dock) ? Math.hypot(x-dock.x,y-dock.y) : 0;
        const s = occlusion * 100 + Math.hypot(x-body.x,y-body.y) + .18 * away;
        if (s < score) { best = {x,y}; score = s; }
    }
    return best;
}

// Vertical capture is bounded by the guides actually painted on the deck.
// There must still be contact with both paired groups; one rail alone is not home.
function matchesDock(body, seat, guides) {
    if (!body || !seat || ![body.x,body.y,body.width,body.height,seat.x,seat.y,seat.width,seat.height].every(Number.isFinite)
            || seat.width <= 0 || seat.height <= 0 || body.width !== seat.width || body.height !== seat.height
            || Math.abs(body.x-seat.x) > 15) return false;
    const top = body.y-seat.y;
    if (!guides) return Math.abs(top) <= 15;
    const bottom = top+body.height, a = guides.inset, b = a+guides.main,
        c = b+guides.gap, d = c+guides.companion, min = guides.contact;
    if (![a,b,c,d,min].every(Number.isFinite) || a < 0 || min <= 0 || seat.height < 2*d+4)
        return Math.abs(top) <= 15;
    const hit = (lo,hi) => Math.min(bottom,hi)-Math.max(top,lo) >= min;
    return (hit(a,b) || hit(c,d)) && (hit(seat.height-b,seat.height-a) || hit(seat.height-d,seat.height-c));
}
