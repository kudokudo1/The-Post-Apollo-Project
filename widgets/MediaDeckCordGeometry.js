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
// Two solver runs share a tangent at a point within the occluding case.
// Pick a point near the straight run rather than detouring via the case center.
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
function launcherMouth(face, toward, screen, bottomOnly = false) {
    if (!face || !toward || !screen || face.width < 14 || face.height < 12) return null;
    const l = face.x, t = face.y, r = l + face.width, b = t + face.height;
    const ix = Math.min(7, face.width / 3), iy = Math.min(7, face.height / 3);
    const clamp = (n, lo, hi) => Math.max(lo, Math.min(hi, n));
    const candidates = [{point: {x: clamp(toward.x, l + ix, r - ix), y: b - 1}, outward: {x: 0, y: 1}}];
    if (!bottomOnly && toward.x < l)
        candidates.push({point: {x: l + 1, y: clamp(toward.y, t + iy, b - iy)}, outward: {x: -1, y: 0}});
    if (!bottomOnly && toward.x > r)
        candidates.push({point: {x: r - 1, y: clamp(toward.y, t + iy, b - iy)}, outward: {x: 1, y: 0}});
    let best = null, distance = Infinity;
    for (const candidate of candidates) {
        const p = candidate.point;
        if (p.x < 4 || p.x >= screen.width - 4 || p.y < 4 || p.y >= screen.height - 4) continue;
        const d = Math.hypot(toward.x - p.x, toward.y - p.y);
        if (d < distance) { best = candidate; distance = d; }
    }
    return best;
}

// A loose cable peeks out below the launcher, not from an invented jack.
function launcherTopMouth(face, screen) {
    if (!screen || !face || face.width < 14 || face.height < 12) return null;
    const point = {x: face.x + face.width / 2, y: face.y + 1};
    return point.x >= 4 && point.x < screen.width - 4 && point.y >= 24 && point.y < screen.height - 4
        ? {point, outward: {x: 0, y: -1}} : null;
}

function launcherTail(face, screen, fromTop = false) {
    if (fromTop) {
        const lip = launcherTopMouth(face, screen);
        if (!lip) return null;
        const side = lip.point.x + 16 < screen.width - 4 ? 1 : -1;
        return solve(lip.point, lip.outward,
            {x: lip.point.x + 16 * side, y: lip.point.y - 20}, {x: -side, y: 0});
    }
    const mouth = launcherMouth(face, {x: face.x + face.width / 2, y: face.y + face.height}, screen, true);
    if (!screen || !face || face.width < 14 || face.height < 12) return null;
    const x = face.x + face.width / 2, y = face.y + face.height;
    const below = screen.height - y;
    if (mouth && below >= 24) {
        const side = x + 16 < screen.width - 4 ? 1 : -1;
        return solve(mouth.point, mouth.outward, {x: x + 16 * side, y: y + 20}, {x: -side, y: 0});
    }
    // Lowest dock faces may have no room below: use their safe side lip.
    const side = x > screen.width / 2 ? -1 : 1;
    const lip = launcherMouth(face, {x: x + side * (face.width + 24), y: face.y + face.height / 2}, screen);
    if (!lip) return null;
    const tip = {x: lip.point.x + 19 * side, y: Math.max(5, lip.point.y - 8)};
    return tip.x > 4 && tip.x < screen.width - 4
        ? solve(lip.point, lip.outward, tip, {x: -side, y: 0}) : null;
}

function launcherRun(aFace, bFace, screen) {
    if (!aFace || !bFace) return null;
    const a = launcherMouth(aFace, {x: bFace.x + bFace.width / 2, y: bFace.y + bFace.height}, screen, true);
    const b = launcherMouth(bFace, {x: aFace.x + aFace.width / 2, y: aFace.y + aFace.height}, screen, true);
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
function inlineMount(route, fromStart = 32, minLength = 40) {
    if (!route || Array.isArray(route)) return null;
    const halves = [[route.a, route.c0, route.c1, route.mid],
        [route.mid, route.c2, route.c3, route.b]];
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
    const target = Math.min(fromStart, length - 18);
    const hit = segments.find(s => s.at + s.span >= target);
    if (!hit) return null;
    const t = (target - hit.at) / hit.span;
    const dx = hit.b.x - hit.a.x, dy = hit.b.y - hit.a.y;
    return {x: hit.a.x + t * dx, y: hit.a.y + t * dy, angle: Math.atan2(dy, dx) * 180 / Math.PI};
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
