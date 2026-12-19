.pragma library

// Endpoints are painted neck centers and outward unit vectors in one
// coordinate space. A hidden end supplies a case-entry point instead.
function solve(a, aOut, b, bOut) {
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
    const rawBow = (dot(u, normal) + dot(v, normal)) * lift * 0.7 + normal.y * gravity;
    const bound = Math.min(45, distance * 0.32);
    const bow = Math.max(-bound, Math.min(bound, rawBow));
    const mid = offset({x: (a.x + b.x) / 2, y: (a.y + b.y) / 2}, normal, bow);

    // When a connector faces away, honor its tangent without projecting a
    // long loop behind the plug. Both cubic halves share the exact center
    // tangent and handle length, so there's no kink as the cord moves.
    const endHandle = alignment => Math.min(57, distance * (0.245 + 0.085 * alignment));
    const middleHandle = Math.min(63, distance * 0.16);
    const c0 = offset(a, u, endHandle(dot(u, axis)));
    const c1 = offset(mid, axis, -middleHandle);
    const c2 = offset(mid, axis, middleHandle);
    const c3 = offset(b, v, endHandle(-dot(v, axis)));
    return {a, c0, c1, mid, c2, c3, b};
}

// Convex hull of the same curve supplies compact canvas bounds. This keeps
// tight rotated pulls and window-spanning bends from clipping at a fixed box.
function bounds(route, padding) {
    if (!route) return {x: 0, y: 0, width: 0, height: 0};
    const points = [route.a, route.c0, route.c1, route.mid, route.c2, route.c3, route.b];
    const xs = points.map(p => p.x), ys = points.map(p => p.y);
    const x = Math.floor(Math.min(...xs) - padding);
    const y = Math.floor(Math.min(...ys) - padding);
    return {x, y, width: Math.ceil(Math.max(...xs) + padding) - x,
        height: Math.ceil(Math.max(...ys) + padding) - y};
}

function svg(route, originX = 0, originY = 0) {
    if (!route) return "";
    const pair = p => (p.x - originX) + " " + (p.y - originY);
    return "M " + pair(route.a) + " C " + pair(route.c0) + " " + pair(route.c1)
        + " " + pair(route.mid) + " C " + pair(route.c2) + " " + pair(route.c3) + " " + pair(route.b);
}
