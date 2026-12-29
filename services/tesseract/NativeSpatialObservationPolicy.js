.pragma library

// Receipt parsing only. The transport must authenticate the Stage Director
// producer before handing opaque tokens to this gate. JS object identity is
// not a security boundary. Never construct a receipt from GET_OUTPUTS.
function positive(value) {
    return Number.isSafeInteger(value) && value > 0;
}
function token(value) {
    return typeof value === "string" && /^[A-Za-z0-9:_-]{1,128}$/.test(value);
}
function logicalRect(r) {
    return r && Number.isSafeInteger(r.x) && Number.isSafeInteger(r.y)
        && positive(r.width) && positive(r.height)
        ? {x:r.x,y:r.y,width:r.width,height:r.height} : null;
}
function size(r) {
    return r && positive(r.width) && positive(r.height)
        ? {width:r.width,height:r.height} : null;
}
function createGate(authenticatedProducer, owner, mountedId, session, mount, output) {
    // Owner and producer are opaque identities supplied by the future
    // QPA transport; tokens are issued there, not inferred from names.
    if (!authenticatedProducer || !owner || !token(mountedId) ||
            !token(session) || !token(mount) || !token(output)) return null;
    var retired=false, revision=0, last=null;
    function retire() { retired=true; last=null; }
    function read(producer, registration, receipt) {
        if (retired || producer!==authenticatedProducer || registration!==owner ||
                !receipt || receipt.widgetMountId!==mountedId ||
                receipt.compositorSession!==session || receipt.mountGeneration!==mount ||
                receipt.outputName!==output || !positive(receipt.geometryRevision) ||
                receipt.geometryRevision<=revision) return false;
        if (receipt.state==="REVOKED") {
            revision=receipt.geometryRevision;
            retire();
            return true;
        }
        if (receipt.state!=="MAPPED_CONFIGURED") return false;
        var configured=logicalRect(receipt.configuredGlobalRect);
        var committed=size(receipt.committedClientSize);
        if (!configured || !committed) return false;
        revision=receipt.geometryRevision;
        last={configuredGlobalRect:configured,committedClientSize:committed,
            outputName:output,geometryRevision:revision,source:"native-configured",
            presentation:"unverified"};
        return true;
    }
    function snapshot() {
        if (!last || retired) return null;
        return {configuredGlobalRect:logicalRect(last.configuredGlobalRect),
            committedClientSize:size(last.committedClientSize),outputName:last.outputName,
            geometryRevision:last.geometryRevision,source:last.source,presentation:last.presentation};
    }
    function project(registration, row) {
        var projected = Object.assign({}, row || {});
        delete projected.nativeConfiguredRect;
        delete projected.nativeCommittedSize;
        delete projected.nativeObservationRevision;
        if (registration !== owner || !row || row.id !== mountedId ||
                row.output !== output || row.visible !== true) return projected;
        var observed = snapshot();
        if (!observed) return projected;
        projected.nativeConfiguredRect = observed.configuredGlobalRect;
        projected.nativeCommittedSize = observed.committedClientSize;
        projected.nativeObservationRevision = observed.geometryRevision;
        return projected;
    }
    return {read:read,retire:retire,snapshot:snapshot,project:project};
}
