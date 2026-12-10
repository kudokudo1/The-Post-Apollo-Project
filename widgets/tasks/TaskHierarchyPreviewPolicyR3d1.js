.pragma library

// R3d.1: navigation only. Consumes projected rows, never a task writer.
function visibleRows(rows, collapsed) {
    if (!Array.isArray(rows) || rows.length > 400 || !Array.isArray(collapsed))
        return [];
    var result = [], ancestors = [], seen = Object.create(null);
    var closed = Object.create(null);
    for (var c = 0; c < collapsed.length; c++)
        closed[collapsed[c]] = true;
    for (var i = 0; i < rows.length; i++) {
        var row = rows[i];
        if (!row || typeof row.id !== "string" || seen[row.id]
                || !Number.isInteger(row.depth) || row.depth < 0 || row.depth > 8
                || row.depth > ancestors.length
                || (row.depth === 0 ? row.parentId !== null
                    : row.parentId !== ancestors[row.depth-1].id
                      || row.projectId !== ancestors[row.depth-1].projectId))
            return [];
        seen[row.id] = true;
        ancestors.length = row.depth;
        var hidden = ancestors.some(function(a) { return closed[a.id] === true; });
        if (!hidden) result.push(row);
        ancestors.push(row);
    }
    return result;
}
function hasChildren(rows,id) {
    return Array.isArray(rows) && rows.some(function(r) { return r.parentId === id; });
}
function toggle(rows,collapsed,id) {
    if (!hasChildren(rows,id)) return collapsed.slice();
    var out = collapsed.filter(function(x) { return x !== id; });
    if (out.length === collapsed.length) out.push(id);
    return out;
}
function selection(rows,collapsed,id) {
    var visible = visibleRows(rows,collapsed);
    var cursor = id;
    for (var i = 0; i <= 8 && cursor; i++) {
        if (visible.some(function(r) { return r.id === cursor; })) return cursor;
        var row = rows.find(function(r) { return r.id === cursor; });
        cursor = row ? row.parentId : null;
    }
    return "";
}
