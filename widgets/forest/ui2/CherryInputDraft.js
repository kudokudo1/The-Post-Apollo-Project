// Exact text only. No filesystem reads, network, model or attachment grants.
// External extraction/transcription must return to the captured draft revision.
function bounded(text,limit) {
    if(typeof text!=="string" || text.length>limit || text.indexOf("\x00")>=0)return false;
    try{return encodeURIComponent(text).replace(/%[0-9a-fA-F]{2}|[^%]/g,"x").length<=limit;}
    catch(_){return false;}
}
function insert(source,expected,from,to,text,limit) {
    if(source!==expected || !bounded(source,limit) || !bounded(text,limit) ||
        !Number.isSafeInteger(from)||!Number.isSafeInteger(to)||from<0||to<from||to>source.length)return null;
    const result=source.slice(0,from)+text+source.slice(to);
    return bounded(result,limit)?result:null;
}
