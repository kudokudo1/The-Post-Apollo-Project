function limit(value) {
    return Number.isFinite(value) ? Math.max(0, Math.min(1, value)) : 0;
}

// A centered front key with a restrained top-right fill. Raising spreads
// the field and drops peak alpha; it never adds a face-wide dark wash.
function profile(elevation, gap, receivesDeckShade) {
    const lift = limit(elevation);
    const seam = limit(1 - Math.max(0, gap) / 19);
    return {spread: 3.6 + lift * 6,
        alpha: .58 - lift * .25,
        dx: -.45 - lift * .65, dy: 1.15 + lift * 1.65,
        contact: receivesDeckShade ? .31 * seam * (1 - lift) : 0,
        contactReach: 5 + 5 * seam};
}

function elevation(travel, raised) {
    return raised ? 1 : limit(Math.max(0, travel) / 50);
}
