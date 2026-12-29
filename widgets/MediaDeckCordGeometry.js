.pragma library

// Endpoints are painted neck centers and outward unit vectors in one
// coordinate space. A hidden end supplies a case-entry point instead.
// A new loose mate hangs down from its real owner before it is ever
// placed by hand. Choose an upward fallback only when the output ends.
function looseHang(origin, screen, sleeve, span, straight = false) {
    if (!origin || !screen || ![origin.x,origin.y,screen.width,screen.height,sleeve,span].every(Number.isFinite)
            || origin.x < 0 || origin.y < 0 || screen.width < span+12 || screen.height < sleeve+12) return null;
    const gap = Math.max(18, span*.8), side = origin.x > screen.width/2 ? -1 : 1;
    const clampX = x => Math.max(span/2+6, Math.min(screen.width-span/2-6, x));
    const x = clampX(origin.x + side*gap);
    const fall = Math.max(92, sleeve*2.6 + 34);
    const down = Math.min(screen.height-8, origin.y+fall);
    // A known downward outlet can hang from its own centerline if both
    // plug bodies and a short length of actual wire fit below it.
    if (straight && down - origin.y >= sleeve * 2 + 10)
        return {tip:{x:clampX(origin.x),y:Math.max(sleeve+6,down)}, angle:180};
    if (down-origin.y >= sleeve*.7 + 14)
        return {tip:{x,y:Math.max(sleeve+6,down)}, angle:180};
    return {tip:{x,y:Math.max(6,Math.min(screen.height-sleeve-6,origin.y-Math.max(26,sleeve*.6)))},angle:0};
}

function smoothUnit(value) {
    const t = Math.max(0, Math.min(1, value));
    return t*t*(3-2*t);
}
function snapTension(distance) {
    return smoothUnit((26-distance)/13);
}
function cordTension(a,b,seating) {
    const stretch = smoothUnit((Math.hypot(a.x-b.x,a.y-b.y)-420)/780);
    return 1-(1-Math.max(0,Math.min(1,seating)))*(1-stretch);
}

function solve(a, aOut, b, bOut, tension = 0) {
    if (!a || !b || ![a.x, a.y, b.x, b.y].every(Number.isFinite))
        return null;
    const dx = b.x - a.x, dy = b.y - a.y;
    const distance = Math.hypot(dx, dy);
    if (distance < 0.02) return null;
    const axis = {x: dx / distance, y: dy / distance};
    const normal = {x: -axis.y, y: axis.x};
    const unit = (candidate, fallback) => {
        const length = Math.hypot(candidate?.x ?? 0, candidate?.y ?? 0);
        return Number.isFinite(length) && length > 0.001
            ? {x: candidate.x / length, y: candidate.y / length} : fallback;
    };
    const u = unit(aOut, axis);
    const v = unit(bOut, {x: -axis.x, y: -axis.y});
    const dot = (p, q) => p.x * q.x + p.y * q.y;
    const offset = (p, q, amount) => ({x: p.x + q.x * amount, y: p.y + q.y * amount});

    // Less slack on short pulls. Keep most of the bow on the side the two
    // strain reliefs already point to, with only a small pull toward gravity.
    // Perpendicular bow keeps the center progressing along the chord.
    const lift = Math.min(33, distance * 0.19);
    const gravity = Math.min(13, Math.abs(dx) * 0.058, distance * 0.11);
    let rawBow = (dot(u, normal) + dot(v, normal)) * lift * 0.7 + normal.y * gravity;
    // With a reversed cardinal exit, the chord and both neck handles
    // can be collinear. A cubic would trace back over its own throat.
    // Seed a shallow lateral turn only where existing natural bow is too
    // small. Reverse endpoint order flips the normal and sign together.
    const reversal = smoothUnit((Math.max(-dot(u,axis),dot(v,axis))-.88)/.12);
    const vertical = Math.abs(axis.y) > Math.abs(axis.x);
    const cardinal = smoothUnit((Math.max(Math.abs(axis.x),Math.abs(axis.y))-.94)/.06);
    const handed = vertical ? Math.sign(normal.x) : Math.sign(normal.y);
    const clearance = Math.min(12,distance*.17);
    rawBow += handed * reversal * cardinal * clearance
        * (1-smoothUnit(Math.abs(rawBow)/Math.max(.001,clearance)));
    const bound = Math.min(45, distance * 0.32);
    const stiffness = Math.max(0, Math.min(1, tension));
    const bow = Math.max(-bound, Math.min(bound, rawBow)) * (1-.82*stiffness);
    const mid = offset({x: (a.x + b.x) / 2, y: (a.y + b.y) / 2}, normal, bow);

    // When a connector faces away, honor its tangent without projecting a
    // long loop behind the plug. Both cubic halves share the exact center
    // tangent and handle length, so there's no kink as the cord moves.
    const endHandle = alignment => Math.min(57, distance * (0.245 + 0.085 * alignment))
        * (1-.64*stiffness*(1-alignment)/2);
    const middleHandle = Math.min(63, distance * 0.16);
    const c0 = offset(a, u, endHandle(dot(u, axis)));
    const c1 = offset(mid, axis, -middleHandle);
    const c2 = offset(mid, axis, middleHandle);
    const c3 = offset(b, v, endHandle(-dot(v, axis)));
    return {a, c0, c1, mid, c2, c3, b};
}

// Convex hull of the same curve supplies compact canvas bounds. This keeps
// tight rotated pulls and window-spanning bends from clipping at a fixed box.
// Two solver runs share a tangent at a point within the occluding case.
// Pick a point near the straight run rather than detouring via the case center.
// Logical pixels of painted cable, not the distance between the plug tips.
function routeLength(route) {
    if (!route) return 0;
    const measure = (a,b,c,d) => {
        let before = a, length = 0;
        for (let i = 1; i <= 14; i++) {
            const t = i/14, u = 1-t;
            const p = {x:u*u*u*a.x+3*u*u*t*b.x+3*u*t*t*c.x+t*t*t*d.x,
                       y:u*u*u*a.y+3*u*u*t*b.y+3*u*t*t*c.y+t*t*t*d.y};
            length += Math.hypot(p.x-before.x,p.y-before.y);
            before = p;
        }
        return length;
    };
    return (Array.isArray(route) ? route : [route]).reduce((sum, r) =>
        sum + measure(r.a,r.c0,r.c1,r.mid) + measure(r.mid,r.c2,r.c3,r.b),0);
}

function restrictReach(anchor, moving, length) {
    const dx = moving.x-anchor.x, dy = moving.y-anchor.y, span = Math.hypot(dx,dy);
    return span > length && span > .01
        ? {x:anchor.x+dx*length/span, y:anchor.y+dy*length/span} : moving;
}

// The loose mate responds from the first pull, not just after all slack
// goes taut. Use displacement from one immutable pickup frame so event
// frequency and re-sampling a stopped pointer cannot move the mate.
function followLooseEnd(start, pullStart, pull, budget, scale) {
    if (!start || !pullStart || !pull || !(budget > .1)
            || ![start.x,start.y,pullStart.x,pullStart.y,pull.x,pull.y,scale].every(Number.isFinite))
        return start;
    const dx=pull.x-pullStart.x,dy=pull.y-pullStart.y, travel=Math.hypot(dx,dy);
    if (travel < .01) return start;
    const fraction=.23+.32*smoothUnit(travel/Math.max(24,budget));
    const aim={x:start.x+dx*fraction,y:start.y+dy*fraction};
    const natural=Math.hypot(start.x-pullStart.x,start.y-pullStart.y);
    const limit=Math.max(natural, budget-Math.min(2.5*scale,budget*.08));
    const span=Math.hypot(aim.x-pull.x,aim.y-pull.y);
    const feather=Math.min(limit*.12,Math.max(1,scale*9));
    // Continuous first derivative into the reach constraint, rather than
    // a rigid kick when the hand first crosses a slightly slack cord.
    const softness=feather*smoothUnit(travel/Math.max(24,budget*.55));
    if (span <= limit-softness || span < .01) return aim;
    if (softness < .01 || span >= limit+softness) return restrictReach(pull,aim,limit);
    const takeUp=span-limit+softness;
    return restrictReach(pull,aim,span-takeUp*takeUp/(4*softness));
}

// A grab follows the cord already present. The unheld bare route is
// sampled once; paint-only selector bends and hand distance are never stock.
function outputLeadLimit(width,height,scale) {
    return Math.hypot(Math.max(0,width),Math.max(0,height)) + 24*Math.max(0,scale);
}

function grabReach(stock, unheld, a, b, width, height, scale) {
    const limit=outputLeadLimit(width,height,scale);
    const span=a && b ? Math.hypot(b.x-a.x,b.y-a.y) : 0;
    if (!Number.isFinite(limit) || !Number.isFinite(span)) return 0;
    const initial=Number.isFinite(stock) && stock>0 ? stock : Math.max(0,unheld || 0);
    // Exact seats may already be farther apart than a short stored budget.
    // Do not yank them at press or use that span to change the stored size.
    return Math.min(limit,Math.max(span,initial));
}

// Bounded intentional payout from the immutable pickup budget and hand distance.
function manualPayoutReach(start,current,distance,width,height,scale) {
    if (!Number.isFinite(distance)) return current;
    const extension=Math.min(distance,outputLeadLimit(width,height,scale))-start;
    return extension>8 ? Math.max(current,start+extension*smoothUnit((extension-8)/16)) : current;
}

// A free end returning to a fixed outlet doesn't need the whole paid-out
// length painted in the small space between its neck and the socket. Keep
// the stored budget untouched; this is only the one-fixed-end visual lay.
function returnLayLength(a, b, available) {
    if (!(available > 0) || !a || !b) return available;
    const reach = Math.hypot(b.x-a.x,b.y-a.y);
    if (!Number.isFinite(reach) || reach >= available) return available;
    return Math.min(available, reach + Math.max(3, reach * .25));
}

function visibleLeadLength(a,b,available,oneSeat,bothVisible,scale) {
    if (!bothVisible || !(available > 0) || !a || !b) return available;
    if (oneSeat) return returnLayLength(a,b,available);
    // Close loose necks can still have an S or loop. Keep excess off the
    // display rather than opening a viewport-long bight on pickup/release.
    const span=Math.hypot(b.x-a.x,b.y-a.y);
    return Number.isFinite(span) ? Math.min(available, span*2.2 + 48*scale) : available;
}

// Re-drape the same slack between the unmodified outlets. Preserve both
// initial tangent handles and use a shared tangent at the shifted midpoint.
function drape(route, length, width, height, preferredSide = 0) {
    if (!route || !(length > 0)) return route;
    const dx = route.b.x-route.a.x, dy = route.b.y-route.a.y;
    const span = Math.hypot(dx,dy);
    if (span < .02) return route;
    const nx=-dy/span, ny=dx/span;
    const slack=Math.max(0,length-span);
    const backward=(end,control,sign) => {
        const x=control.x-end.x,y=control.y-end.y,len=Math.hypot(x,y);
        return len>.001 ? smoothUnit((sign*(x*dx+y*dy)/(len*span)-.8)/.2) : 0;
    };
    const reversal=Math.max(backward(route.a,route.c0,-1),backward(route.b,route.c3,1));
    const coaxial=Math.min(
        Math.max(backward(route.a,route.c0,-1),backward(route.a,route.c0,1)),
        Math.max(backward(route.b,route.c3,-1),backward(route.b,route.c3,1)));
    const bow=(route.mid.x-(route.a.x+route.b.x)/2)*nx
        +(route.mid.y-(route.a.y+route.b.y)/2)*ny;
    const sideHint=preferredSide || (Math.abs(bow)>.01 ? Math.sign(bow) : 1);
    // Two coaxial strands otherwise retrace the same pixels as the rear
    // tangent reverses. Spend existing slack on a small lateral turn.
    const turn=reversal*Math.min(22,span*.16,Math.sqrt(slack*span)*.55);
    const shift=(p,by) => ({x:p.x+nx*by,y:p.y+ny*by});
    const withTurn=(r,by) => {
        if (!by) return r;
        // Start turning beside the grip, not midway down a long run.
        // The paired control shifts preserve the derivative at the join.
        const early=.22*coaxial*reversal*smoothUnit(Math.abs(by)/7);
        const first=shift({x:r.c1.x-dx*early,y:r.c1.y-dy*early},by);
        const second=shift({x:r.c2.x+dx*early,y:r.c2.y+dy*early},by);
        return Object.assign({},r,{c1:first,mid:shift(r.mid,by),c2:second,slackSide:sideHint});
    };
    const original=route;
    route=withTurn(route, sideHint*Math.max(0,turn-bow*sideHint)*(preferredSide ? 1 : reversal));
    const measured = routeLength(route);
    if (Math.abs(measured-length) <= .6) return route;
    if (measured > length) {
        // Near full reach, draw a taut cable rather than allowing its usual
        // end-handle loops to visually add length. Keep the exit directions.
        const mix = (a,b,t) => ({x:a.x+(b.x-a.x)*t,y:a.y+(b.y-a.y)*t});
        const throat = (a,b,reach) => mix(a,b,Math.min(1,reach/Math.max(.001,Math.hypot(b.x-a.x,b.y-a.y))));
        const near = reach => withTurn({
            a:route.a,c0:throat(route.a,route.c0,reach),c1:mix(route.a,route.b,1/3),
            mid:mix(route.a,route.b,.5),c2:mix(route.a,route.b,2/3),
            c3:throat(route.b,route.c3,reach),b:route.b},sideHint*turn);
        const minimum=.55;
        // Spend available slack on a short local departure before the rest
        // curves. Keep the old tiny throat only when the span is truly taut.
        const allowance=Math.max(0,length-span);
        const reach=Math.min(5.25,minimum+allowance*2.6);
        let tight=near(reach);
        if (routeLength(tight) > length) {
            let lo=minimum, hi=reach;
            tight=near(lo);
            if (routeLength(tight)>=length) {
                // At exact reach even the shallow side trip is unavailable.
                // Preserve a continuous tangent, fitting the excursion to budget.
                const line = {a:route.a,c0:throat(original.a,original.c0,lo),c1:mix(route.a,route.b,1/3),
                    mid:mix(route.a,route.b,.5),c2:mix(route.a,route.b,2/3),
                    c3:throat(original.b,original.c3,lo),b:route.b};
                if (routeLength(line)>=length) return line;
                let l=0,h=turn;
                for (let i=0;i<7;i++) {
                    const m=(l+h)/2, candidate=withTurn(line,sideHint*m);
                    if (routeLength(candidate)>length) h=m; else l=m;
                }
                return withTurn(line,sideHint*l);
            }
            for (let j=0;j<4;j++) {
                const m=(lo+hi)/2, candidate=near(m);
                if (routeLength(candidate)>length) hi=m;
                else {lo=m; tight=candidate;}
            }
        }
        const at = fraction => {
            const pose = {};
            for (const key of Object.keys(tight))
                pose[key] = key === "slackSide" ? sideHint : mix(tight[key],route[key],fraction);
            return pose;
        };
        let lo=0, hi=1;
        for (let step=0; step<10; step++) {
            const middle=(lo+hi)/2;
            if (routeLength(at(middle))<length) lo=middle; else hi=middle;
        }
        return at(hi);
    }
    let x = -dy/span, y = dx/span;
    const naturallyLeft = y < -.18 || (Math.abs(y) <= .18
        && ((route.mid.x < width/2) !== (x > 0)));
    // A continuous physical lay should not change sides as the chord crosses
    // the gravity heuristic. Existing callers can still request a fresh lay.
    let side = route.slackSide || preferredSide || (naturallyLeft ? -1 : 1);
    x *= side;
    y *= side;
    const room = v => {
        const rx = Math.abs(x)<.001 ? Infinity : ((x*v>0 ? width-4 : 4)-route.mid.x)/(x*v);
        const ry = Math.abs(y)<.001 ? Infinity : ((y*v>0 ? height-4 : 4)-route.mid.y)/(y*v);
        return Math.max(0,Math.min(rx,ry));
    };
    let high = Math.min(length,room(1));
    if (high < (length-span)*.45 && room(-1) > high) {
        high = Math.min(length,room(-1)); x = -x; y = -y; side = -side;
    }
    const at = offset => {
        const shift = p => ({x:p.x+x*offset,y:p.y+y*offset});
        return Object.assign({},route,{c1:shift(route.c1),mid:shift(route.mid),c2:shift(route.c2),slackSide:side});
    };
    if (high <= .01) return route;
    if (routeLength(at(high)) < length) return at(high);
    let low = 0;
    for (let j=0; j<10; j++) {
        const mid = (low+high)/2;
        if(routeLength(at(mid)) < length) low=mid; else high=mid;
    }
    return at(high);
}

function underCase(a, aOut, b, bOut, face) {
    if (!face || face.width < 36 || face.height < 36)
        return solve(a, aOut, b, bOut);
    const dx = b.x - a.x, dy = b.y - a.y;
    if (Math.hypot(dx, dy) < 36) return solve(a, aOut, b, bOut);
    const cx = face.x + face.width / 2, cy = face.y + face.height / 2;
    const along = Math.max(0, Math.min(1, ((cx - a.x) * dx + (cy - a.y) * dy) / (dx * dx + dy * dy)));
    const pad = 18;
    const inset = (v, lo, size) => Math.min(lo + size - pad, Math.max(lo + pad, v));
    const waypoint = {x: inset(a.x + along * dx, face.x, face.width),
        y: inset(a.y + along * dy, face.y, face.height)};
    const axis = {x: dx, y: dy};
    const first = solve(a, aOut, waypoint, {x: -axis.x, y: -axis.y});
    const second = solve(waypoint, axis, b, bOut);
    return first && second ? [first, second] : first ?? second;
}

// An absent panel ends under its actual dock face, not at a fake jack.
// Both closed leads always use the underside. An open peer can meet a
// reachable side lip if it is closer. Keep clear of the molded corners.
// Choose a real vertical face. A dead band spans the face plus eight
// pixels, so a mate alongside it doesn't make the cable flip on each pixel.
function launcherMouth(face, toward, screen, preferred = "") {
    if (!face || !screen || ![face.x, face.y, face.width, face.height, screen.width, screen.height].every(Number.isFinite)
        || face.width < 14 || face.height < 12) return null;
    if (toward && (![toward.x, toward.y].every(Number.isFinite)
        || toward.x < 0 || toward.y < 0 || toward.x >= screen.width || toward.y >= screen.height)) return null;
    const top = face.y, bottom = top + face.height;
    const inset = Math.min(8, face.width / 3);
    const left = Math.max(4, face.x + inset), right = Math.min(screen.width - 5, face.x + face.width - inset);
    if (right < left) return null;
    const topRoom = top - 4, lowerRoom = screen.height - 4 - bottom;
    const minimum = toward ? 12 : 22;
    const side = preferred === "top" || toward?.y < top - 8 ? -1
        : toward?.y > bottom + 8 ? 1 : topRoom > lowerRoom ? -1 : 1;
    const y = edge => edge < 0 ? top + 1 : bottom - 1;
    const room = edge => edge < 0 ? topRoom : lowerRoom;
    const usable = edge => room(edge) >= minimum && y(edge) >= 4 && y(edge) <= screen.height - 5;
    const edge = usable(side) ? side : usable(-side) ? -side : 0;
    const x = Math.max(left, Math.min(right, toward?.x ?? (face.x + face.width / 2)));
    return edge ? {point: {x, y: y(edge)}, outward: {x: 0, y: edge}} : null;
}

// Paint-only contact at an explicitly witnessed host obstruction. The
// provider owns the real case, not the cord. No mate or type is invented.
function coveredHostContact(cover, screen, observed) {
    const face = cover?.face;
    if (!cover?.owner || !screen || cover.screen !== screen || !face || !observed
            || ![face.x,face.y,face.width,face.height,observed.x,observed.y].every(Number.isFinite)
            || face.width < 18 || face.height < 18) return null;
    const margin = Math.max(6, Math.min(18, (cover.corner ?? 0) + 3));
    const mx = Math.min(margin, (face.width - 2) / 2);
    const my = Math.min(margin, (face.height - 2) / 2);
    const x = Math.max(face.x + mx, Math.min(face.x + face.width - mx, observed.x));
    const y = Math.max(face.y + my, Math.min(face.y + face.height - my, observed.y));
    const candidates = {
        right: {point:{x:face.x+face.width-2,y}, axis:{x:1,y:0}},
        left: {point:{x:face.x+2,y}, axis:{x:-1,y:0}},
        bottom: {point:{x,y:face.y+face.height-2}, axis:{x:0,y:1}},
        top: {point:{x,y:face.y+2}, axis:{x:0,y:-1}}
    };
    const safe = entry => entry && entry.point.x > 1 && entry.point.y > 1
        && entry.point.x < screen.width-1 && entry.point.y < screen.height-1
        && entry.point.x+entry.axis.x*9 >= 0 && entry.point.x+entry.axis.x*9 < screen.width
        && entry.point.y+entry.axis.y*9 >= 0 && entry.point.y+entry.axis.y*9 < screen.height;
    const allowed = (cover.edge ? [candidates[cover.edge]] : Object.values(candidates)).filter(safe);
    allowed.sort((a,b) => Math.hypot(a.point.x-observed.x,a.point.y-observed.y)
        - Math.hypot(b.point.x-observed.x,b.point.y-observed.y));
    return allowed.length ? Object.assign({},allowed[0],{face,corner:cover.corner ?? 0}) : null;
}

// A launcher grip is paint and hit geometry for a proven closed contact.
// No caller may use this adapter to create or authorize a real socket.
function closedLauncherContact(face, ownerScreen, screen, proven, toward, shown, holding) {
    if (!screen || ownerScreen !== screen || !proven || !(shown || holding)) return null;
    const mouth = launcherMouth(face, toward, screen);
    return mouth ? Object.assign({}, mouth, {angle: mouth.outward.y < 0 ? 180 : 0}) : null;
}

// Descriptor paint contact for a configured, same-output stock endpoint.
// The owner's physical launcher is enough to draw the rope, never enough
// to create pickup geometry or certify a physical fit.
function ownedLauncherPaint(face, ownerScreen, screen, matePoint, mateFace) {
    if (!screen || ownerScreen !== screen) return null;
    const onScreen = point => point && Number.isFinite(point.x) && Number.isFinite(point.y)
        && point.x >= 0 && point.y >= 0 && point.x < screen.width && point.y < screen.height;
    const mateCenter = mateFace && mateFace.width > 0 && mateFace.height > 0
        ? {x: mateFace.x + mateFace.width / 2, y: mateFace.y + mateFace.height / 2} : null;
    const toward = onScreen(matePoint) ? matePoint : onScreen(mateCenter) ? mateCenter : null;
    const mouth = launcherMouth(face, toward, screen);
    return mouth ? {point: mouth.point, axis: mouth.outward} : null;
}

// mapToItem returns the right point when called, but Qt bindings do not
// observe the transforms traversed inside that C++ call. Observe the mounted
// item's chain first, so a slide/restage can never leave a cached screen lip.
function mountedPoint(item, ancestor, x, y) {
    if (!item || !ancestor) return null;
    let node = item;
    while (node && node !== ancestor) {
        if (![node.x, node.y, node.width, node.height, node.rotation, node.scale,
               node.transformOrigin].every(Number.isFinite)) return null;
        node = node.parent;
    }
    return node === ancestor ? item.mapToItem(ancestor, x, y) : null;
}

// A socket defines the contact and its local outward side. The mounting
// transforms, not a widget-authored angle, determine how a head meets it.
function mountedSocketFrame(socket, local, project) {
    if (!socket || !local || !Number.isFinite(local.x) || !Number.isFinite(local.y))
        return null;
    const point = project(socket, local.x, local.y);
    const direction = socket.contactOutward ?? {x:0, y:socket.contactOutwardY === -1 ? -1 : 1};
    if (!Number.isFinite(direction.x) || !Number.isFinite(direction.y)) return null;
    const throat = project(socket, local.x - direction.x, local.y - direction.y);
    if (!point || !throat) return null;
    const dx = point.x - throat.x;
    const dy = point.y - throat.y;
    if (![point.x, point.y, dx, dy].every(Number.isFinite) || Math.hypot(dx,dy) < .0001)
        return null;
    const raw = Math.atan2(-dx,dy) * 180 / Math.PI;
    const cardinal = Math.round(raw / 90) * 90;
    const angle = Math.abs(raw - cardinal) < .00001 ? cardinal : raw;
    return {point, angle: angle === -180 ? 180 : angle || 0};
}

function routeStartAxis(route) {
    const x = route.c0.x - route.a.x, y = route.c0.y - route.a.y;
    const length = Math.hypot(x, y) || 1;
    return {x: x / length, y: y / length};
}

// Loose/Pickup visuals and their input islands are one presentation.
// Fixed collars/standalone equipment stay available; held heads can finish.
function cordHeadPresented(cordsVisible, standaloneHardware, holding) {
    return !!(cordsVisible || standaloneHardware || holding);
}

function returnedToLauncher(pointer, contact, distance = 18) {
    return !!pointer && !!contact
        && Math.hypot(pointer.x - contact.point.x, pointer.y - contact.point.y) <= distance;
}

function launcherTopMouth(face, screen) {
    return launcherMouth(face, null, screen, "top");
}

function launcherTail(face, screen, fromTop = false) {
    const mouth = launcherMouth(face, null, screen, fromTop ? "top" : "");
    if (!mouth) return null;
    const side = mouth.point.x + 16 < screen.width - 4 ? 1 : -1;
    const tip = {x: Math.max(4, Math.min(screen.width - 5, mouth.point.x + 16 * side)),
        y: mouth.point.y + 20 * mouth.outward.y};
    const route = solve(mouth.point, mouth.outward, tip, {x: -side, y: 0});
    if (route) route.launcherOutward = mouth.outward;
    return route;
}

function launcherRun(aFace, bFace, screen) {
    if (!aFace || !bFace) return null;
    const center = face => ({x: face.x + face.width / 2, y: face.y + face.height / 2});
    const a = launcherMouth(aFace, center(bFace), screen);
    const b = launcherMouth(bFace, center(aFace), screen);
    if (!a || !b || Math.hypot(a.point.x - b.point.x, a.point.y - b.point.y) < 18) return null;
    return solve(a.point, a.outward, b.point, b.outward);
}

function bounds(route, padding) {
    if (!route) return {x: 0, y: 0, width: 0, height: 0};
    const points = [];
    for (const part of Array.isArray(route) ? route : [route])
        points.push(part.a, part.c0, part.c1, part.mid, part.c2, part.c3, part.b);
    const xs = points.map(p => p.x), ys = points.map(p => p.y);
    const x = Math.floor(Math.min(...xs) - padding);
    const y = Math.floor(Math.min(...ys) - padding);
    return {x, y, width: Math.ceil(Math.max(...xs) + padding) - x,
        height: Math.ceil(Math.max(...ys) + padding) - y};
}

function svg(route, originX = 0, originY = 0) {
    if (!route) return "";
    const pair = p => (p.x - originX) + " " + (p.y - originY);
    const parts = Array.isArray(route) ? route : [route];
    return "M " + pair(parts[0].a) + parts.map(part => " C " + pair(part.c0)
        + " " + pair(part.c1) + " " + pair(part.mid) + " C " + pair(part.c2)
        + " " + pair(part.c3) + " " + pair(part.b)).join("");
}

// Stable distance along the actual two-cubic cord, starting at its home head.
// Dense or tucked runs may choose not to expose the switch at all.
function inlineMount(route, fromStart = 44, minLength = 40, endClearance = 24, admit = null) {
    if (!route) return null;
    const halves = [];
    for (const r of Array.isArray(route) ? route : [route])
        halves.push([r.a, r.c0, r.c1, r.mid], [r.mid, r.c2, r.c3, r.b]);
    const sample = (p, t) => {
        const s = 1 - t;
        const blend = k => s*s*s*p[0][k] + 3*s*s*t*p[1][k]
            + 3*s*t*t*p[2][k] + t*t*t*p[3][k];
        return {x: blend("x"), y: blend("y")};
    };
    const segments = [];
    let length = 0;
    for (const half of halves) {
        let a = half[0];
        for (let i = 1; i <= 24; i++) {
            const b = sample(half, i / 24);
            const span = Math.hypot(b.x - a.x, b.y - a.y);
            if (span > .001) segments.push({a, b, span, at: length});
            length += span;
            a = b;
        }
    }
    if (length < minLength) return null;
    const safe = Math.min(endClearance,length/2);
    const target = Math.max(safe,Math.min(fromStart,length-safe));
    function at(distance) {
        const hit = segments.find(s => s.at + s.span >= distance);
        if (!hit) return null;
        const t = (distance - hit.at) / hit.span;
        const dx = hit.b.x - hit.a.x, dy = hit.b.y - hit.a.y;
        const angle=Math.atan2(dy,dx)*180/Math.PI;
        return {x:hit.a.x+t*dx,y:hit.a.y+t*dy,angle,length};
    }
    if (!admit) return at(target);
    const seeds=[target];
    for(let delta=4;delta<length && delta<=160;delta+=4) {
        if (target+delta<=length-safe) seeds.push(target+delta);
        if (target-delta>=safe) seeds.push(target-delta);
    }
    seeds.push(safe,length-safe);
    for(const distance of seeds) {
        const candidate=at(distance);
        if (candidate && admit(candidate)) return candidate;
    }
    return null;
}

// One hardware size for drawing, pickup and the cable's minimum berth.
var inlineWidth = 40;
var inlineHeight = 17;
var inlineBerthLength = 54;
function inlineBox(point) {
    if (!point) return {x:0,y:0,width:0,height:0};
    const r=(point.angle%180)*Math.PI/180;
    const width=Math.abs(inlineWidth*Math.cos(r))+Math.abs(inlineHeight*Math.sin(r));
    const height=Math.abs(inlineWidth*Math.sin(r))+Math.abs(inlineHeight*Math.cos(r));
    return {x:point.x-width/2,y:point.y-height/2,width,height};
}
function inlineBerthMount(route,width,height,heads,cover,fromStart = 44) {
    const overlaps=(a,b)=>b?.width>0 && b.height>0
        && a.x<b.x+b.width+2 && a.x+a.width+2>b.x
        && a.y<b.y+b.height+2 && a.y+a.height+2>b.y;
    return inlineMount(route,fromStart,inlineBerthLength-1,24,point=>{
        const b=inlineBox(point);
        return b.x>=1 && b.y>=1 && b.x+b.width<=width-1 && b.y+b.height<=height-1
            && !overlaps(b,cover) && !heads.some(head=>overlaps(b,head));
    });
}

function inlineHeadBox(frame) {
    if (!frame) return {x:0,y:0,width:0,height:0};
    const w=frame.span/2, axis=frame.axis, tail={
        x:frame.front.x+axis.x*frame.length,y:frame.front.y+axis.y*frame.length};
    const dx=Math.abs(axis.y*w),dy=Math.abs(axis.x*w);
    const x=Math.min(frame.front.x,tail.x)-dx,y=Math.min(frame.front.y,tail.y)-dy;
    return {x,y,width:Math.abs(tail.x-frame.front.x)+2*dx,
        height:Math.abs(tail.y-frame.front.y)+2*dy};
}

function coincidentInlineBerth(aEnd,bEnd,width,height,heads,cover) {
    const a=aEnd?.point,b=bEnd?.point;
    if (!a || !b || Math.hypot(a.x-b.x,a.y-b.y)>=.02) return null;
    const local=(p,axis,d)=>({x:p.x+axis.x*d,y:p.y+axis.y*d});
    const reach=[{x:aEnd.axis.x+bEnd.axis.x,y:aEnd.axis.y+bEnd.axis.y},
        {x:0,y:1},{x:0,y:-1},{x:1,y:0},{x:-1,y:0}];
    for(const d of [34,48,64]) for(const axis of reach) {
        const length=Math.hypot(axis.x,axis.y);
        if (length<.01) continue;
        const along={x:axis.x/length,y:axis.y/length},
            across={x:-along.y,y:along.x}, mid=local(a,along,d);
        const candidate={a,b,mid,c0:local(a,aEnd.axis,8),c3:local(b,bEnd.axis,8),
            c1:local(mid,across,-23),c2:local(mid,across,23)};
        if (inlineBerthMount(candidate,width,height,heads,cover)) return candidate;
    }
    return null;
}

// Do not move either plug to make room. If the actual drape cannot hold
// the barrel, spend only the necessary extra wire in an outward bend.
function reserveInlineBerth(route,width,height,heads,cover) {
    if (!route || inlineBerthMount(route,width,height,heads,cover))
        return route;
    const parts=Array.isArray(route) ? route : [route], index=Math.floor(parts.length/2);
    const first=parts[0],last=parts[parts.length-1],middle=parts[index];
    if (!first || !last || !middle) return route;
    const dx=last.b.x-first.a.x,dy=last.b.y-first.a.y,span=Math.hypot(dx,dy);
    if (span<.02) return route;
    const ax=dx/span,ay=dy/span,nx=-ay,ny=ax;
    const tx=(first.c0.x-first.a.x+last.c3.x-last.b.x)*nx
        +(first.c0.y-first.a.y+last.c3.y-last.b.y)*ny;
    const natural=(middle.mid.x-(first.a.x+last.b.x)/2)*nx
        +(middle.mid.y-(first.a.y+last.b.y)/2)*ny;
    const preferred=route.slackSide || Math.sign(Math.abs(natural)>.1 ? natural : tx) || 1;
    const center={x:(first.a.x+last.b.x)/2,y:(first.a.y+last.b.y)/2};
    const spanHandle=Math.max(15,Math.min(30,span*.4));
    for (const excursion of [24,34,46,62,80,102]) for (const side of [preferred,-preferred]) {
        const maxx=center.x+nx*side*excursion,maxy=center.y+ny*side*excursion;
        if(maxx<8 || maxy<8 || maxx>width-8 || maxy>height-8) continue;
        const updated=Object.assign({},middle,{
            mid:{x:maxx,y:maxy},
            c1:{x:maxx-ax*spanHandle,y:maxy-ay*spanHandle},
            c2:{x:maxx+ax*spanHandle,y:maxy+ay*spanHandle},
            slackSide:side
        });
        // Reserve the barrel under the middle curve; neither rounded
        // connector throat nor either contact may be reshaped to fit it.
        const candidate=Array.isArray(route) ? parts.slice() : updated;
        if (Array.isArray(candidate)) {
            candidate[index]=updated;
            candidate.slackSide=side;
        }
        if(inlineBerthMount(candidate,width,height,heads,cover)) return candidate;
    }
    return route;
}

// A short visual marker for a remote end with no verified coordinate.
// Never a socket, claim, or hit target.
function unknownEnd(known, width, height, left = 0, top = 0) {
    if (!known || !Number.isFinite(known.x) || !Number.isFinite(known.y)
            || !(width > 0 && height > 0)) return null;
    const right = left + width, bottom = top + height;
    if (known.x < left || known.y < top || known.x >= right || known.y >= bottom) return null;
    const dx = known.x + 22 < right ? 14 : -14;
    const dy = known.y + 30 < bottom ? 24 : -24;
    const point = {x: known.x + dx, y: known.y + dy};
    return point.x >= left && point.y >= top && point.x < right && point.y < bottom
        ? {point, axis: {x: 0, y: dy > 0 ? -1 : 1}} : null;
}


// Paint split only: same Bezier locus and tangent on both sides. Work on
// the two cubics already solved for point-to-point length; no new solver.
function routeEndpoint(route, last) {
    if (!route) return null;
    const part = Array.isArray(route) ? route[last ? route.length-1 : 0] : route;
    return last ? part?.b : part?.a;
}

// The path may have been solved from an older compositor sample. Weld
// only its visible ends; translate each endpoint's adjacent handle by
// the same delta so the wire still leaves the sleeve along its axis.
function weldMovingEnds(route, first, last, firstAxis, lastAxis) {
    const a = routeEndpoint(route, false), b = routeEndpoint(route, true);
    if (!a || !b) return route;
    const da = first ? {x:first.x-a.x,y:first.y-a.y} : {x:0,y:0};
    const db = last ? {x:last.x-b.x,y:last.y-b.y} : {x:0,y:0};
    if (!(da.x || da.y || db.x || db.y || firstAxis || lastAxis)) return route;
    const parts = Array.isArray(route) ? route : [route];
    const at = (p,t) => ({x:p.x + da.x + (db.x-da.x)*t,
                          y:p.y + da.y + (db.y-da.y)*t});
    const changed = parts.map((p,i) => {
        const l=i/parts.length, r=(i+1)/parts.length, m=(l+r)/2;
        return Object.assign({},p,{a:at(p.a,l),c0:at(p.c0,l),c1:at(p.c1,m),mid:at(p.mid,m),
            c2:at(p.c2,m),c3:at(p.c3,r),b:at(p.b,r)});
    });
    function reorient(part, end, control, axis) {
        const joint=part[end], current=part[control];
        const unit=Math.hypot(axis?.x ?? 0,axis?.y ?? 0);
        if (!(unit>.001)) return;
        const reach=Math.max(.55,Math.hypot(current.x-joint.x,current.y-joint.y));
        part[control]={x:joint.x+axis.x*reach/unit,y:joint.y+axis.y*reach/unit};
    }
    reorient(changed[0],"a","c0",firstAxis);
    reorient(changed[changed.length-1],"b","c3",lastAxis);
    return Array.isArray(route) ? changed : changed[0];
}

function cutNativeWeld(route, distance, fromEnd = false) {
    if (!route || !(distance > 0)) return null;
    if (Array.isArray(route)) {
        const i = fromEnd ? route.length-1 : 0;
        const split = cutNativeWeld(route[i], distance, fromEnd);
        if (!split) return null;
        const rest = route.slice();
        rest[i] = split.rest;
        return {local:split.local, rest};
    }
    const lerp = (p,q,t) => ({x:p.x+(q.x-p.x)*t,y:p.y+(q.y-p.y)*t});
    const cut = (p,t) => {
        const i=lerp(p[0],p[1],t), j=lerp(p[1],p[2],t), k=lerp(p[2],p[3],t);
        const u=lerp(i,j,t), v=lerp(j,k,t), m=lerp(u,v,t);
        return [[p[0],i,u,m],[m,v,k,p[3]]];
    };
    const join = (p,q) => ({a:p[0],c0:p[1],c1:p[2],mid:p[3],c2:q[1],c3:q[2],b:q[3]});
    const first=[route.a,route.c0,route.c1,route.mid], second=[route.mid,route.c2,route.c3,route.b];
    const near=fromEnd ? second.slice().reverse() : first;
    let end=near[0], walked=0, fraction=0;
    for (let i=1;i<=16;++i) {
        const point=cut(near,i/16)[0][3], step=Math.hypot(point.x-end.x,point.y-end.y);
        if (walked+step>=distance) {
            fraction=(i-1+(distance-walked)/Math.max(step,.001))/16;
            break;
        }
        end=point; walked+=step;
    }
    if (!(fraction>0 && fraction<.98)) return null;
    const [trimmed, remainder]=cut(near,fraction);
    const half=cut(fromEnd ? trimmed.reverse() : trimmed,.5);
    return {local:join(half[0],half[1]),
        rest:fromEnd ? join(first,remainder.reverse()) : join(remainder,second)};
}

// Let one right-angle outlet sweep into an already-aligned outlet, without
// adding cord, rotating a plug, or crossing to the other side of the lay.
function spreadElbow(route,length,width,height) {
    if (!route || !(length>0)) return route;
    const a=route.a,b=route.b,dx=b.x-a.x,dy=b.y-a.y,span=Math.hypot(dx,dy);
    const slack=length-span;
    if (span<24 || slack<1 || slack>span*1.12) return route;
    const heading=(p,q)=>{const x=q.x-p.x,y=q.y-p.y,d=Math.max(.001,Math.hypot(x,y));
        return {x:x/d,y:y/d};};
    const u=heading(a,route.c0),v=heading(b,route.c3);
    const outwardA=(u.x*dx+u.y*dy)/span,outwardB=-(v.x*dx+v.y*dy)/span;
    const normalA=(-u.x*dy+u.y*dx)/span,normalB=(-v.x*dy+v.y*dx)/span;
    const profile=(across,along)=>smoothUnit((.46-Math.abs(across))/.36)*smoothUnit((along-.7)/.29);
    const first=profile(outwardA,outwardB),second=profile(outwardB,outwardA);
    const centered=(-dy*(route.mid.x-(a.x+b.x)/2)+dx*(route.mid.y-(a.y+b.y)/2))/span;
    const weight=smoothUnit((slack-1)/5)*smoothUnit((span*1.12-slack)/Math.max(6,span*.25))
        *(first*smoothUnit(centered*normalA/5)+second*smoothUnit(centered*normalB/5));
    if (weight<.01) return route;
    const mix=(a,b,t)=>({x:a.x+(b.x-a.x)*t,y:a.y+(b.y-a.y)*t});
    const scaleA=.10+.9*(1-Math.abs(outwardA)),scaleB=.10+.9*(1-Math.abs(outwardB));
    const at=reach=>{
        const h0={x:a.x+u.x*reach*scaleA,y:a.y+u.y*reach*scaleA};
        const h1={x:b.x+v.x*reach*scaleB,y:b.y+v.y*reach*scaleB};
        const q=mix(a,h0,.5),r=mix(h0,h1,.5),s=mix(h1,b,.5);
        const p=mix(q,r,.5),o=mix(r,s,.5);
        return Object.assign({},route,{c0:mix(route.c0,q,weight),c1:mix(route.c1,p,weight),
            mid:mix(route.mid,mix(p,o,.5),weight),c2:mix(route.c2,o,weight),c3:mix(route.c3,s,weight)});
    };
    let lo=0,hi=Math.min(span*1.1,slack*8+40);
    const cap=at(hi), base=at(lo);
    if (routeLength(cap)<length) return drape(cap,length,width,height,route.slackSide || Math.sign(centered));
    if (routeLength(base)>length) return base;
    for(let j=0;j<9;j++){
        const m=(lo+hi)/2;
        if(routeLength(at(m))<length)lo=m;else hi=m;
    }
    return at((lo+hi)/2);
}

function softenMiddleJoin(r,L){if(!r||!L)return r;const {a,b,c0,c3,mid}=r;const dx=b.x-a.x,dy=b.y-a.y,s=Math.hypot(dx,dy),U={x:dx/s,y:dy/s};if(s<16)return r;
const x=c3.x-c0.x,y=c3.y-c0.y,D=Math.hypot(x,y),along=(x*U.x+y*U.y)/Math.max(.001,D),w=smoothUnit((along-.2)/.5)*smoothUnit((L-s-1)/6)*smoothUnit((s-48)/18);
if(w<.001)return r;const hx=mid.x-r.c1.x,hy=mid.y-r.c1.y,h=Math.hypot(hx,hy);if(h<.01)return r;
const V={x:hx+(h*x/D-hx)*w,y:hy+(h*y/D-hy)*w};const l=Math.hypot(V.x,V.y),tx=V.x*h/l,ty=V.y*h/l;
const at=(k,d)=>{const cx=mid.x-U.y*d,cy=mid.y+U.x*d;return Object.assign({},r,{mid:{x:cx,y:cy},c1:{x:cx-hx-(tx-hx)*k,y:cy-hy-(ty-hy)*k},c2:{x:cx+hx+(tx-hx)*k,y:cy+hy+(ty-hy)*k}});};
let k=1,target=routeLength(r);const off=(mid.x-(a.x+b.x)/2)*(-U.y)+(mid.y-(a.y+b.y)/2)*U.x,side=Math.sign(off)||r.slackSide||1;
let radius=Math.min(Math.abs(off)*.45+2,Math.max(3,Math.sqrt(Math.max(0,L-s))*2)),lo=-radius,hi=radius;
const residual=(k,t)=>routeLength(at(k,t*side))-target;
const feasible=k=>residual(k,lo)<=0&&residual(k,hi)>=0;
if(!feasible(k)){let n=0,m=1;for(let i=0;i<8;i++){const p=(n+m)/2;if(feasible(p))n=p;else m=p;}k=n;}
if(k<.01)return r;for(let i=0;i<10;i++){const p=(lo+hi)/2;if(residual(k,p)<0)lo=p;else hi=p;}
let out=at(k,(lo+hi)*.5*side),before=middleCurvaturePeak(r),after=middleCurvaturePeak(out);
const score=smoothUnit((1.003-after/Math.max(.00001,before))/.045);
if(score<.001)return r;
if(score>.999)return out;
k*=score;lo=-radius;hi=radius;
for(let i=0;i<10;i++){const p=(lo+hi)/2;if(residual(k,p)<0)lo=p;else hi=p;}
return at(k,(lo+hi)*.5*side);}

function middleCurvaturePeak(curve, from=.4, samples=10) {
 const atom=(a,b,c,d,t)=>{
    const q=1-t,vx=3*(q*q*(b.x-a.x)+2*q*t*(c.x-b.x)+t*t*(d.x-c.x)),
          vy=3*(q*q*(b.y-a.y)+2*q*t*(c.y-b.y)+t*t*(d.y-c.y)),
          ax=6*(q*(c.x-2*b.x+a.x)+t*(d.x-2*c.x+b.x)),
          ay=6*(q*(c.y-2*b.y+a.y)+t*(d.y-2*c.y+b.y));
    return Math.abs(vx*ay-vy*ax)/Math.max(.001,Math.hypot(vx,vy)**3);
 }
 let max=0;for(let i=0;i<=samples;i++){const t=from+(1-from)*i/samples;max=Math.max(max,
 atom(curve.a,curve.c0,curve.c1,curve.mid,t),atom(curve.mid,curve.c2,curve.c3,curve.b,1-t));}
 return max;
}

// C1 continuity alone still allows an almost pointed crest when a fixed
// loose length is stored in a tall drape. Round only that crest: lengthen
// both shared tangent handles and repay the added arc by adjusting the
// same bow, never the plug throats or the side on which the cord hangs.
function roundMiddleCrest(route, width, height, expanded = true) {
    if (!route || Array.isArray(route)) return route;
    const {a,b,mid,c1} = route;
    const dx=b.x-a.x, dy=b.y-a.y, span=Math.hypot(dx,dy);
    if (span < 10) return route;
    const tx=mid.x-c1.x, ty=mid.y-c1.y, oldHandle=Math.hypot(tx,ty);
    if (oldHandle < .01) return route;
    const nx=-dy/span, ny=dx/span;
    const bow=(mid.x-(a.x+b.x)/2)*nx+(mid.y-(a.y+b.y)/2)*ny;
    const depth=Math.abs(bow), side=Math.sign(bow);
    const weight=smoothUnit((depth/oldHandle-.9)/1.1)*smoothUnit((span-10)/16);
    // A long retained cable between nearby heads needs room to round a
    // U-turn. A chord-only cap makes the middle nearly pointed when the
    // heads are close, irrespective of their true rear tangents. Expand
    // symmetrically only as there is demonstrable depth to spend.
    const deepLay=smoothUnit((depth/span-.48)/1.2);
    const spreadRoom=expanded ? Math.sqrt(depth*span)*.54*deepLay : 0;
    const slackRoom=Math.max(0,spreadRoom-.06);
    const original=slackRoom>0 ? roundMiddleCrest(route,width,height,false) : route;
    const added=Math.min(span*.20+slackRoom,
        Math.max(0,span*.36+slackRoom-oldHandle),depth*.46)*weight;
    if (added < .06) return original;
    const target=routeLength(route);
    const x=nx*side, y=ny*side;
    const depthRoom=(u,v,size) => Math.abs(v)<.001 ? Infinity : ((v>0 ? size-4 : 4)-u)/v;
    const ceiling=Math.max(0,Math.min(depthRoom(mid.x,x,width),depthRoom(mid.y,y,height),depth*.32+2));
    const floor=-depth*.43;
    const at=(extra,offset)=>{
        const m={x:mid.x+x*offset,y:mid.y+y*offset}, h=1+extra/oldHandle;
        return Object.assign({}, route, {mid:m,
            c1:{x:m.x-tx*h,y:m.y-ty*h}, c2:{x:m.x+tx*h,y:m.y+ty*h}});
    };
    function fit(extra) {
        let left=floor, right=ceiling;
        if (routeLength(at(extra,left))>target || routeLength(at(extra,right))<target) return null;
        for (let j=0;j<10;j++) {
            const m=(left+right)/2;
            if (routeLength(at(extra,m))<target) left=m; else right=m;
        }
        return at(extra,(left+right)/2);
    }
    let extra=added, candidate=fit(extra);
    if (!candidate) { extra *= .5; candidate=fit(extra); }
    if (!candidate) return original;
    const before=middleCurvaturePeak(route,.55,24);
    if (before < .001) return original;
    const after=middleCurvaturePeak(candidate,.55,24);
    const improvement=smoothUnit((1-after/before)/.14);
    if (improvement < .01) return original;
    if (improvement < .99) { extra*=improvement; candidate=fit(extra); }
    if (!candidate || middleCurvaturePeak(candidate,.55,24) > before) return original;
    if (!expanded || !slackRoom) return candidate;
    // Check the shoulders of the widened bend as well as the center. If
    // it only moves the sharper spot, keep the previously valid lay.
    const priorPeak=middleCurvaturePeak(original,.4,28);
    const priorCore=middleCurvaturePeak(original,.45,24);
    const gain=smoothUnit((1-Math.max(
        middleCurvaturePeak(candidate,.4,28)/Math.max(.001,priorPeak),
        middleCurvaturePeak(candidate,.45,24)/Math.max(.001,priorCore)))/.12);
    if (gain <= .001) return original;
    if (gain >= .999) return candidate;
    const oldExtra=Math.hypot(original.mid.x-original.c1.x,original.mid.y-original.c1.y)-oldHandle;
    const scaled=fit(oldExtra+(extra-oldExtra)*gain);
    return scaled && middleCurvaturePeak(scaled,.4,28)<=priorPeak
        && middleCurvaturePeak(scaled,.45,24)<=priorCore ? scaled : original;
}
// The slack may turn in both directions between the grip throats. Tilt the
// shared middle tangent, then repay that sideways travel from the existing
// bow. Never move the four endpoint/tangent witnesses or mint extra length.
function layMiddleInflection(route,length,width,height) {
    if (!route || Array.isArray(route) || !(length>0)) return route;
    const {a,b,mid,c1,c2}=route;
    const dx=b.x-a.x,dy=b.y-a.y,span=Math.hypot(dx,dy),slack=length-span;
    if (span<42 || slack<4 || slack>span*.95) return route;
    const nx=-dy/span,ny=dx/span,cx=(a.x+b.x)/2,cy=(a.y+b.y)/2;
    const bow=(mid.x-cx)*nx+(mid.y-cy)*ny;
    const tangent=Math.hypot(mid.x-c1.x,mid.y-c1.y);
    if (tangent<3 || Math.abs(bow)<2) return route;
    const sign=route.slackSide || Math.sign(bow);
    const exitA=(route.c0.x-a.x)*nx+(route.c0.y-a.y)*ny;
    const exitB=(route.c3.x-b.x)*nx+(route.c3.y-b.y)*ny;
    const heading=Math.tanh((exitB-exitA)/Math.max(3,span*.035));
    const weight=smoothUnit((slack-4)/9)*smoothUnit((span-42)/33)
        *smoothUnit((span*.95-slack)/Math.max(7,span*.28));
    const shearSign=sign*(1-heading*sign*.25);
    const shift=(p,by)=>({x:p.x+nx*by,y:p.y+ny*by});
    const ok=p=>p.x>=2 && p.x<=width-2 && p.y>=2 && p.y<=height-2;
    const target=routeLength(route);
    const originalPeak=middleCurvaturePeak(route,.12,16);
    const build=(depth,amount)=>Object.assign({},route,{
        mid:shift(mid,depth),c1:shift(c1,depth-amount),c2:shift(c2,depth+amount)
    });
    const peakLimit=Math.max(.20,originalPeak*1.12);
    // Find an S centred on the chord first, then fade to it as slack
    // becomes available. Its two halves can pass to opposite sides.
    let n=0,m=Math.min(span*.75,Math.sqrt(slack*span)*1.65);
    if(routeLength(build(-bow,m*shearSign))<target) return route;
    for(let i=0;i<14;i++){
        const mid=(n+m)/2;
        if(routeLength(build(-bow,mid*shearSign))<target) n=mid; else m=mid;
    }
    const shear=n*shearSign*weight;
    if (Math.abs(shear)<.6) return route;
    for(const fraction of [1,.72,.48,.25]) {
        const amount=Math.max(-22,Math.min(22,shear*fraction));
        // Restrict the search to the original side of the cable. A drop in
        // bow must not pop the whole cable to the other side of either head.
        let lo=-Math.sign(bow)*Math.min(Math.abs(bow),9),hi=Math.sign(bow)*Math.min(Math.abs(bow)*.28,4);
        if(lo>hi) [lo,hi]=[hi,lo];
        const start=lo,end=hi,measure=d=>routeLength(build(d,amount));
        for(let i=0;i<9;i++){
            const q=lo+(hi-lo)/3,r=hi-(hi-lo)/3;
            if(measure(q)<measure(r)) hi=r; else lo=q;
        }
        const low=(lo+hi)/2;
        if(measure(low)>target+.06) continue;
        lo=low; hi=bow>0 ? end : start;
        if(measure(hi)<target) continue;
        for(let i=0;i<13;i++){
            const probe=(lo+hi)/2;
            if(measure(probe)<target) lo=probe; else hi=probe;
        }
        const candidate=build((lo+hi)/2,amount);
        if(ok(candidate.mid) && ok(candidate.c1) && ok(candidate.c2)
                && middleCurvaturePeak(candidate,.12,16)<=peakLimit) return candidate;
    }
    return route;
}


// Let opposing lateral exits spend slack in separate bends instead of
// pinning both halves to one global bow. The weight is continuous in
// orientation, scale and reach; ordinary same-side hangs and tight returns
// retain their existing lay. This is geometric relaxation, not simulated
// material or an endpoint/stock change.
function relaxOpposedLay(route, aEnd, bEnd, width, height) {
    if (!route || Array.isArray(route)) return route;
    const {a,b,mid,c1,c2}=route;
    const dx=b.x-a.x,dy=b.y-a.y,span=Math.hypot(dx,dy);
    if (span<42) return route;
    const nx=-dy/span,ny=dx/span;
    const ea=aEnd.axis.x*nx+aEnd.axis.y*ny,eb=bEnd.axis.x*nx+bEnd.axis.y*ny;
    const target=routeLength(route),slack=target-span;
    const reversal=Math.max(0,Math.min(-(aEnd.axis.x*dx+aEnd.axis.y*dy)/span,
        (bEnd.axis.x*dx+bEnd.axis.y*dy)/span));
    const weight=(1-smoothUnit((reversal-.38)/.20))
        *smoothUnit((Math.min(Math.abs(ea),Math.abs(eb))-.50)/.35)
        *smoothUnit((-ea*eb-.06)/.36)*smoothUnit((span-42)/36)
        *smoothUnit((slack-4)/10);
    if (weight<.01) return route;
    const shift=(p,n)=>({x:p.x+nx*n,y:p.y+ny*n});
    const bow=(mid.x-(a.x+b.x)/2)*nx+(mid.y-(a.y+b.y)/2)*ny;
    const shear=(c2.x-mid.x)*nx+(c2.y-mid.y)*ny;
    const sign=Math.sign(ea);
    const at=(depth,amount)=>Object.assign({},route,{
        mid:shift(mid,depth),c1:shift(c1,depth-amount),c2:shift(c2,depth+amount)
    });
    const inside=p=>p.x>=2 && p.x<=width-2 && p.y>=2 && p.y<=height-2;
    const basePeak=middleCurvaturePeak(route,.12,16);
    // Find a feasible depth/turn pair with the existing length measure.
    // Reduce the local relaxation near a screen edge rather than clipping
    // controls or borrowing extra material. The exact throat handles stay.
    for(const gain of [1,.72,.48,.25]) {
        const depth=-bow;
        let low=0,high=Math.min(span*1.5,Math.sqrt(slack*span)*2.4);
        const build=n=>at(depth,-shear-sign*n);
        if(routeLength(build(low))>target || routeLength(build(high))<target) continue;
        for(let i=0;i<15;i++) {
            const n=(low+high)/2;
            if(routeLength(build(n))<target) low=n; else high=n;
        }
        const t=weight*gain, amount=(-shear-sign*(low+high)/2)*t;
        const nominal=depth*t;
        // A mixture of equal-length lays can be shorter. Reclaim the
        // difference as a smooth broad bow, not an instantaneous full turn.
        const side=Math.sign(bow) || route.slackSide || 1;
        const blended=n=>at(nominal+side*n,amount);
        let l=0,h=Math.abs(bow)+Math.sqrt(slack*span);
        if(routeLength(blended(h))<target) continue;
        for(let i=0;i<15;i++) {
            const n=(l+h)/2;
            if(routeLength(blended(n))<target) l=n; else h=n;
        }
        const candidate=blended((l+h)/2);
        if([candidate.mid,candidate.c1,candidate.c2].every(inside)
            && middleCurvaturePeak(candidate,.12,16)<=Math.max(.20,basePeak*1.12)) return candidate;
    }
    return route;
}

// Measure the shoulder through the first half of each end's cubic.
// The plug direction itself is a physical witness; the reach of its
// first control handle is not. A short handle at reversal concentrates
// the first bend in a few pixels even though flexible cable is available.
function shoulderCurvature(route, fromEnd) {
    const [p,q,r,s] = fromEnd ? [route.b,route.c3,route.c2,route.mid]
        : [route.a,route.c0,route.c1,route.mid];
    let peak=0;
    for (let i=0;i<=12;i++) {
        const t=i*.65/12,u=1-t;
        const vx=3*(u*u*(q.x-p.x)+2*u*t*(r.x-q.x)+t*t*(s.x-r.x));
        const vy=3*(u*u*(q.y-p.y)+2*u*t*(r.y-q.y)+t*t*(s.y-r.y));
        const ax=6*(u*(r.x-2*q.x+p.x)+t*(s.x-2*r.x+q.x));
        const ay=6*(u*(r.y-2*q.y+p.y)+t*(s.y-2*r.y+q.y));
        peak=Math.max(peak,Math.abs(vx*ay-vy*ax)/Math.max(.001,Math.hypot(vx,vy)**3));
    }
    return peak;
}

// A backward-facing head needs a real rounded departure before the
// body follows the hand. A single cubic routinely spends its tiny handle
// reversing in place. Use an arc-and-body only during that reversal and
// continuously blend from the ordinary lay at its entrance.
function softenReversedShoulder(base,aEnd,bEnd,width,height) {
    if (!base || Array.isArray(base)) return base;
    const a=aEnd.point,b=bEnd.point,dx=b.x-a.x,dy=b.y-a.y,span=Math.hypot(dx,dy);
    if (span<22) return base;
    const axis={x:dx/span,y:dy/span},dot=(p,q)=>p.x*q.x+p.y*q.y;
    const revA=-dot(aEnd.axis,axis),revB=dot(bEnd.axis,axis);
    const reverse=revB>revA;
    const score=Math.max(revA,revB);
    const length=routeLength(base),slack=length-span;
    const weight=smoothUnit((score-.57)/.28)*smoothUnit((slack-2.3)/3.5)*smoothUnit((span-22)/8);
    if (weight<.03 || shoulderCurvature(base,reverse)<.13) return base;
    const flip=r=>({a:r.b,b:r.a,mid:r.mid,c0:r.c3,c1:r.c2,c2:r.c1,c3:r.c0});
    const r=reverse ? flip(base) : base, src=reverse ? bEnd : aEnd, dst=reverse ? aEnd : bEnd;
    const u=src.axis, v=dst.axis, p=r.a, q=r.b;
    const along={x:(q.x-p.x)/span,y:(q.y-p.y)/span};
    const cross=(a,b)=>a.x*b.y-a.y*b.x;
    const sub=(a,b)=>({x:a.x-b.x,y:a.y-b.y});
    const add=(a,b,k)=>({x:a.x+b.x*k,y:a.y+b.y*k});
    const rot=(v,t)=>({x:v.x*Math.cos(t)-v.y*Math.sin(t),y:v.x*Math.sin(t)+v.y*Math.cos(t)});
    let turn=Math.atan2(cross(u,along),dot(u,along));
    const turnSide=Math.sign(cross(u,sub(r.c1,p))) || Math.sign(turn) || 1;
    if (Math.abs(turn)>2.12 && Math.sign(turn)!==turnSide) turn+=turnSide*2*Math.PI;
    turn*=.86;
    const half=turn*.5, sweep=rot(u,turn), middle=rot(u,half);
    const mix=(a,b,t)=>add(a,sub(b,a),t);
    function candidate(radius) {
        const center=add(p,rot(u,Math.PI/2),radius*Math.sign(turn));
        const tip=t=>add(center,rot(sub(p,center),t),1);
        const mid=tip(half), join=tip(turn), h=4/3*Math.tan(Math.abs(half)/4)*radius;
        const arc={a:p,c0:add(p,u,h),c1:add(mid,middle,-h),mid,c2:add(mid,middle,h),
            c3:add(join,sweep,-h),b:join};
        const bodyLen=Math.hypot(q.x-join.x,q.y-join.y), edge=Math.max(.75,Math.min(bodyLen*.26,slack*.72));
        const h1=add(join,sweep,edge), h2=add(q,v,edge);
        const [left,right]=split([join,h1,h2,q],.5);
        return [arc,pack(left,right)];
    }
    function split(p,t) {
        const a=mix(p[0],p[1],t),b=mix(p[1],p[2],t),c=mix(p[2],p[3],t);
        const d=mix(a,b,t),e=mix(b,c,t),f=mix(d,e,t);
        return [[p[0],a,d,f],[f,e,c,p[3]]];
    }
    function pack(a,b) {return {a:a[0],c0:a[1],c1:a[2],mid:a[3],c2:b[1],c3:b[2],b:b[3]};}
    let lo=.5,hi=Math.min(28,span*.46);
    if (routeLength(candidate(lo))>length+.1) return base;
    for (let i=0;i<12;i++) {
        const m=(lo+hi)/2;
        if (routeLength(candidate(m))>length) hi=m; else lo=m;
    }
    if (lo<1.1 || Math.abs(routeLength(candidate(lo))-length)>.5) return base;
    const exact=candidate(lo);
    const original=split([r.a,r.c0,r.c1,r.mid],.5).concat(split([r.mid,r.c2,r.c3,r.b],.5));
    const prior=[pack(original[0],original[1]),pack(original[2],original[3])];
    const blend=t=>exact.map((part,i)=>{
        const out={};
        for (const k of ["a","c0","c1","mid","c2","c3","b"]) out[k]=mix(prior[i][k],part[k],t);
        return out;
    });
    // Keep tangents shared at the arc/body seam while blending layouts.
    // Without this reconciliation, different Bezier parameter speeds
    // induce exactly another shoulder where the cable connects to itself.
    const reconcile=parts=>{
        const [left,right]=parts,p=left.b;
        const i=sub(p,left.c3),o=sub(right.c0,p);
        const m={x:i.x+o.x,y:i.y+o.y},d=Math.hypot(m.x,m.y);
        const along=d>.001 ? {x:m.x/d,y:m.y/d} : sweep;
        left.c3=add(p,along,-Math.hypot(i.x,i.y));
        right.c0=add(p,along,Math.hypot(o.x,o.y));
        return parts;
    };
    const result=reconcile(blend(weight));
    if (result.some(part=>Object.values(part).some(k=>k.x<2 || k.x>width-2 || k.y<2 || k.y>height-2))
            || Math.abs(routeLength(result)-length)>Math.max(.65,slack*.16)
            || shoulderCurvature(result[0],false)>shoulderCurvature(r,false)*.91
            || shoulderCurvature(result[1],true)>shoulderCurvature(r,true)*1.15+.015)
        return base;
    // Keep the selector's middle piece on the body in either direction.
    // Exact de Casteljau subdivisions do not change its painted curve.
    const body=result[1];
    const first=split([body.a,body.c0,body.c1,body.mid],.5);
    const second=split([body.mid,body.c2,body.c3,body.b],.5);
    const parts=[result[0],pack(...first),pack(...second)];
    const output=reverse ? parts.reverse().map(flip) : parts;
    output.slackSide=base.slackSide;
    return output;
}

// Uniform geometry for an exposed plug, or the last known physical mouth of
// a covered widget. If no material budget exists, use the unmodified base
// route once for the paint sample; never feed decorated length into it.
function sharedLay(aEnd,bEnd,tension,available,width,height,preferredSide=0, roundReturn=false, anchoredEnd=0) {
    const base=solve(aEnd.point,aEnd.axis,bEnd.point,bEnd.axis,
        cordTension(aEnd.point,bEnd.point,tension));
    const length=available>0 ? available : routeLength(base);
    const r=drape(base,length,width,height,preferredSide);
    const spread=spreadElbow(r,length,width,height);
    const rounded=roundMiddleCrest(softenMiddleJoin(spread,length),width,height);
    const infused=layMiddleInflection(rounded,length,width,height);
    const final=relaxOpposedLay(infused,aEnd,bEnd,width,height);
    return roundReturn ? (roundedReturnRoute(final,aEnd,bEnd,length,width,height,preferredSide || 1,anchoredEnd) || final) : final;
}

// One damped follower tick toward the immutable-pickup target. Stored
// velocity is only carried in the direction of current travel. An old
// velocity or a hard leash correction may never throw the free head away.
function towSpringStep(state,target,pull,budget) {
    if (!state || !target || !pull || !Number.isFinite(budget) || !(budget > 0)
            || ![state.x,state.y,state.vx,state.vy,target.x,target.y,pull.x,pull.y].every(Number.isFinite))
        return null;
    const start=restrictReach(pull,state,budget);
    const goal=restrictReach(pull,target,budget);
    const dx=goal.x-start.x,dy=goal.y-start.y,d=Math.hypot(dx,dy);
    if (d<.22) return {x:goal.x,y:goal.y,vx:0,vy:0,done:true,wobble:0};
    const ux=dx/d,uy=dy/d;
    const corrected=Math.hypot(state.x-start.x,state.y-start.y)>.01;
    const carry=corrected ? 0 : Math.max(0,state.vx*ux+state.vy*uy);
    const speed=Math.min(d*.55,d*.24+carry*.42);
    const vx=ux*speed,vy=uy*speed;
    // Both ends of this interpolation are already inside the leash's disk.
    const x=start.x+vx,y=start.y+vy;
    const span=Math.max(1,Math.hypot(pull.x-x,pull.y-y));
    const wobble=Math.max(-6,Math.min(6,(vx*(pull.y-y)-vy*(pull.x-x))/span*.9));
    return {x,y,vx,vy,done:false,wobble};
}

// Rotate the rigid grip around its unchanged cable joint. A smooth sine
// keeps an almost-opposite bearing from switching abruptly across ±180°.
function towardYaw(junction,pull,initialAngle,response,wobble=0) {
    const bearing=Math.atan2(junction.x-pull.x,pull.y-junction.y)*180/Math.PI;
    const turn=48*Math.sin((bearing-initialAngle)*Math.PI/180)*response;
    return ((initialAngle+turn+wobble+540)%360+360)%360-180;
}
// Two real local turns use the existing laid length, not the stored cord
// budget. Blend equal topologies on approach so the neck does not snap from
// a backwards throat to a separate arc shape.
function roundedReturnRoute(base,aEnd,bEnd,L,w,h,side=1,anchoredEnd=0) {
 if (!base || !(L>0)) return null;
 const a=aEnd.point,b=bEnd.point,dx=b.x-a.x,dy=b.y-a.y,span=Math.hypot(dx,dy);
 const axis={x:dx/span,y:dy/span},op={x:-axis.x,y:-axis.y};
 const dot=(p,q)=>p.x*q.x+p.y*q.y,cross=(p,q)=>p.x*q.y-p.y*q.x;
 const reversal=-Math.max(dot(aEnd.axis,axis),dot(bEnd.axis,op));
 const weight=smoothUnit((reversal-.62)/.18)*smoothUnit((span-20)/12)*smoothUnit((L-span-5)/8);
 if(weight<.001)return null;
 const add=(p,q,k)=>({x:p.x+q.x*k,y:p.y+q.y*k});
 const turn=(from,to)=>{
  const t=Math.atan2(cross(from,to),dot(from,to));
  return t*side<0 ? t+side*2*Math.PI : t;
 };
 const aTurn=turn(aEnd.axis,axis),bTurn=turn(bEnd.axis,op);
 const rotate=(u,t)=>({x:u.x*Math.cos(t)-u.y*Math.sin(t),y:u.x*Math.sin(t)+u.y*Math.cos(t)});
 const curve=(a,u,t,r)=>{
   const center=add(a,rotate(u,Math.PI/2),Math.sign(t)*r);
   const step=t/2, p=tau=>add(center,rotate({x:a.x-center.x,y:a.y-center.y},tau),1);
   const mid=p(step),b=p(t),k=Math.abs(4/3*Math.tan(step/4))*r;
   return {a,b,mid,c0:add(a,u,k),c1:add(mid,rotate(u,step),-k),c2:add(mid,rotate(u,step),k),c3:add(b,rotate(u,t),-k)};
 };
 const reverse=r=>({a:r.b,b:r.a,mid:r.mid,c0:r.c3,c1:r.c2,c2:r.c1,c3:r.c0});
 // A rigid plug fixes the exit tangent, not the first bend. Share the
 // available length continuously between shoulders as the free end
 // traverses the fixed outlet's left and right sides.
 const pressure=anchoredEnd>0 ? cross(aEnd.axis,axis)*side
     : anchoredEnd<0 ? cross(bEnd.axis,op)*side : 0;
 const balance=anchoredEnd*(.10+.15*(.5+.5*Math.max(-1,Math.min(1,pressure))));
 const at=r=>{
  const ar=curve(a,aEnd.axis,aTurn,r*(1+balance)),br=curve(b,bEnd.axis,bTurn,r*(1-balance));
  const start=ar.b,end=br.b,mid={x:(start.x+end.x)/2,y:(start.y+end.y)/2};
  const k=Math.hypot(end.x-start.x,end.y-start.y)/6;
  const body={a:start,b:end,mid,c0:add(start,axis,k),c1:add(mid,axis,-k),c2:add(mid,axis,k),c3:add(end,axis,-k)};
  return [ar,body,reverse(br)];
 };
 let lo=0,hi=Math.min(13,(L-span)/Math.max(1,Math.abs(aTurn)+Math.abs(bTurn))*1.7);
 for(let i=0;i<12;i++){const mid=(lo+hi)/2;if(routeLength(at(mid))>L)hi=mid;else lo=mid;}
 if(lo<.7)return null;
 const path=at(lo);path.slackSide=side;
 if(path.some(p=>[p.mid,p.b,p.a,p.c0,p.c1,p.c2,p.c3].some(q=>q.x<2||q.y<2||q.x>w-2||q.y>h-2)))return null;
 if(weight>.999)return path;
 const mix=(p,q,t)=>({x:p.x+(q.x-p.x)*t,y:p.y+(q.y-p.y)*t});
 const split=(p,t)=>{
  const a=mix(p[0],p[1],t),b=mix(p[1],p[2],t),c=mix(p[2],p[3],t);
  const d=mix(a,b,t),e=mix(b,c,t),f=mix(d,e,t);
  return [[p[0],a,d,f],[f,e,c,p[3]]];
 };
 const [al,ar]=split([base.a,base.c0,base.c1,base.mid],.36);
 const [bl,br]=split([base.mid,base.c2,base.c3,base.b],.64);
 const controls=split(al,.5).concat([ar,bl],split(br,.5));
 const blend=path.map((r,i)=>{
  const q=controls[i*2],s=controls[i*2+1];
  return {a:mix(q[0],r.a,weight),c0:mix(q[1],r.c0,weight),c1:mix(q[2],r.c1,weight),
   mid:mix(q[3],r.mid,weight),c2:mix(s[1],r.c2,weight),c3:mix(s[2],r.c3,weight),b:mix(s[3],r.b,weight)};
 });
 blend.slackSide=side;
 return blend;
}
