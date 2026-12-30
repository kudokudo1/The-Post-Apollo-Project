.pragma library

// Sway get_outputs rect values are compositor-global logical pixels.
// A layer-shell anchored panel's Qt mapToGlobal coordinates are NOT
// authoritative on Wayland. The station is anchored top/right with a
// right margin; the terminal bay lives after its rail/header offsets.
function position(outputs, outputName, stationWidth, rightMargin,
                  headerHeight, railWidth, bayX, bayY, bayWidth, bayHeight,
                  reservedTopInset, movedX, movedY) {
    if (!Array.isArray(outputs) || typeof outputName !== "string"
            || !outputName)
        return null;
    const output = outputs.find(function(item) {
        return item && item.name === outputName && item.active === true;
    });
    if (!output || !output.rect)
        return null;
    const rect = output.rect;
    const fields = [rect.x, rect.y, rect.width, rect.height, stationWidth,
                    rightMargin, headerHeight, railWidth, bayX, bayY,
                    bayWidth, bayHeight].map(Number);
    if (fields.some(function(v) { return !isFinite(v); }))
        return null;
    const [ox, oy, ow, oh, sw, rm, hh, rw, bx, by, bw, bh] = fields;
    const inset = reservedTopInset === undefined ? 0 : Number(reservedTopInset);
    if (!isFinite(inset) || inset < 0) return null;
    if (ow <= 0 || oh <= 0 || sw <= 0 || bw <= 0 || bh <= 0
            || rm < 0 || hh < 0 || rw < 0 || bx < 0 || by < 0
            || sw + rm > ow || hh + by + bh > oh
            || rw + bx + bw > sw)
        return null;
    const dx=movedX===undefined?0:Number(movedX),dy=movedY===undefined?0:Number(movedY);
    if(!Number.isFinite(dx)||!Number.isFinite(dy))return null;
    const x = Math.round(ox + ow - rm - sw + rw + bx + dx);
    const y = Math.round(oy + inset + hh + by + dy);
    const width = Math.round(bw);
    const height = Math.round(bh);
    const maxX = ox + ow;
    const maxY = oy + oh;
    if (x < ox || y < oy || width < 1 || height < 1
            || x + width > maxX + 0.5 || y + height > maxY + 0.5)
        return null;
    return {x: x, y: y, width: width, height: height};
}


// Inspect compositor OBSERVED geometry rather than treating a successful
// swaymsg resize exit as proof Kitty accepted the requested pixel size.
// get_tree is a nested Sway tree; no shell interpolation or app-id patterns.
function observedWindow(tree, appId) {
    if (!tree || typeof tree !== "object"
            || typeof appId !== "string" || !/^weather-screen(?:-[a-z]+)?$/.test(appId))
        return null;
    function scan(node) {
        if (!node || typeof node !== "object") return null;
        if (node.app_id === appId && node.rect && node.visible !== false) {
            const r = node.rect;
            if ([r.x, r.y, r.width, r.height].every(function(v) {
                return typeof v === "number" && isFinite(v);
            }) && r.width > 0 && r.height > 0)
                return {x: r.x, y: r.y, width: r.width, height: r.height};
        }
        const children = []
            .concat(Array.isArray(node.nodes) ? node.nodes : [])
            .concat(Array.isArray(node.floating_nodes) ? node.floating_nodes : []);
        for (let i = 0; i < children.length; ++i) {
            const found = scan(children[i]);
            if (found) return found;
        }
        return null;
    }
    return scan(tree);
}

// Return only Kitty's actual pixels that intersect the requested bay.
// The rest of the layer-shell chassis must REMAIN painted so the desktop
// does not leak through when a terminal refuses Sway's resize request.
function visibleIntersection(desired, actual) {
    if (!desired || !actual) return null;
    const a = [desired.x, desired.y, desired.width, desired.height,
               actual.x, actual.y, actual.width, actual.height];
    if (!a.every(function(v) { return typeof v === "number" && isFinite(v); })
            || desired.width <= 0 || desired.height <= 0
            || actual.width <= 0 || actual.height <= 0)
        return null;
    const left = Math.max(desired.x, actual.x);
    const top = Math.max(desired.y, actual.y);
    const right = Math.min(desired.x + desired.width, actual.x + actual.width);
    const bottom = Math.min(desired.y + desired.height, actual.y + actual.height);
    if (right <= left || bottom <= top) return null;
    return {x: left - desired.x, y: top - desired.y,
            width: right - left, height: bottom - top,
            exact: desired.x === actual.x && desired.y === actual.y
                   && desired.width === actual.width
                   && desired.height === actual.height};
}


// If a compositor/client preserves a smaller OS-window size, center that
// exact measured actor inside the desired viewport. Never assume the resize
// was applied; do not center an oversized or off-output actor.
function centeredPosition(desired, actual) {
    if (!desired || !actual)
        return null;
    const values = [desired.x, desired.y, desired.width, desired.height,
                    actual.x, actual.y, actual.width, actual.height];
    if (!values.every(function(v) {
        return typeof v === "number" && isFinite(v);
    }) || desired.width <= 0 || desired.height <= 0
       || actual.width <= 0 || actual.height <= 0
       || actual.width > desired.width || actual.height > desired.height)
        return null;
    return {
        x: Math.round(desired.x + (desired.width - actual.width) / 2),
        y: Math.round(desired.y + (desired.height - actual.height) / 2)
    };
}


// Sway rect is the OUTER container. Kitty's visible surface may occupy a
// smaller window_rect inside it, even after compositor resize succeeds.
// The latter is relative to rect (see sway-ipc GET_TREE). Distinguish
// painted client pixels from the frame so the alpha cutout and centering
// are not mistaken for the outer box.
function observedContentWindow(tree, appId) {
    const outer = observedWindow(tree, appId);
    if (!outer)
        return null;
    function locate(node) {
        if (!node || typeof node !== "object") return null;
        if (node.app_id === appId) return node;
        const children = []
            .concat(Array.isArray(node.nodes) ? node.nodes : [])
            .concat(Array.isArray(node.floating_nodes) ? node.floating_nodes : []);
        for (let i = 0; i < children.length; ++i) {
            const match = locate(children[i]);
            if (match) return match;
        }
        return null;
    }
    const actor = locate(tree);
    const window = actor ? actor.window_rect : null;
    if (!window)
        return outer;
    const values = [window.x, window.y, window.width, window.height];
    if (!values.every(function(v) {
        return typeof v === "number" && isFinite(v);
    }) || window.x < 0 || window.y < 0
        || window.width <= 0 || window.height <= 0
        || window.x + window.width > outer.width + 1
        || window.y + window.height > outer.height + 1)
        return outer;
    return {x: outer.x + window.x, y: outer.y + window.y,
            width: window.width, height: window.height};
}


// A zero-exclusive-zone layer-shell panel is offset by Sway's reserved top
// area. get_workspaces includes both that region and ordinary client gaps.
// Subtract only the configured gaps to obtain the exclusive top displacement.
function parseSwayTopGaps(configText) {
    if (typeof configText !== "string") return null;
    let inner = null, outer = 0, top = null;
    const lines = configText.split(/\r?\n/);
    for (let i = 0; i < lines.length; ++i) {
        const match = lines[i].match(
            /^\s*gaps\s+(inner|outer|top)\s+(\d+)(?:px)?\s*(?:#.*)?$/
        );
        if (!match) continue;
        const n = Number(match[2]);
        if (!isFinite(n) || n < 0) return null;
        if (match[1] === "inner") inner = n;
        if (match[1] === "outer") outer = n;
        if (match[1] === "top") top = n;
    }
    // Without actual gap data, never guess an exclusive-zone offset.
    if (inner === null) return null;
    return {inner: inner, top: top === null ? outer : top};
}

function reservedTopInset(outputs, workspaces, outputName, gaps) {
    if (!Array.isArray(outputs) || !Array.isArray(workspaces)
            || typeof outputName !== "string" || !outputName
            || !gaps || !isFinite(gaps.inner) || !isFinite(gaps.top)
            || gaps.inner < 0 || gaps.top < 0)
        return null;
    const output = outputs.find(function(o) {
        return o && o.name === outputName && o.active === true;
    });
    const workspace = workspaces.find(function(w) {
        return w && w.output === outputName && w.visible === true;
    });
    if (!output || !workspace || !output.rect || !workspace.rect)
        return null;
    const o = output.rect, w = workspace.rect;
    if (![o.x, o.y, o.width, o.height, w.x, w.y, w.width, w.height]
            .every(function(n) { return typeof n === "number" && isFinite(n); })
            || o.width <= 0 || o.height <= 0 || w.width <= 0 || w.height <= 0
            || w.x < o.x || w.y < o.y || w.x + w.width > o.x + o.width + 1
            || w.y + w.height > o.y + o.height + 1)
        return null;
    const exclusive = w.y - o.y - gaps.inner - gaps.top;
    if (exclusive < 0 || exclusive > o.height)
        return null;
    return Math.round(exclusive);
}
