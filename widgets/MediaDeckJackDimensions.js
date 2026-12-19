.pragma library

// Native viewBoxes shared by every 3.5 mm collar and cable head.
var collarDepth = 6;
var collarSpan = 22;
var barrelSpan = 30;
var barrelLength = 47;
var normalScale = .8;

function occupiedDepth(scale, overlap, tailGap, availableHeight) {
    var tail = Math.ceil((2 * barrelLength + 7) * scale + tailGap - overlap);
    return availableHeight >= tail ? tail : Math.ceil(barrelLength * scale - overlap);
}
