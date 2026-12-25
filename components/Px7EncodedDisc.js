.pragma library

// Only these exact ordinary physical blanks are writable here. Existing
// Voice-O-Graph, Vorbis and cartridge owners keep their respective receipts.
const profiles=Object.freeze([
    Object.freeze({blank:"px7-flac-example",filled:"px7-flac-recorded",stockId:"stock:px7-flac-example",mode:"flac",codec:"flac",format:"flac",extension:".flac",art:"flac-apollo-disc.svg",label:"FLAC"}),
    Object.freeze({blank:"px7-mp3-example",filled:"px7-mp3-recorded",stockId:"stock:px7-mp3-example",mode:"mp3",codec:"mp3",format:"mp3",extension:".mp3",art:"mp3-apollo-disc.svg",label:"MP3"}),
    Object.freeze({blank:"data-cdr",filled:"px7-data-cdr-recorded",stockId:"stock:data-cdr",mode:"data-cdr-wav",codec:"pcm_s16le",format:"wav",extension:".data-cdr.wav",art:"data-cdr-blank.svg",label:"DATA CD-R / WAV",diameterRatio:1}),
    Object.freeze({blank:"mini-cdr",filled:"px7-mini-cdr-recorded",stockId:"stock:mini-cdr",mode:"mini-cdr-wav",codec:"pcm_s16le",format:"wav",extension:".mini-cdr.wav",art:"mini-cdr-blank.svg",label:"MINI CD-R / WAV",diameterRatio:2/3}),
    Object.freeze({blank:"px7-aiff-example",filled:"px7-aiff-recorded",stockId:"stock:px7-aiff-example",mode:"aiff",codec:"pcm_s16be",format:"aiff",extension:".aiff",art:"px7-aiff-provisional.svg",label:"AIFF",provisional:true}),
    Object.freeze({blank:"px7-alac-example",filled:"px7-alac-recorded",stockId:"stock:px7-alac-example",mode:"alac",codec:"alac",format:"m4a",extension:".alac.m4a",art:"px7-alac-provisional.svg",label:"ALAC",provisional:true}),
    Object.freeze({blank:"px7-wma2-example",filled:"px7-wma2-recorded",stockId:"stock:px7-wma2-example",mode:"wma2",codec:"wmav2",format:"asf",extension:".wma",art:"px7-wma2-provisional.svg",label:"WMA2",provisional:true})
]);
function profileForKind(kind) { return profiles.find(p=>p.blank===kind || p.filled===kind) ?? null; }
function diameterFor(p,full) { return full*(p?.diameterRatio ?? 1); }
function fileUri(uri,p) {
    return typeof uri==="string" && /^file:\/\/\/[^?#\u0000-\u001f]+$/.test(uri) && uri.toLowerCase().endsWith(p.extension);
}
function blank(disc) {
    const p=profileForKind(disc?.kind);
    return p && Object.isFrozen(disc) && disc.kind===p.blank && disc.identity===p.stockId
        && disc.ref==="" && disc.number===0 && Number.isFinite(disc.diameter) && disc.diameter>=32 && disc.artwork
        ? Object.freeze({kind:"blank-encoded-disc",id:p.stockId,mode:p.mode,codec:p.codec,format:p.format,receiptKind:p.filled,extension:p.extension,label:p.label,disc}) : null;
}
function isFilled(disc) {
    const p=profileForKind(disc?.kind);
    return !!p && Object.isFrozen(disc) && disc.kind===p.filled && disc.stockId===p.stockId
        && disc.identity===p.stockId && disc.codec===p.codec && disc.format===p.format
        && (!(p.diameterRatio || p.provisional) || disc.mode===p.mode)
        && /^[0-9]+(?::[0-9]+){4}$/.test(disc.fileIdentity) && fileUri(disc.ref,p) && disc.number===0;
}
function fill(exact,captured,proof,artwork) {
    const p=profileForKind(exact?.disc?.kind);
    if (!p || exact!==captured || exact.id!==p.stockId || exact.mode!==p.mode || exact.codec!==p.codec || exact.format!==p.format
            || exact.receiptKind!==p.filled || exact.extension!==p.extension
            || !blank(exact.disc) || proof?.kind!==p.filled || proof.codec!==p.codec || proof.format!==p.format
            || !fileUri(proof.uri,p) || !/^\/(?!\/)/.test(proof.path)
            || !/^[0-9]+(?::[0-9]+){4}$/.test(proof.identity)
            || !Number.isFinite(proof.seconds) || proof.seconds<=0 || !artwork) return null;
    try { if(decodeURIComponent(proof.uri.slice(7))!==proof.path) return null; } catch (_) { return null; }
    return Object.freeze({kind:p.filled,identity:p.stockId,stockId:p.stockId,fileIdentity:proof.identity,
        mode:p.mode,codec:p.codec,format:p.format,ref:proof.uri,path:proof.path,artwork,
        diameter:exact.disc.diameter,number:0,caption:"RECORDED "+p.label});
}
