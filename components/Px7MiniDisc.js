.pragma library

// Outer cartridge dimensions, distinct from the 64mm medium inside.
var shellWidthMm = 68;
var shellHeightMm = 72;
var mediaDiameterMm = 64;
var dataplayWidthMm = 42.5;
var dataplayHeightMm = 33.5;
var dataplayThicknessMm = 3;
var dataplayMediaMm = 32;
function isDataPlay(token) { return token?.kind==="dataplay-aac"; }

function codecFits(proof) {
    return proof?.kind === "minidisc-atrac1" && proof.codec === "atrac1" && proof.format === "aea"
        || isDataPlay(proof) && proof.codec === "aac" && ["aac","m4a"].includes(proof.format);
}

function issue(proof, pixelsPerMm) {
    if (!codecFits(proof)
            || !/^file:\/\/\//.test(proof.uri) || !/^[0-9]+(?::[0-9]+){4}$/.test(proof.identity)
            || typeof proof.path !== "string" || !proof.path.startsWith("/")
            || typeof proof.name !== "string" || !Number.isFinite(pixelsPerMm) || pixelsPerMm <= 0)
        return null;
    return Object.freeze({
        kind: proof.kind, codec: proof.codec, format: proof.format, uri: proof.uri, path: proof.path,
        identity: proof.identity, name: proof.name, scale:pixelsPerMm,
        face: isDataPlay(proof) && typeof proof.face === "string" && proof.face.length < 320000
            && /^data:image\/svg\+xml;base64,[A-Za-z0-9+/]+=*$/.test(proof.face) ? proof.face : "",
        width:(isDataPlay(proof) ? dataplayWidthMm : shellWidthMm)*pixelsPerMm,
        height:(isDataPlay(proof) ? dataplayHeightMm : shellHeightMm)*pixelsPerMm
    });
}

var blankSequence = 0;
function blank(pixelsPerMm) {
    if (!Number.isFinite(pixelsPerMm) || pixelsPerMm <= 0) return null;
    return Object.freeze({kind:"blank-minidisc",id:"px7-blank-minidisc:"+(++blankSequence),
        name:"Blank MiniDisc",scale:pixelsPerMm,width:shellWidthMm*pixelsPerMm,
        height:shellHeightMm*pixelsPerMm});
}
var blankDataPlayId = "px7-stock:blank-dataplay";
function blankDataPlay(pixelsPerMm) {
    if (!Number.isFinite(pixelsPerMm) || pixelsPerMm <= 0) return null;
    return Object.freeze({kind:"blank-dataplay",id:blankDataPlayId,name:"Blank DataPlay",
        scale:pixelsPerMm,width:dataplayWidthMm*pixelsPerMm,height:dataplayHeightMm*pixelsPerMm});
}
function isBlankDataPlay(token) {
    return token?.kind === "blank-dataplay" && Object.isFrozen(token)
        && token.id === blankDataPlayId && token.name === "Blank DataPlay"
        && Number.isFinite(token.scale) && token.scale > 0
        && token.width === dataplayWidthMm * token.scale && token.height === dataplayHeightMm * token.scale
        && !("uri" in token) && !("path" in token) && !("codec" in token) && !("format" in token);
}

function isBlank(token) {
    return valid(token) && token.kind==="blank-minidisc";
}
function valid(token) {
    return isBlankDataPlay(token) || !!token && Object.isFrozen(token) && token.scale > 0
        && token.width === (isDataPlay(token) ? dataplayWidthMm : shellWidthMm)*token.scale
        && token.height === (isDataPlay(token) ? dataplayHeightMm : shellHeightMm)*token.scale
        && (codecFits(token) && typeof token.identity === "string"
            || token.kind === "blank-minidisc" && /^px7-blank-minidisc:[1-9][0-9]*$/.test(token.id));
}

function same(token, proof) {
    return valid(token) && !isBlank(token) && !isBlankDataPlay(token) && proof?.kind === token.kind && proof.codec === token.codec && proof.format === token.format
        && proof.uri === token.uri && proof.identity === token.identity && proof.path === token.path;
}

function centeredInMouth(token, pose, opening) {
    if (!valid(token) || !pose || !opening
            || ![pose.x,pose.y,opening.x,opening.y,opening.width].every(Number.isFinite)
            || opening.width < token.width
            || pose.width !== token.width || pose.height !== token.height) return false;
    return Math.abs((pose.x+pose.width/2)-(opening.x+opening.width/2)) <= Math.min(14,token.width*.14);
}
function entrance(token, pose, opening) {
    return centeredInMouth(token,pose,opening)
        && pose.y <= opening.y+6 && pose.y >= opening.y-token.height*.60;
}
function px7FeedEntrance(token, pose, opening) {
    // The PX-7 loads from below into the real slot. Valid centered travel
    // continues until the trailing edge clears the lip, not just 60% depth.
    return centeredInMouth(token,pose,opening)
        && pose.y <= opening.y+6 && pose.y+token.height >= opening.y-2;
}
