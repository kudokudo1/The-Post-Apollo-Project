.pragma library

// Native viewBoxes shared by every 3.5 mm collar and cable head.
var collarDepth = 6;
var collarSpan = 22;
var barrelSpan = 30;
var barrelLength = 47;
// Paint-only TRS dimensions, measured from the existing rubber art datum.
var barrelPaintedShoulder = 7.2;
// First visible molded face, separate from the embedded TRS pin shoulder.
var barrelClipShoulder = 6;
var fittedCapsuleShoulder = 1.1;

// Outward travel for settled paint only. Never close an intentional gap.
function shoulderClearance(lipFromOrigin, paintedShoulder) {
    return Number.isFinite(lipFromOrigin) ? Math.max(0, lipFromOrigin - paintedShoulder) : 0;
}
// The bottom collar's measured outer lip and clipped SVG edge share a
// physical stop. Leave a fractional optical clearance so antialiasing
// cannot let the broader rubber paint swallow the metal ring. This can be
// negative: it cancels a paint-only inset, not a logical insertion depth.
function bottomShoulderOverlap(lipFromOrigin, artInset) {
    return barrelClipShoulder - lipFromOrigin - artInset - .15;
}
function lipAlongAxis(origin, lip, axis) {
    return origin && lip && axis ? (lip.x-origin.x)*axis.x + (lip.y-origin.y)*axis.y : NaN;
}
function hasPaintedShoulder(row) {
    return !!(row && (row.paintedCollar || row.paintedJointItem || row.flushPaintedShoulder));
}
var trsPinLength = 20;
var normalScale = .8;
// At a separate mounted face, keep the nose within the collar depth,
// not painted over the host window during magnetic alignment.
var mountedPreviewOutset = 9;

function occupiedDepth(scale, overlap, tailGap, availableHeight) {
    var tail = Math.ceil((2 * barrelLength + 7) * scale + tailGap - overlap);
    return availableHeight >= tail ? tail : Math.ceil(barrelLength * scale - overlap);
}
