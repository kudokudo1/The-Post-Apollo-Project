.pragma library

// Physical presentation, not the action label, picks the key orientation.
// Near-square/portrait controls use the diagonal key and no caption;
// ordinary rectangular controls use the horizontal artwork and retain the
// full original caption where a legible icon and full text both fit.
var horizontalRatio = 134.1 / 54.0;
function horizontal(width,height) {
    return Number.isFinite(width)&&Number.isFinite(height)&&height>0&&width>height*1.2;
}
function minimumArtWidth(desiredHeight) {
    return horizontalRatio*Math.max(0,Math.min(Number(desiredHeight)||0,16));
}
function captionFits(width,desiredHeight,naturalCaptionWidth) {
    return width>=Math.ceil(naturalCaptionWidth)+2+minimumArtWidth(desiredHeight);
}
