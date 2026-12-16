.pragma library

// Portable locator only: no permission, execution, absolute path or payload.
function encode(id, revision, blob, line) {
    if (typeof id !== "string" || id.length > 260 ||
        !/^Meta-Apollo-Logos(?:-Syntagma|-How-I-Think)?\/(?:[A-Za-z0-9_-][A-Za-z0-9_.-]*\/)*[A-Za-z0-9_-][A-Za-z0-9_.-]*\.md$/.test(id) ||
        typeof revision !== "string" || !/^[0-9a-f]{40}$/.test(revision) ||
        typeof blob !== "string" || !/^[0-9a-f]{40}$/.test(blob) ||
        !Number.isInteger(line) || line < 0 || line > 2097153) return "";
    return "knowledge:v1:" + id + "@" + revision + ":" + blob + (line ? "#L" + line : "");
}

function decode(value) {
    if (typeof value !== "string" || value.length > 400) return null;
    const match = /^knowledge:v1:([^@]+)@([0-9a-f]{40}):([0-9a-f]{40})(?:#L([1-9][0-9]{0,6}))?$/.exec(value);
    if (!match) return null;
    const line = match[4] ? Number(match[4]) : 0;
    if (encode(match[1], match[2], match[3], line) !== value) return null;
    return {id: match[1], revision: match[2], blob: match[3], line: line};
}

function resolve(value, documents) {
    const ref = decode(value);
    if (!ref || !Array.isArray(documents)) return null;
    const matches = documents.filter(d => d && d.kind === "document" &&
        d.id === ref.id && d.revision === ref.revision && d.blob === ref.blob);
    return matches.length === 1 ? {document: matches[0], line: ref.line} : null;
}

// Explicit standalone reference lines only, not executable links or embedded URLs.
// Preserve source bytes; skip fenced examples, bound work and visible rows.
function noteReferences(body) {
    if (typeof body !== "string" || body.length > 65536) return [];
    const rows=[], seen=Object.create(null);
    let fence="", fenceLength=0;
    for (const line of body.split(/\r?\n/)) {
        const marker=/^ {0,3}(`{3,}|~{3,})(.*)$/.exec(line);
        if(marker) {
            if(!fence) { fence=marker[1][0]; fenceLength=marker[1].length; }
            else if(marker[1][0]===fence && marker[1].length>=fenceLength && !marker[2].trim()) { fence=""; fenceLength=0; }
            continue;
        }
        if(fence || /^ {4}|^\t/.test(line)) continue;
        const value=line.trim(), ref=decode(value);
        if(!ref||seen[value]) continue;
        seen[value]=true;
        rows.push({value:value,id:ref.id,revision:ref.revision,line:ref.line});
        if(rows.length>=16) break;
    }
    return rows;
}
