// Presentation contract only. No filesystem, network or persistence operations.
.pragma library
function segments(source, tasks) {
    if (typeof source !== "string" || source.length > 65536) return null
    const lines=source.split("\n")
    if (lines.some(l=>/^\s*</.test(l) || /^(?:\s*>.*| {4,}|\t+|\s*[-+*]\s+|\s*\d+[.)]\s+)(?:\x60{3,}|~{3,})/.test(l))) return null
    const rows=tasks.slice()
    let offset=0,fence=null,count=0
    for (const line of lines) {
        const f=/^ {0,3}(\x60{3,}|~{3,})(.*)$/.exec(line)
        if (fence) {
            if(f && f[1][0]===fence[0] && f[1].length>=fence.length && !f[2].trim()) fence=null
        } else if(f) fence=f[1]
        else {
            const m=/^!\[([^\[\]\r\n]{0,120})\]\((asset:[0-9a-f]{64}\.(?:png|svg))(?: "pa-layout:(25|50|75|100):(left|center|right)")?\)\r?$/.exec(line)
            if(m) {
                if(++count>32) return null
                rows.push({kind:"attachment",start:offset,end:offset+line.length,label:m[1],ref:m[2],widthPercent:m[3]?Number(m[3]):100,alignment:m[4]||"center"})
            }
        }
        offset+=line.length+1
    }
    rows.sort((a,b)=>a.start-b.start)
    let start=0,out=[]
    for(const row of rows) {
        if(row.start<start) return null
        if(row.start>start) out.push({kind:"text",text:source.slice(start,row.start)})
        out.push(row.kind==="attachment"?row:{kind:"task",task:row})
        start=row.end+1
    }
    if(start<source.length) out.push({kind:"text",text:source.slice(start)})
    return out
}
