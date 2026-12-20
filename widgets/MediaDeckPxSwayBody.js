.pragma library

// Read-only Sway IPC witness; no window selection from names alone and
// no operations on general windows. A bare chassis has no server-frame
// offset: refuse decorated or incompatible sizes instead of guessing.
function read(raw, pid, title, width, height) {
    if (typeof raw !== "string" || raw.length > 4000000 || !Number.isInteger(pid)
            || pid <= 0 || !title || width <= 0 || height <= 0) return null;
    let tree;
    try { tree = JSON.parse(raw); } catch (_) { return null; }
    const matches = [];
    function walk(node, output) {
        if (!node || typeof node !== "object") return;
        if (node.type === "output") output = node.name;
        if (node.name === title && node.pid === pid) {
            const r = node.rect;
            const g = node.geometry;
            const bare = (node.border === "none" || node.border === "csd")
                && r?.width === width && r?.height === height
                && g?.width === width && g?.height === height;
            matches.push(node.type === "floating_con" && node.visible === true
                && node.app_id === "org.quickshell" && output && bare
                && Number.isInteger(node.id) && Number.isFinite(r?.x) && Number.isFinite(r?.y)
                ? {id: node.id, output, x:r.x, y:r.y, width:r.width, height:r.height} : null);
        }
        for (const child of node.nodes ?? []) walk(child, output);
        for (const child of node.floating_nodes ?? []) walk(child, output);
    }
    walk(tree, null);
    return matches.length === 1 ? matches[0] : null;
}
