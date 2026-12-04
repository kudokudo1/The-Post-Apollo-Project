// R1c: explicit Markdown source transformations. No persistence or rich metadata.
.pragma library
function edit(source,start,end,action,limit) {
    if (typeof source!=="string" || !Number.isInteger(start) || !Number.isInteger(end) ||
        start<0 || end<start || end>source.length || !Number.isInteger(limit) || source.length>limit) return null
    function boundary(n) {
        return !(n>0 && n<source.length && /[\uD800-\uDBFF]/.test(source[n-1]) && /[\uDC00-\uDFFF]/.test(source[n]))
    }
    if (!boundary(start) || !boundary(end)) return null
    const selected=source.slice(start,end)
    let from=start,to=end,replacement="",selectionStart=start,selectionEnd=start
    if (action==="bold" || action==="italic" || action==="code") {
        const mark=action==="bold"?"**":action==="italic"?"*":"`"
        if (/\r|\n/.test(selected) || (action==="code" && selected.includes("`"))) return null
        if (selected.length && source.slice(start-mark.length,start)===mark && source.slice(end,end+mark.length)===mark &&
            !(action==="italic" && (source[start-2]==="*" || source[end+1]==="*"))) {
            from=start-mark.length;to=end+mark.length;replacement=selected
            selectionStart=from;selectionEnd=from+selected.length
        } else {
            replacement=mark+selected+mark
            selectionStart=start+mark.length;selectionEnd=selectionStart+selected.length
        }
    } else if (action==="heading" || action==="task" || action==="bullet") {
        from=start===0?0:source.lastIndexOf("\n",start-1)+1
        const last=end>start && source[end-1]==="\n"?end-1:end
        const newline=source.indexOf("\n",last)
        to=newline<0?source.length:newline
        const old=source.slice(from,to)
        // Avoid silently changing nested lists, fenced code, or existing other block types.
        if (old.split("\n").some(l=>/^\s/.test(l) || /^\s*(?:`{3,}|~{3,}|>|<)/.test(l))) return null
        const prefix=action==="heading"?"## ":action==="task"?"- [ ] ":"- "
        const lines=old.split("\n")
        const all=lines.every(l=>l.startsWith(prefix))
        if (!all && lines.some(l=>/^(?:#{1,6} |[-+*] |\d+[.)] )/.test(l))) return null
        if (action==="bullet" && lines.some(l=>/^[-] \[[ xX]\]/.test(l))) return null
        replacement=lines.map(l=>all?l.slice(prefix.length):prefix+l).join("\n")
        selectionStart=from;selectionEnd=from+replacement.length
        if (start===end) selectionStart=selectionEnd=from+replacement.length
    } else return null
    // Conservative fence admission: reject any operation in or touching a fenced block.
    if (source.split("\n").some(l=>/^\s*</.test(l) || /^(?:\s*>.*| {4,}|\t+|\s*[-+*]\s+|\s*\d+[.)]\s+)(?:`{3,}|~{3,})/.test(l))) return null
    let fence=null,offset=0
    for (const line of source.split("\n")) {
        const f=/^\s*(`{3,}|~{3,})(.*)$/.exec(line)
        const inside=fence!==null || f!==null
        const lineEnd=offset+line.length
        if (inside && from<=lineEnd && to>=offset) return null
        if (f) {
            if (!fence) fence={ch:f[1][0],n:f[1].length}
            else if (f[1][0]===fence.ch && f[1].length>=fence.n && /^\s*$/.test(f[2])) fence=null
        }
        offset=lineEnd+1
    }
    const next=source.slice(0,from)+replacement+source.slice(to)
    if (next.length>limit) return null
    return {from:from,to:to,replacement:replacement,start:selectionStart,end:selectionEnd,source:next}
}
