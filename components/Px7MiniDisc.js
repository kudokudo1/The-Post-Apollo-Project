.pragma library

// Outer cartridge dimensions, distinct from the 64mm medium inside.
var shellWidthMm = 68;
var shellHeightMm = 72;
var mediaDiameterMm = 64;

function issue(proof, pixelsPerMm) {
    if (proof?.kind !== "minidisc-aac" || proof.codec !== "aac"
            || !/^file:\/\/\//.test(proof.uri) || !/^[0-9]+(?::[0-9]+){4}$/.test(proof.identity)
            || typeof proof.path !== "string" || !proof.path.startsWith("/")
            || typeof proof.name !== "string" || !Number.isFinite(pixelsPerMm) || pixelsPerMm <= 0)
        return null;
    return Object.freeze({
        kind: proof.kind, codec: proof.codec, uri: proof.uri, path: proof.path,
        identity: proof.identity, name: proof.name, scale:pixelsPerMm,
        width:shellWidthMm*pixelsPerMm, height:shellHeightMm*pixelsPerMm
    });
}

function valid(token) {
    return !!token && Object.isFrozen(token) && token.kind === "minidisc-aac"
        && token.codec === "aac" && typeof token.identity === "string"
        && token.scale > 0 && token.width === shellWidthMm*token.scale
        && token.height === shellHeightMm*token.scale;
}

function same(token, proof) {
    return valid(token) && proof?.kind === token.kind && proof.codec === token.codec
        && proof.uri === token.uri && proof.identity === token.identity && proof.path === token.path;
}

function entrance(token, pose, opening) {
    if (!valid(token) || !pose || !opening || opening.width < token.width
            || pose.width !== token.width || pose.height !== token.height) return false;
    return Math.abs((pose.x+pose.width/2)-(opening.x+opening.width/2)) <= Math.min(14,token.width*.14)
        && pose.y <= opening.y+6 && pose.y >= opening.y-token.height*.60;
}
