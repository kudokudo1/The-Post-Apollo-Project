.pragma library
// Append a standalone image reference without replacing selected text.
// The exact draft snapshot must still match when the import completes.
function insert(source,expected,ref,label,limit) {
    if(typeof source!=="string" || source!==expected || typeof ref!=="string" ||
       !/^asset:[0-9a-f]{64}\.(png|svg)$/.test(ref) || typeof label!=="string" ||
       !Number.isInteger(limit) || limit<1 || limit>1048576) return null;
    const safe=label.replace(/[\[\]\\\r\n\x00-\x1f\x7f]/g," ").trim().slice(0,120)||"Image";
    // Reject ambiguous contexts rather than inserting inside an open fence.
    let fence=null;
    for(const line of source.split("\n")) {
        const m=/^ {0,3}(\x60{3,}|~{3,})(.*)$/.exec(line);
        if(fence) {if(m && m[1][0]===fence[0] && m[1].length>=fence.length && !m[2].trim()) fence=null;}
        else if(m) fence=m[1];
        else if(/^\s*</.test(line)) return null;
    }
    if(fence) return null;
    const suffix=(source.length?(source.endsWith("\n\n")?"":source.endsWith("\n")?"\n":"\n\n"):"")+"!["+safe+"]("+ref+")\n";
    if(source.length+suffix.length>limit) return null;
    return {offset:source.length,text:suffix};
}

// Edit only one exact, standalone attachment occurrence in the detached draft.
// The caller must also confirm the current document and rendered context.
function edit(source,expected,start,end,ref,action,label,limit) {
    if(typeof source!=="string" || source!==expected || !Number.isInteger(start) || !Number.isInteger(end) ||
       start<0 || end<=start || end>source.length || !Number.isInteger(limit) || limit<1 || limit>1048576 ||
       source.length>limit || (start>0 && source[start-1]!=="\n") || (end<source.length && source[end]!=="\n")) return null;
    const line=source.slice(start,end);
    const m=/^!\[([^\[\]\r\n]{0,120})\]\((asset:[0-9a-f]{64}\.(?:png|svg))(?: "pa-layout:(25|50|75|100):(left|center|right)")?\)\r?$/.exec(line);
    if(!m || m[2]!==ref) return null;
    // Reject references inside fences or ambiguous raw HTML contexts.
    let fence=null;
    for(const row of source.slice(0,start).split("\n")) {
        const f=/^ {0,3}(\x60{3,}|~{3,})(.*)$/.exec(row);
        if(fence) {if(f && f[1][0]===fence[0] && f[1].length>=fence.length && !f[2].trim()) fence=null;}
        else if(f) fence=f[1];
        else if(/^\s*</.test(row)) return null;
    }
    if(fence) return null;
    let replacement="";
    if(action==="caption") {
        if(typeof label!=="string" || /[\[\]\\\r\n\x00-\x1f\x7f]/.test(label) || label.length>120) return null;
        replacement="!["+label.trim()+"]("+ref+(m[3]?' "pa-layout:'+m[3]+":"+m[4]+'"':"")+")"+(line.endsWith("\r")?"\r":"");
    } else if(action==="layout") {
        if(typeof label!=="string" || !/^(25|50|75|100):(left|center|right)$/.test(label)) return null;
        replacement="!["+m[1]+"]("+ref+(label==="100:center"?"":' "pa-layout:'+label+'"')+")"+(line.endsWith("\r")?"\r":"");
    } else if(action==="move") {
        return moveBlock(source,start,end,label);
    } else if(action==="remove") {
        if(end<source.length) end++;
    } else return null;
    if(source.length-(end-start)+replacement.length>limit) return null;
    return {from:start,to:end,replacement:replacement};
}

// First movement contract: swap a standalone image with a neighboring
// blank-line-delimited block. Refuse ambiguous Markdown rather than split it.
// Preserve exact block bytes and the separator, including CRLF.
function moveBlock(source,start,end,direction) {
    if(direction!=="up" && direction!=="down") return null;
    if(source.length>65536) return null;
    // Only uniform LF or CRLF documents; no bare CR.
    const eol=source.includes("\r\n")?"\r\n":"\n";
    if(source.replace(/\r\n/g,"").includes("\r") ||
       (eol==="\r\n" && source.replace(/\r\n/g,"").includes("\n"))) return null;
    const lines=source.split(eol),blocks=[];
    let offset=0,block=null,fenced=null;
    const attachment=/^!\[([^\[\]\r\n]{0,120})\]\((asset:[0-9a-f]{64}\.(?:png|svg))(?: "pa-layout:(25|50|75|100):(left|center|right)")?\)$/;
    for(const line of lines) {
        const fence=/^(\x60{3,}|~{3,})(.*)$/.exec(line);
        if(fenced) {
            block.end=offset+line.length;block.lines++;
            if(fence && fence[1][0]===fenced[0] && fence[1].length>=fenced.length && !fence[2].trim()) fenced=null;
        } else if(fence) {
            if(block || (fence[1][0]==="\x60" && fence[2].includes("\x60"))) return null;
            block={start:offset,end:offset+line.length,lines:1,kind:"fence"};
            fenced=fence[1];
        } else if(!line.trim()) {
            if(block) {blocks.push(block);block=null;}
        } else {
            // Closed top-level fences are opaque. Other structures must be
            // separated by blank lines; reject nested/ambiguous containers.
            if(block && block.kind==="fence") return null;
            if(/^\s*(?:[<>]|\[.*\]:)/.test(line) || /^\s+\S/.test(line) || /[<>]/.test(line)) return null;
            if(!block) block={start:offset,end:offset+line.length,lines:0};
            block.end=offset+line.length;block.lines++;
        }
        offset+=line.length+eol.length;
    }
    if(fenced) return null;
    if(block) blocks.push(block);
    for(const item of blocks) {
        if(item.kind==="fence") continue;
        const raw=source.slice(item.start,item.end), rows=raw.split(eol);
        if(attachment.test(raw)) continue;
        if(/!\[|asset:/.test(raw)) return null;
        const heading=/^#{1,6} \S/.test(raw) && rows.length===1;
        const list=rows.every(r=>/^(?:[-+*]|\d+[.)]) +\S/.test(r));
        const table=rows.length>=2 && rows.every(r=>/^\|.*\|$/.test(r)) && /^\|(?: *:?-{3,}:? *\|)+$/.test(rows[1]);
        const prose=rows.every(r=>! /^(?:[#|]|[-+*]\s|\d+[.)]\s|[-=_*]{3,}\s*$)/.test(r) && !/[|]/.test(r) && !/(?: {2,}|\\)$/.test(r));
        if(!heading && !list && !table && !prose) return null;
    }
    const imageEnd=end-(eol==="\r\n" && source[end-1]==="\r"?1:0);
    const i=blocks.findIndex(x=>x.start===start && x.end===imageEnd && x.lines===1);
    const j=i+(direction==="up"?-1:1);
    if(i<0 || j<0 || j>=blocks.length) return null;
    const left=blocks[Math.min(i,j)],right=blocks[Math.max(i,j)];
    const first=source.slice(left.start,left.end),second=source.slice(right.start,right.end);
    // Do not turn a previously inert reference into an active image.
    // Adjacent block may be another standalone image, or plain prose only.
    const neighbor=blocks[j],neighborText=source.slice(neighbor.start,neighbor.end);
    if(neighbor.kind!=="fence" && !attachment.test(neighborText) && /!\[|asset:/.test(neighborText)) return null;
    if(first===second) return null;
    return {from:left.start,to:right.end,replacement:second+source.slice(left.end,right.start)+first};
}

function resizePreset(initial,delta,available,alignment) {
    if(![25,50,75,100].includes(initial) || !Number.isFinite(delta) || !Number.isFinite(available) || available<=0 || !["left","center","right"].includes(alignment)) return null;
    const factor=alignment==="right"?-1:alignment==="center"?2:1;
    return Math.max(25,Math.min(100,Math.round((initial+factor*delta*100/available)/25)*25));
}
