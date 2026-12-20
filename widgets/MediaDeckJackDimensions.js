.pragma library

// Native viewBoxes shared by every 3.5 mm collar and cable head.
var collarDepth = 6;
var collarSpan = 22;
var barrelSpan = 30;
var barrelLength = 47;
// Paint-only TRS dimensions, measured from the existing rubber art datum.
var barrelPaintedShoulder = 7.2;
var trsPinLength = 20;
var normalScale = .8;
// At a separate mounted face, keep the nose within the collar depth,
// not painted over the host window during magnetic alignment.
var mountedPreviewOutset = 9;

function occupiedDepth(scale, overlap, tailGap, availableHeight) {
    var tail = Math.ceil((2 * barrelLength + 7) * scale + tailGap - overlap);
    return availableHeight >= tail ? tail : Math.ceil(barrelLength * scale - overlap);
}
