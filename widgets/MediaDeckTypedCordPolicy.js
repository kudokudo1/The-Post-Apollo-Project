.pragma library

function point(p) { return p && Number.isFinite(p.x) && Number.isFinite(p.y); }
function admitted(rows, claims, key, kind, head) {
    const found = rows.filter(row => row?.key === key);
    if (!head || found.length !== 1) return null;
    const row = found[0];
    if (!row.visible || row.kind !== kind || !point(row.seat)) return null;
    if (row.accepting === false && claims[key] !== head) return null;
    if (claims[key] && claims[key] !== head) return null;
    if (row.occupant && row.occupant !== head) return null;
    return row;
}
function nearest(rows, claims, p, kind, head, limit = 13) {
    if (!point(p)) return null;
    let result = null, best = limit;
    for (const row of rows) {
        if (row.accepting === false || !admitted(rows, claims, row.key, kind, head)) continue;
        const distance = Math.hypot(row.seat.x - p.x, row.seat.y - p.y);
        if (distance < best || (distance === best && result && row.key < result.key)) {
            result = row;
            best = distance;
        }
    }
    return result;
}
function unseat(claims, head) {
    const next = Object.assign({}, claims);
    for (const key of Object.keys(next)) if (next[key] === head) delete next[key];
    return next;
}
