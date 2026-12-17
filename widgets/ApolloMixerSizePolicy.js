.pragma library

function clamp(width, height, bounds) {
    if (!Number.isFinite(width) || !Number.isFinite(height))
        return null;
    return {
        width: Math.max(Math.min(480, bounds.width),
                        Math.min(bounds.width, Math.round(width))),
        height: Math.max(Math.min(320, bounds.height),
                         Math.min(bounds.height, Math.round(height)))
    };
}

// Measure from the fixed right and top anchors. The local origin moves
// horizontally as the left edge resizes; scene X alone is not a delta.
function drag(widthNow, pointerX, pointerY, start, bounds) {
    return clamp(widthNow - pointerX + start.x,
                 start.height + pointerY - start.y, bounds);
}

function savedSize(raw) {
    if (typeof raw !== "string" || raw.length > 160)
        return null;
    try {
        const value = JSON.parse(raw);
        if (!value || Array.isArray(value)
                || Object.keys(value).sort().join(",") !== "height,width"
                || !Number.isInteger(value.width) || !Number.isInteger(value.height)
                || value.width < 1 || value.width > 32768
                || value.height < 1 || value.height > 32768)
            return null;
        return value;
    } catch (error) {
        return null;
    }
}
