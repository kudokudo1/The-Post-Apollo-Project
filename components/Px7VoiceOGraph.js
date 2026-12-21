.pragma library

var stockId = "stock:voice-o-graph";

function blank(disc) {
    if (!disc || !Object.isFrozen(disc)
            || disc.kind !== "voice-o-graph" || disc.identity !== stockId
            || disc.ref || disc.number !== 0 || !Number.isFinite(disc.diameter)
            || disc.diameter < 32 || !disc.artwork) return null;
    return Object.freeze({kind:"blank-voice-o-graph",id:stockId,disc:disc});
}

function isFilled(disc) {
    return !!disc && Object.isFrozen(disc) && disc.kind==="voice-o-graph-opus"
        && disc.stockId===stockId && disc.codec==="opus" && disc.format==="ogg"
        && !!disc.fileIdentity && disc.identity===stockId && !!disc.ref && disc.number===0;
}

function fill(exact, captured, proof) {
    if (!exact || exact!==captured || exact.kind!=="blank-voice-o-graph" || exact.id!==stockId
            || !blank(exact.disc) || proof?.kind!=="voice-o-graph-opus" || proof.codec!=="opus"
            || proof.format!=="ogg" || !/^file:\/\/\//.test(proof.uri)
            || !/^\/(?!\/)/.test(proof.path) || !/^[0-9]+(?::[0-9]+){4}$/.test(proof.identity)
            || !Number.isFinite(proof.seconds) || proof.seconds<=0)
        return null;
    try {
        if (decodeURIComponent(proof.uri.slice(7))!==proof.path) return null;
    } catch (_) { return null; }
    return Object.freeze({kind:proof.kind,identity:stockId,stockId:stockId,
        fileIdentity:proof.identity,codec:"opus",format:"ogg",ref:proof.uri,path:proof.path,
        artwork:exact.disc.artwork,diameter:exact.disc.diameter,number:0,caption:"RECORDED VOICE-O-GRAPH"});
}
