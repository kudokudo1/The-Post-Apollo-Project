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
