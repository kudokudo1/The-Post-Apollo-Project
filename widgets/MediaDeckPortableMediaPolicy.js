.pragma library
// Presentation scope only. No file, device, route, seating or save authority.
function sameOutput(a,b) {
    return !!a?.name && !!b?.name && a.name===b.name
        && (!Number.isFinite(a.width) || !Number.isFinite(b.width) || a.width===b.width)
        && (!Number.isFinite(a.height) || !Number.isFinite(b.height) || a.height===b.height);
}
function workOn(output, deckWork, mixer, cordsVisible, deckOutput, gear, shelf) {
    if (!output?.name) return false;
    if (deckWork===true) return true;
    if (mixer?.menuOpen===true && mixer.visible===true && sameOutput(output,mixer.screen)) return true;
    if (shelf?.menuOpen===true && shelf.visible===true && sameOutput(output,shelf.screen)) return true;
    if (cordsVisible!==true) return false;
    // Factory cord paint belongs to the deck output. Only unsaved active
    // gear can extend that scope to another output; parked gear cannot.
    return sameOutput(output,deckOutput)
        || (Array.isArray(gear) && gear.some(unit=>!unit.desktopRow && sameOutput(output,unit.screen)));
}
function layer(hasObject,grabbing,working,raised,pulse) {
    if (!hasObject || grabbing || (working && raised))
        return pulse && !grabbing ? "top" : "overlay";
    return "bottom";
}
function sameMedia(a,b) {
    return !!a && !!b && a.id===b.id && a.state===b.state && a.size===b.size
        && a.receipt.kind===b.receipt.kind && a.receipt.identity===b.receipt.identity
        && a.receipt.uri===b.receipt.uri && a.receipt.folder===b.receipt.folder
        && a.pose.output===b.pose.output && a.pose.screenWidth===b.pose.screenWidth
        && a.pose.screenHeight===b.pose.screenHeight;
}
function closeCapture(capture) {
    return capture ? Object.freeze(Object.assign({},capture,{workAllowed:false,scopeClosed:true})) : null;
}
function shouldDemote(capture,working) { return !working || capture?.scopeClosed===true; }

// A captured loose object remains in the tier where its grab began. A
// workspace opening during a desktop drag is not a new pickup.
function grabTier(working) { return working ? "overlay" : "bottom"; }
function looseLayer(eligible,grabbing,working,raised,pulse,capturedTier,fallbackTier) {
    if (grabbing && capturedTier) return capturedTier;
    if (!eligible) return fallbackTier;
    if (grabbing) return grabTier(working);
    if (working && raised) return pulse ? "top" : "overlay";
    return "bottom";
}
