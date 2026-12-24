.pragma library

var stockId = "stock:px7-ogg-example";
function blank(disc) {
    return disc && Object.isFrozen(disc) && disc.kind==="px7-ogg-example"
        && disc.identity===stockId && !disc.ref && disc.number===0
        && Number.isFinite(disc.diameter) && disc.diameter>=32 && disc.artwork
        ? Object.freeze({kind:"blank-ogg-vorbis",id:stockId,disc}) : null;
}
function isFilled(disc) {
    return !!disc && Object.isFrozen(disc) && disc.kind==="px7-ogg-vorbis"
        && disc.stockId===stockId && disc.identity===stockId && disc.codec==="vorbis"
        && disc.format==="ogg" && /^[0-9]+(?::[0-9]+){4}$/.test(disc.fileIdentity)
        && /^file:\/\/\/[^?#]+\.ogg$/i.test(disc.ref) && disc.number===0;
}
function fill(exact,captured,proof,artwork) {
    if (!exact || exact!==captured || exact.id!==stockId || !blank(exact.disc)
            || proof?.kind!=="px7-ogg-vorbis" || proof.codec!=="vorbis" || proof.format!=="ogg"
            || !/^file:\/\/\/[^?#]+\.ogg$/i.test(proof.uri) || !/^\/(?!\/)/.test(proof.path)
            || !/^[0-9]+(?::[0-9]+){4}$/.test(proof.identity)
            || !Number.isFinite(proof.seconds) || proof.seconds<=0 || !artwork) return null;
    try { if(decodeURIComponent(proof.uri.slice(7))!==proof.path) return null; } catch (_) { return null; }
    return Object.freeze({kind:proof.kind,identity:stockId,stockId,fileIdentity:proof.identity,
        codec:"vorbis",format:"ogg",ref:proof.uri,path:proof.path,artwork,
        diameter:exact.disc.diameter,number:0,caption:"RECORDED OGG / VORBIS"});
}
