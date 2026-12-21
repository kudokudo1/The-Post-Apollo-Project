.pragma library

// Session-only custody in bottom-to-top order. No media is copied and
// there is no playback selection in a stack transaction.
function top(stack) {
    return stack[stack.length - 1] || null;
}
function append(stack, receipt) {
    if (!receipt || !Object.isFrozen(receipt) || !receipt.identity
            || stack.some(disc => disc === receipt || disc.identity === receipt.identity)) return null;
    return Object.freeze(stack.concat([receipt]));
}
function popExact(stack, receipt) {
    return receipt && top(stack) === receipt ? Object.freeze(stack.slice(0, -1)) : null;
}
function replaceTopExact(stack, receipt, filled) {
    const rest = popExact(stack, receipt);
    return rest && filled && filled.identity === receipt.identity ? append(rest, filled) : null;
}
function wavForTop(receipt, saved, verifiedIdentities) {
    return receipt?.kind === "take" && !!receipt.identity
        && /^file:\/\/\/[^?#\u0000-\u001f]+\.wav$/i.test(receipt.ref)
        && saved.includes(receipt.ref) && verifiedIdentities?.[receipt.ref] === receipt.identity
        ? receipt.ref : "";
}

// Plus moves bottom to top; Minus moves top to bottom. A ticket from
// the previous stack never reorders a replacement stack with matching IDs.
function adjacent(stack, delta) {
    return stack.length > 1 && (delta === 1 || delta === -1)
        ? stack[delta === 1 ? 0 : stack.length - 2] : null;
}
function cycleExact(stack, delta, from, to) {
    if (!from || !to || top(stack) !== from || adjacent(stack, delta) !== to) return null;
    return Object.freeze(delta === 1 ? stack.slice(1).concat(stack[0])
        : [from].concat(stack.slice(0, -1)));
}
function seatedCaption(disc) {
    if (!disc) return "";
    switch (disc.kind) {
    case "take": return disc.caption || "SAVED TAKE";
    case "mini-cdr": return "BLANK MINI CD-R";
    case "data-cdr": return "BLANK DATA CD-R";
    case "voice-o-graph": return "BLANK VOICE-O-GRAPH";
    case "voice-o-graph-opus": return "RECORDED VOICE-O-GRAPH";
    default: return disc.caption || "SEATED DISC";
    }
}
