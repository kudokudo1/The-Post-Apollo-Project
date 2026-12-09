// R1b bounded interactive Markdown subset. Unsupported or ambiguous contexts
// remain inert in the existing preview. Offsets use JS UTF-16 source units.
.pragma library
function project(source) {
    if (typeof source !== "string" || source.length > 65536) return []
    const rows = []
    let offset = 0, fence = null, prior = null
    const lines = source.split("\n")
    // Avoid guessing list semantics in raw HTML, quoted/container fences,
    // or indented fences. Preserve the complete existing preview instead.
    if (lines.some(l => /^\s*</.test(l) || /^(?:\s*>.*| {4,}|	+|\s*[-+*]\s+|\s*\d+[.)]\s+)(?:`{3,}|~{3,})/.test(l))) return []
    for (let i = 0; i < lines.length; ++i) {
        const line = lines[i].replace(/\r$/, "")
        const f = /^ {0,3}(`{3,}|~{3,})(.*)$/.exec(line)
        if (fence) {
            if (f && f[1][0] === fence.ch && f[1].length >= fence.n && /^\s*$/.test(f[2])) fence = null
            prior = null
        } else if (f) {
            fence = {ch:f[1][0],n:f[1].length}
            prior = null
        } else {
            const m = /^( *)([-+*]) +\[([ xX])\] +(\S.*)$/.exec(line)
            // Only simple bullets and immediate descendants of admitted tasks.
            // Do not infer indented code or continuation-list semantics.
            if (m && (m[1].length === 0 || (prior && prior.line === i-1 && m[1].length >= 2 && m[1].length <= 3))) {
                const marker = offset + line.indexOf("[") + 1
                prior = {offset:marker,line:i,indent:m[1].length,label:m[4],checked:m[3]!==" ",start:offset,end:offset+lines[i].length}
                rows.push(prior)
                if (rows.length > 128) return []
            } else prior = null
        }
        offset += lines[i].length+1
    }
    return rows
}
function segments(source) {
    const tasks = project(source)
    if (!tasks.length) return []
    const out = []
    let start = 0
    for (const task of tasks) {
        if (task.start > start) out.push({kind:"text",start:start,end:task.start,text:source.slice(start,task.start)})
        out.push({kind:"task",task:task})
        start = task.end+1
    }
    if (start < source.length) out.push({kind:"text",start:start,end:source.length,text:source.slice(start)})
    return out
}
function toggle(current,expected,offset,checked) {
    if (typeof current !== "string" || current !== expected || typeof checked !== "boolean" || !Number.isInteger(offset)) return null
    const row = project(current).find(r=>r.offset===offset)
    if (!row) return null
    if (row.checked === checked) return current
    return current.slice(0,offset)+(checked?"x":" ")+current.slice(offset+1)
}
