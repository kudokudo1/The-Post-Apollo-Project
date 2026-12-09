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
    } else if(action==="remove") {
        if(end<source.length) end++;
    } else return null;
    if(source.length-(end-start)+replacement.length>limit) return null;
    return {from:start,to:end,replacement:replacement};
}
