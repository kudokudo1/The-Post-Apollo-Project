// A loose physical reference may return only to an exact existing original.
function folderSpec(tape) {
    return tape && typeof tape.folder==="string" && tape.folder.startsWith("/")
        && /^[0-9]+:[0-9]+$/.test(tape.folderIdentity ?? "")
        ? Object.freeze({kind:"tape",path:tape.folder,identity:tape.folderIdentity}) : null;
}
function fileSpec(disc) {
    const source=disc?.shelfFile ?? disc?.shelfSource ?? (disc?.kind==="dvd" ? disc.video : null);
    if (!source || typeof source.path!=="string" || !source.path.startsWith("/")
            || !/^[0-9]+:[0-9]+:[0-9]+:-?[0-9]+:-?[0-9]+$/.test(source.identity ?? "")) return null;
    const parent=source.path.slice(0,Math.max(1,source.path.lastIndexOf("/")));
    if (source.folder!==undefined && source.folder!==parent) return null;
    return Object.freeze({kind:"file",path:source.path,folder:parent,identity:source.identity});
}
function matches(spec,proof) {
    return !!spec && !!proof && proof.identity===spec.identity
        && (spec.kind==="tape" ? proof.version===1 && proof.folder===spec.path
            : proof.kind==="shelf-file" && proof.path===spec.path && proof.folder===spec.folder);
}
