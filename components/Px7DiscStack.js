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
// The three 120 mm examples are a local PX-7 stock class, not a
// source/codec whitelist and never an Optical/Library disc.
const glassExamples=Object.freeze([
    Object.freeze({kind:"px7-flac-example",art:"px7-flac-example-blank.svg",caption:"BLANK FLAC / SACD-STYLE"}),
    Object.freeze({kind:"px7-mp3-example",art:"px7-mp3-example-blank.svg",caption:"BLANK GOLD MP3 CD-R"}),
    Object.freeze({kind:"px7-ogg-example",art:"px7-ogg-example-blank.svg",caption:"BLANK OGG-STYLE CD-R"})
]);
function exampleFor(kind) {
    return glassExamples.find(row=>row.kind===kind) ?? null;
}
function exampleKeys() {
    return glassExamples.map(row=>"stock:"+row.kind);
}
function makeExample(entry,diameter,artwork) {
    if (typeof entry !== "string" || !entry.startsWith("stock:")) return null;
    const spec=exampleFor(entry.slice(6));
    return spec && Number.isFinite(diameter) && diameter > 0 && artwork
        ? Object.freeze({kind:spec.kind,identity:entry,ref:"",number:0,diameter,
            artwork,caption:spec.caption}) : null;
}
function fitsExample(receipt,diameter,artwork) {
    const spec=exampleFor(receipt?.kind);
    return !!spec && Object.isFrozen(receipt) && receipt.identity==="stock:"+spec.kind
        && receipt.ref==="" && receipt.number===0 && receipt.caption===spec.caption
        && Number.isFinite(diameter) && diameter > 0 && Math.abs(diameter-receipt.diameter)<=.01
        && !!artwork && String(receipt.artwork)===String(artwork);
}
function seatedCaption(disc) {
    if (!disc) return "";
    const example=exampleFor(disc.kind);
    if (example) return example.caption;
    switch (disc.kind) {
    case "take": return disc.caption || "SAVED TAKE";
    case "mini-cdr": return "BLANK MINI CD-R";
    case "data-cdr": return "BLANK DATA CD-R";
    case "voice-o-graph": return "BLANK VOICE-O-GRAPH";
    case "voice-o-graph-opus": return "RECORDED VOICE-O-GRAPH";
    default: return disc.caption || "SEATED DISC";
    }
}
