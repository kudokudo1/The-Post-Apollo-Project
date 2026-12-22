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
function insertedTravel(scale, socketDepth) {
    return exposedMetal + (socketDepth || 0) / scale;
}

// Distances are in head-local screen pixels. The head points inwards;
// turning this lip 180° relative to that head restores the jack's own
// orientation on bottom, top, left and right mounts without world axes.
function seatedFrontLip(headLength, scale, depth) {
    if (!(scale>0 && depth>0)) return null;
    const pixel = depth / (outerSkirt - mouthEntry);
    const roof = headLength + mouthEntry * pixel - exposedMetal * scale;
    return {width:38*pixel,height:socketArtHeight*pixel,
        y:roof-socketArtHeight*pixel,pinLimit:roof-pixel};
}
