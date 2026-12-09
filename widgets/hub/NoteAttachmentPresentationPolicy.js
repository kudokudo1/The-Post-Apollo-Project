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
        if(row.start>start) out.push({kind:"text",start:start,end:row.start,text:source.slice(start,row.start)})
        out.push(row.kind==="attachment"?row:{kind:"task",task:row})
        start=row.end+1
    }
    if(start<source.length) out.push({kind:"text",start:start,end:source.length,text:source.slice(start)})
    return out
}

// Replace an exact projected text range, not the entire visual document.
// Keep protected occurrences outside that range byte-for-byte intact.
// Text sections use Markdown; formatted rendering is never parsed back.
function textEdit(source,expected,start,end,replacement,tasks,limit) {
    if(typeof source!=="string" || source!==expected || source.length>65536 ||
       !Number.isInteger(start) || !Number.isInteger(end) || start<0 || end<start || end>source.length ||
       typeof replacement!=="string" || !Number.isInteger(limit) || limit<1 ||
       /[\x00-\x08\x0b\x0c\x0e-\x1f\x7f]/.test(replacement)) return null;
    const projected=segments(source,tasks);
    if(projected===null) return null;
    const rows=projected.length?projected:[{kind:"text",start:0,end:0,text:""}];
    const row=rows.find(r=>r.kind==="text" && r.start===start && r.end===end);
    if(!row) return null;
    // A following image/task must stay on its own line.
    if(end<source.length && replacement.length && !replacement.endsWith("\n")) return null;
    if(start===end && end<source.length) return null;
    const next=source.slice(0,start)+replacement+source.slice(end);
    if(next.length>Math.min(65536,limit)) return null;
    // Avoid accidentally hiding another section with an open code fence or
    // introducing/removing attachment references through a visual text edit.
    const refs=s=>(s.match(/asset:[0-9a-f]{64}\.(?:png|svg)/g)||[]).join("\n");
    if(refs(source)!==refs(next)) return null;
    const after=segments(next,[]);
    if(after===null) return null;
    const beforeImages=projected.filter(r=>r.kind==="attachment").map(r=>source.slice(r.start,r.end));
    const afterImages=after.filter(r=>r.kind==="attachment").map(r=>next.slice(r.start,r.end));
    if(JSON.stringify(beforeImages)!==JSON.stringify(afterImages)) return null;
    // Do not introduce an unclosed fence, even in an image-free document.
    let fence=null;
    for(const line of next.split("\n")) {
        const f=/^ {0,3}(\x60{3,}|~{3,})(.*)$/.exec(line);
        if(fence) {if(f && f[1][0]===fence[0] && f[1].length>=fence.length && !f[2].trim()) fence=null;}
        else if(f) fence=f[1];
    }
    if(fence) return null;
    return {from:start,to:end,replacement:replacement};
}
