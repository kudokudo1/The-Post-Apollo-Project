.pragma library

// Pure logical-pixel geometry. The widget owner supplies the usable output
// rectangle (excluding dock reservations) and the entire panel footprint,
// including glow gutters. No compositor calls, storage or implicit movement.
function validNumber(n) { return typeof n === "number" && isFinite(n); }
function validRect(r) {
    return !!r && validNumber(r.x) && validNumber(r.y)
        && validNumber(r.width) && validNumber(r.height)
        && r.width > 0 && r.height > 0
        && isFinite(r.x + r.width) && isFinite(r.y + r.height);
}
function clamp(n, low, high) { return Math.max(low, Math.min(high, n)); }

// Coordinates are output-local, not global desktop coordinates.
// Reject an oversized surface instead of pretending it fits or resizing it.
function resolve(area, footprint, requested) {
    if (!validRect(area) || !footprint
        || !validNumber(footprint.width) || !validNumber(footprint.height)
        || footprint.width <= 0 || footprint.height <= 0
        || !requested || !validNumber(requested.x) || !validNumber(requested.y))
        return { ok: false, reason: "invalid-geometry" };
    if (footprint.width > area.width || footprint.height > area.height)
        return { ok: false, reason: "surface-too-large" };
    var x = clamp(requested.x, area.x, area.x + area.width - footprint.width);
    var y = clamp(requested.y, area.y, area.y + area.height - footprint.height);
    return { ok: true, x: x, y: y, clamped: x !== requested.x || y !== requested.y };
}

// Convert a top-left panel placement to left/bottom layer-shell margins.
// Only the owner may bind these values to its existing PanelWindow.
function leftBottomMargins(output, area, footprint, requested) {
    if (!validRect(output) || !validRect(area)
        || area.x < output.x || area.y < output.y
        || area.x + area.width > output.x + output.width
        || area.y + area.height > output.y + output.height)
        return { ok: false, reason: "invalid-usable-area" };
    var p = resolve(area, footprint, requested);
    if (!p.ok) return p;
    return { ok: true, x: p.x, y: p.y, clamped: p.clamped,
        left: p.x - output.x,
        bottom: output.y + output.height - p.y - footprint.height };
}

// Nine explicit placement presets are fractions of available travel, not
// fractions of the output itself. Owners still commit through requestPosition.
function preset(area, footprint, horizontal, vertical) {
    if ([0, 0.5, 1].indexOf(horizontal) < 0 || [0, 0.5, 1].indexOf(vertical) < 0)
        return { ok: false, reason: "invalid-preset" };
    if (!validRect(area) || !footprint)
        return { ok: false, reason: "invalid-geometry" };
    var first = resolve(area, footprint, { x: area.x, y: area.y });
    if (!first.ok) return first;
    return resolve(area, footprint, {
        x: Math.round(area.x + (area.width - footprint.width) * horizontal),
        y: Math.round(area.y + (area.height - footprint.height) * vertical)
    });
}

// Anchor a top-docked widget to its actual launcher center. Coordinates
 // use the existing layer-space top margin (zero immediately below the
 // compositor's dock reservation); the face supplies only its horizontal
 // output-local coordinate. No cross-output or invalid face is guessed.
function topDockOrigin(area,footprint,face,sameOutput,fallbackInset=12) {
    if (!validRect(area) || !footprint) return {ok:false,reason:"invalid-geometry"};
    var valid=sameOutput===true&&validRect(face)&&face.x<area.x+area.width&&face.x+face.width>area.x;
    var center=valid?(Math.max(area.x,face.x)+Math.min(area.x+area.width,face.x+face.width))/2:0;
    var x=valid?Math.round(center-footprint.width/2)
        :area.x+area.width-footprint.width-(validNumber(fallbackInset)?Math.max(0,fallbackInset):12);
    return resolve(area,footprint,{x:x,y:area.y});
}
