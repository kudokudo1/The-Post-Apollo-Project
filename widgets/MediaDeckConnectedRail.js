.pragma library

// The owner supplies both its current drawable surface and actual output
// limits. Never use a different output's free space or move the deck itself.
function outwardLimit(outputLeft, surfaceLeft, width, outputWidth, pad, direction, budget) {
    if (![outputLeft,surfaceLeft,width,outputWidth,pad,direction,budget].every(Number.isFinite)
            || width <= 0 || outputWidth <= 0 || budget < 0 || pad < 0
            || (direction !== -1 && direction !== 1)) return 0;
    const available = direction < 0 ? Math.min(outputLeft - pad, surfaceLeft)
        : outputWidth - pad - outputLeft - width;
    return Math.max(0, Math.min(budget, Math.floor(available)));
}

// Local, two-dimensional coordinates: the first station stays fixed,
// positive y extends down and positive x extends right.
function frame(dx, dy) {
    if (![dx,dy].every(Number.isFinite) || dy < 0)
        return {length:0, angle:0, addedLength:0};
    const length = Math.hypot(dx,dy);
    return {length, angle:-Math.atan2(dx,dy)*180/Math.PI, addedLength:length-dy};
}

// Fit two mirrored, lever-inclusive bodies around the existing fixed gap.
// Reserve this size whether one or both are open, so the first doesn't jump.
function pairBedWidth(preferred, minimum, center, outputWidth, gap, padding, paintRatio, direct) {
    if (!direct) return preferred;
    const usable=Math.min(center-padding,outputWidth-padding-center)-gap/2;
    const fitted=Math.floor(usable/paintRatio);
    return fitted >= minimum ? Math.min(preferred,fitted) : preferred;
}
