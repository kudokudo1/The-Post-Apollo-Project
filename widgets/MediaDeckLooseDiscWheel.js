.pragma library
.import "../components/Px7EncodedDisc.js" as EncodedDisc
.import "MediaDeckExactObjectLedger.js" as ExactObjects

// Per exact receipt object, not per reusable desktop surface or filename.
var turns = ExactObjects.create(128);
function round(receipt) {
    if (!receipt) return false;
    if (EncodedDisc.profileForKind(receipt.kind) || ["take","voice-o-graph","voice-o-graph-opus","px7-ogg-vorbis","px7-ogg-example","dvd","library","px9-data-cdr-written"].includes(receipt.kind))
        return true;
    if (receipt.kind!=="shelf-file") return false;
    return !receipt.artwork || /\/(?:mp3|flac|wav|ogg|mp4|bluray)-apollo-disc\.svg$|\/opus-apollo-record\.svg$/.test(String(receipt.artwork));
}
function delta(pixel, angle) {
    const normalized=Number.isFinite(pixel) && pixel!==0 ? pixel*.45
        : Number.isFinite(angle) ? angle/6 : 0;
    return Math.max(-32,Math.min(32,normalized));
}
function faceHit(x,y,w,h) {
    return w>0 && h>0 && Math.hypot((x-w/2)/w,(y-h/2)/h)<=.5;
}
function angleOf(receipt) {return round(receipt) ? mountedAngle(receipt) : 0;}
function turn(receipt, amount) {return round(receipt) ? turnMounted(receipt,amount) : 0;}
// A mounted caller has already checked the actual exposed spindle receipt.
// DVD and catalog owners can hold validated descriptors without a loose kind.
function mountedAngle(receipt) {
    return receipt && typeof receipt==="object" ? (turns.get(receipt) ?? 0) : 0;
}
function turnMounted(receipt, amount) {
    if (!receipt || typeof receipt!=="object" || !Number.isFinite(amount) || !amount)
        return mountedAngle(receipt);
    const next=(mountedAngle(receipt)+amount)%360;
    if(next===0) turns.delete(receipt);
    else turns.set(receipt,next);
    return next;
}
