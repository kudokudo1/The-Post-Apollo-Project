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
