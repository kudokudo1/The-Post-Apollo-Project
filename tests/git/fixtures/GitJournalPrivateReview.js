.pragma library

// Disposable read transport. The selector identifies this connection's
// current list snapshot; it is deliberately not an Undo credential.
function field(value, cap) { return typeof value === "string" ? value.slice(0, cap).replace(/[<>&\u0000-\u001f\u007f]/g, "?") : ""; }
function scalar(row) {
    return {id: field(row.id, 96), kind: field(row.kind, 56),
        status: field(row.status, 24), startedAt: field(row.startedAt, 35),
        undoState: field(row.undoState, 24), recoveryClass: field(row.recoveryClass, 32)};
}
function settle(head) {
    head = head || {};
    const text = field(head.head, 64);
    return {head: /^[a-f0-9]{40}([a-f0-9]{24})?$/i.test(text) ? text : "",
        branch: field(head.branch, 96)};
}
function browse(entries, repo, prefix) {
    const rows = [], slots = [];
    let total = 0;
    for (let index = 0; index < entries.length; ++index) {
        const item = entries[index];
        if (!item || item.repository !== repo) continue;
        ++total;
        if (rows.length >= 32 || typeof item.id !== "string" || !item.id || item.id.length > 96) continue;
        const row = scalar(item);
        row.sourceIndex = rows.length;
        row.key = prefix + ":" + rows.length;
        row.beforeHead = settle(item.before).head.slice(0, 12);
        row.afterHead = settle(item.after).head.slice(0, 12);
        rows.push(row);
        slots.push({index: index, exactId: item.id, record: item, key: row.key});
    }
    return {rows: rows, slots: slots, total: total};
}
function detail(row) {
    const record = scalar(row);
    record.before = settle(row.before);
    record.after = settle(row.after);
    // No free-text detail, commit messages, metadata, refs, patches,
    // change payloads, serializations, raw evidence, or execution grants.
    return record;
}
