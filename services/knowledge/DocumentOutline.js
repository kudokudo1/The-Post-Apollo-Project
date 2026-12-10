.pragma library

// Revision-local outline of the verified source. Offsets are UTF-16, matching
// QML TextEdit. No source writes, network, HTML, or cross-document indexing.
function outline(body) {
    const result = {rows: [], truncated: false};
    if (typeof body !== "string" || body.length > 2097152) return result;
    const lines = body.split("\n");
    const parents = [];
    let offset = 0, fence = "", fenceLength = 0;
    let frontmatter = lines[0] === "---" || lines[0] === "---\r";
    for (let i = 0; i < lines.length; ++i) {
        const raw = lines[i], start = offset;
        offset += raw.length + 1;
        const line = raw.replace(/\r$/, "");
        if (frontmatter) {
            if (i > 0 && /^(---|\.\.\.)$/.test(line)) frontmatter = false;
            continue;
        }
        const marker = /^ {0,3}(\x60{3,}|~{3,})(.*)$/.exec(line);
        if (marker) {
            const ch = marker[1][0];
            if (!fence) {
                fence = ch; fenceLength = marker[1].length;
            } else if (ch === fence && marker[1].length >= fenceLength && /^\s*$/.test(marker[2])) {
                fence = ""; fenceLength = 0;
            }
            continue;
        }
        if (fence) continue;
        const match = /^ {0,3}(#{1,6})[ \t]+(.+)$/.exec(line);
        if (!match) continue;
        const title = match[2].replace(/[ \t]+#+[ \t]*$/, "").trim();
        if (!title) continue;
        if (result.rows.length >= 512) { result.truncated = true; break; }
        const level = match[1].length;
        while (parents.length && parents[parents.length - 1].level >= level) parents.pop();
        const row = {level: level, depth: parents.length, parent: parents.length ? parents[parents.length - 1].line : 0,
                     line: i + 1, offset: start, title: title.slice(0, 240)};
        result.rows.push(row);
        parents.push(row);
    }
    return result;
}
