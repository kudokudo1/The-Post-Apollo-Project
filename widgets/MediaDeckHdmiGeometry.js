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
