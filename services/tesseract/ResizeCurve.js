.pragma library

// Shared geometry contract for resize owners. Each owner supplies measured,
// screen-clamped geometry. The shared Tesseract UI remains intent-only.
function validTick(tick) {
    return Number.isInteger(tick) && tick >= 0 && tick <= 100;
}

function sample(tick, knots) {
    if (!validTick(tick) || !Array.isArray(knots) || knots.length < 2
            || knots[0]?.tick !== 0 || knots[knots.length - 1]?.tick !== 100)
        return null;
    for (let i = 0; i < knots.length; ++i) {
        const knot = knots[i];
        if (!knot || !validTick(knot.tick) || !Number.isInteger(knot.width)
                || !Number.isInteger(knot.height) || knot.width < 1 || knot.height < 1
                || (i && (knot.tick <= knots[i - 1].tick || knot.width < knots[i - 1].width
                         || knot.height < knots[i - 1].height)))
            return null;
    }
    for (let i = 1; i < knots.length; ++i) {
        const lo = knots[i - 1], hi = knots[i];
        if (tick > hi.tick) continue;
        const f = (tick - lo.tick) / (hi.tick - lo.tick);
        return {width: Math.round(lo.width + f * (hi.width - lo.width)),
                height: Math.round(lo.height + f * (hi.height - lo.height))};
    }
    return null;
}
