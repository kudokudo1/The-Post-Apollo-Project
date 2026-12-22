.pragma library

// Per exact receipt object, not per reusable desktop surface or filename.
var turns = new WeakMap();
function round(receipt) {
    if (!receipt) return false;
    if (["take","mini-cdr","data-cdr","voice-o-graph","voice-o-graph-opus","dvd","library"].includes(receipt.kind))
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
function angleOf(receipt) {return round(receipt) ? turns.get(receipt) ?? 0 : 0;}
function turn(receipt, amount) {
    if (!round(receipt) || !Number.isFinite(amount) || !amount) return angleOf(receipt);
    const next=(angleOf(receipt)+amount)%360;
    turns.set(receipt,next);
    return next;
}
