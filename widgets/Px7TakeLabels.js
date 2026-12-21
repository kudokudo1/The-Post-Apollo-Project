.pragma library

function exactKey(ref, identity, takes, verified) {
    return typeof ref === "string" && /^file:\/\/\/[^?#\u0000-\u001f]+\.wav$/i.test(ref)
        && typeof identity === "string" && /^[0-9]+(?::[0-9]+){4}$/.test(identity)
        && takes.includes(ref) && verified?.[ref] === identity ? identity : "";
}

function clean(value) {
    if (typeof value !== "string" || /[\u0000-\u001f\u007f-\u009f\u2028-\u202e\u2066-\u2069]/.test(value))
        return null;
    const title = value.trim();
    return Array.from(title).length <= 72 ? title : null;
}

function decode(text) {
    if (typeof text !== "string" || text.length > 512 * 1024) return null;
    let parsed;
    try { parsed = JSON.parse(text); }
    catch (_) { return null; }
    if (parsed?.version !== 1 || !parsed.labels || typeof parsed.labels !== "object"
            || Array.isArray(parsed.labels)) return null;
    const rows = Object.entries(parsed.labels);
    if (rows.length > 2048) return null;
    const labels = {};
    for (const [identity,title] of rows) {
        if (!/^[0-9]+(?::[0-9]+){4}$/.test(identity) || !title || clean(title) !== title) return null;
        labels[identity] = title;
    }
    return labels;
}

function update(labels,key,input) {
    const title=clean(input);
    if (!/^[0-9]+(?::[0-9]+){4}$/.test(key) || title === null
            || title && !(key in labels) && Object.keys(labels).length >= 2048) return null;
    const next=Object.assign({},labels);
    if (title) next[key]=title;
    else delete next[key];
    return next;
}
