.pragma library

// Artwork datums for the shared horizontal 38×11 HDMI receptacle SVG.
// Project them through the actual mount; this does not move the magnet.
var socketArtHeight = 11;
var outerSkirt = 10.25;
var mouthEntry = 7.25;
var pinchDatum = 48 * .33;
var exposedMetal = 48 * (1 - .855);

function outerLip(height, paintedHeight) {
    return (height - paintedHeight) / 2 + paintedHeight * outerSkirt / socketArtHeight;
}
function mouthDepth(paintedHeight) {
    return paintedHeight * (outerSkirt - mouthEntry) / socketArtHeight;
}
// The fixed molded shoulder can nest slightly past the mouth. Keep
// the additional overlap smaller than the real opening at all mount scales.
function shoulderInset(scale, socketDepth) {
    return scale > 0 && socketDepth > 0 ? Math.min(2.5 * scale, socketDepth * .72) : 0;
}
function insertedTravel(scale, socketDepth) {
    return exposedMetal + (scale > 0 ? ((socketDepth || 0) + shoulderInset(scale, socketDepth)) / scale : 0);
}

// Distances are in head-local screen pixels. The head points inwards;
// turning this lip 180° relative to that head restores the jack's own
// orientation on bottom, top, left and right mounts without world axes.
function seatedFrontLip(headLength, scale, depth) {
    if (!(scale>0 && depth>0)) return null;
    const pixel = depth / (outerSkirt - mouthEntry);
    // The lip belongs to the socket, not the plug: counter the added
    // travel in plug-local coordinates so the lip does not move on screen.
    const roof = headLength + mouthEntry * pixel - exposedMetal * scale - shoulderInset(scale, depth);
    return {width:38*pixel,height:socketArtHeight*pixel,
        y:roof-socketArtHeight*pixel,pinLimit:roof-pixel};
}
