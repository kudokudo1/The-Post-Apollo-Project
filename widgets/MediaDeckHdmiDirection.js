.pragma library

function known(role) { return role === "in" || role === "out"; }

function opposite(role) { return role === "in" ? "out" : "in"; }

// IN on the cable receives a sending device, OUT feeds an input device.
// Before an explicit direction is set, the first typed seat supplies it.
function firstMode(explicit, a, b, stock) {
    if (known(explicit)) return explicit;
    if (known(a)) return opposite(a);
    if (known(b)) return b;
    return stock ? "out" : "in";
}

function admits(row, other, isFirst, explicit, a, b, stock) {
    if (!row) return false;
    if (fixedConflict(row.role,other?.role)) return false;
    if (!known(row.role) || (!known(explicit) && !known(other?.role))) return true;
    const cableRole = firstMode(explicit,a,b,stock);
    return row.role === (isFirst ? opposite(cableRole) : cableRole);
}

// A physical fit cannot turn a fixed receiver into a sender. Unknown/neutral
// is deliberately not a claim of bidirectional capability.
function fixedConflict(a,b) { return known(a) && known(b) && a === b; }
function rejectsMode(role, first, mode) {
    return known(role) && known(mode) && role !== (first ? opposite(mode) : mode);
}
