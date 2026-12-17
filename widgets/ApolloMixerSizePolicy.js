.pragma library
var stops = [0, 33, 67, 100];
var insideReach = 18;

function validTick(tick) {
    return Number.isInteger(tick) && tick >= 0 && tick <= 100;
}
function frameAt(tick, knots) {
    let i = 0;
    while (i < stops.length - 2 && tick > stops[i + 1]) ++i;
    const fraction = (tick - stops[i]) / (stops[i + 1] - stops[i]);
    const lerp = key => Math.round(knots[i][key] + fraction * (knots[i + 1][key] - knots[i][key]));
    return { width: lerp("width"), height: lerp("height"), right: lerp("right") };
}
function nearestTick(width, height, knots, prefer, includeMargin = false, useX = true, useY = true) {
    let best = 0, bestError = Infinity;
    for (let tick = 0; tick <= 100; ++tick) {
        const size = frameAt(tick, knots);
        const error = (useX ? (size.width + (includeMargin ? size.right : 0) - width) ** 2 : 0)
                    + (useY ? (size.height - height) ** 2 : 0);
        if (error < bestError || (error === bestError
                && Math.abs(tick - prefer) < Math.abs(best - prefer))) {
            bestError = error;
            best = tick;
        }
    }
    return best;
}
function dragTick(rightDistance, topDistance, start, knots, previous) {
    const baseline = frameAt(start.tick, knots);
    const xSign = start.xSign === undefined ? 1 : start.xSign;
    const ySign = start.ySign === undefined ? 1 : start.ySign;
    const width = baseline.width + baseline.right + xSign * (rightDistance - start.rightDistance);
    const height = baseline.height + ySign * (topDistance - start.topDistance);
    const first = knots[0], last = knots[knots.length - 1];
    const passFullX = xSign !== 0 && width > last.width + last.right;
    const passFullY = ySign !== 0 && height > last.height;
    // Rounded/duplicate measurements can leave multiple equal-size ticks.
    // Moving beyond an endpoint on the engaged axes must reach the endpoint.
    if ((passFullX || passFullY) && (!xSign || width >= last.width + last.right)
            && (!ySign || height >= last.height)) return 100;
    const passCompactX = xSign !== 0 && width < first.width + first.right;
    const passCompactY = ySign !== 0 && height < first.height;
    if ((passCompactX || passCompactY) && (!xSign || width <= first.width + first.right)
            && (!ySign || height <= first.height)) return 0;
    const raw = nearestTick(width, height, knots, previous, true, xSign !== 0, ySign !== 0);
    for (const stop of stops) {
        if (Math.abs(raw - stop) <= (previous === stop ? 3 : 1))
            return stop;
    }
    return raw;
}
function restoredTick(raw, knots) {
    if (typeof raw !== "string" || raw.length > 160) return null;
    try {
        const value = JSON.parse(raw);
        if (!value || Array.isArray(value)) return null;
        const keys = Object.keys(value).sort().join(",");
        if (keys === "tick,version" && value.version === 2)
            return validTick(value.tick) ? value.tick : null;
        if (keys !== "height,width" || !Number.isInteger(value.width)
                || !Number.isInteger(value.height) || value.width < 1 || value.width > 32768
                || value.height < 1 || value.height > 32768) return null;
        return nearestTick(value.width, value.height, knots, 0);
    } catch (error) {
        return null;
    }
}

function padding(frame, screenWidth, screenHeight, top) {
    const bleed = distance => Math.max(0, Math.min(10, distance));
    return {left: bleed(screenWidth - frame.right - frame.width), right: bleed(frame.right),
            top: bleed(top), bottom: bleed(screenHeight - top - frame.height)};
}

function perimeterAxes(x, y, width, height) {
    const nearX = Math.min(insideReach, width / 2);
    const nearY = Math.min(insideReach, height / 2);
    const left = x <= nearX, right = x >= width - nearX;
    const top = y <= nearY, bottom = y >= height - nearY;
    return {hit: left || right || top || bottom, x: left ? 1 : right ? -1 : 0,
            y: top ? -1 : bottom ? 1 : 0};
}

// Same measurement and fallback as GitW and CPU++. Reference output matching
// is done by the Mixer owner before passing the compositor-resolved geometry.
function visibleBottom(screenHeight, topInset, reference) {
    const fallback = Math.max(1, screenHeight - 13);
    const bottom = reference && Number.isFinite(reference.height) && reference.height > 0
        && Number.isFinite(reference.panelTopMargin) && Number.isFinite(reference.frameInset)
        ? Math.floor(reference.panelTopMargin + reference.height - reference.frameInset) : fallback;
    return Math.max(Math.min(screenHeight, topInset + 1), Math.min(screenHeight, bottom));
}
