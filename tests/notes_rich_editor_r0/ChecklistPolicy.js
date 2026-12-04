// R0c bounded synthetic Markdown checklist projection. Not a general Markdown parser.
// Offsets are JavaScript UTF-16 indices; exact source precondition prevents stale edits.
.pragma library
function project(source) {
    if (typeof source !== "string" || source.length > 65536) return []
    const rows = []
    let offset = 0, fence = null
    const lines = source.split("\n")
    for (let i = 0; i < lines.length; ++i) {
        const line = lines[i].replace(/\r$/, "")
        const f = /^ {0,3}(`{3,}|~{3,})(.*)$/.exec(line)
        if (fence) {
            if (f && f[1][0] === fence.ch && f[1].length >= fence.n && /^\s*$/.test(f[2])) fence = null
        } else if (f) {
            fence = {ch:f[1][0], n:f[1].length}
        } else {
            const m = /^( {0,3})([-+*]) +\[([ xX])\](?: +)(\S.*)$/.exec(line)
            const nested = /^( {4,})([-+*]) +\[([ xX])\](?: +)(\S.*)$/.exec(line)
            // Indented candidates are admitted only directly after a recognized list item
            // (or its admitted descendant); ambiguous indented code fails closed.
            const prior = rows.length ? rows[rows.length-1] : null
            const task = m || (nested && prior && prior.line === i-1 && nested[1].length > prior.indent ? nested : null)
            if (task) {
                const marker = offset + line.indexOf("[") + 1
                rows.push({offset:marker,line:i,indent:task[1].length,label:task[4],checked:task[3] !== " ",marker:task[3]})
            }
        }
        offset += lines[i].length + 1
    }
    return rows
}
function toggle(current, expected, offset, checked) {
    if (typeof current !== "string" || current !== expected || typeof checked !== "boolean" || !Number.isInteger(offset))
        return {ok:false,source:current}
    const row = project(current).find(r => r.offset === offset)
    if (!row) return {ok:false,source:current}
    if (row.checked === checked) return {ok:true,source:current}
    return {ok:true,source:current.slice(0,offset)+(checked?"x":" ")+current.slice(offset+1)}
}
