.pragma library

var maxFolders = 12;
var maxBatchEntries = 10000;
var maxBatchMs = 5000;
var maxFolderEntries = 3000;
var maxFolderMs = 1200;
// Immediate counts have a per-batch bound, not a lifetime directory quota.
var maxCountFolders = 12;
var maxCountBatchEntries = 20000;
var maxCountBatchMs = 2000;
var maxCountFolderEntries = 10000;
var maxCountFolderMs = 600;
var maxCountCache = 512;

function ids(identity) {
    return Array.isArray(identity) && identity.length===2
        && identity.every(value=>typeof value==="string" && /^[0-9]+$/.test(value));
}
function changeNs(seconds) {
    const match=/^([0-9]{1,11})(?:\.([0-9]{1,9})0*)?$/.exec(seconds ?? "");
    if (!match) return "";
    return (match[1]+(match[2] ?? "").padEnd(9,"0")).replace(/^0+(?=[0-9])/,"");
}
function destination(row, parent) {
    if (!row || !row.isDir || row.isParent || row.kind!=="d" || !ids(row.identity)
            || typeof parent!=="string" || !parent.startsWith("/") || typeof row.name!=="string"
            || !row.name || row.name==="." || row.name===".." || /[\/\x00-\x1f]/.test(row.name)) return null;
    const path=(parent==="/" ? "" : parent)+"/"+row.name;
    const revision=changeNs(row.changeExact);
    return row.path===path && revision ? {path,name:row.name,identity:row.identity.slice(),revision} : null;
}
function key(row) {
    return row && ids(row.identity) ? JSON.stringify([row.path,row.identity[0],row.identity[1],row.revision ?? changeNs(row.changeExact)]) : "";
}
function list(rows, filter, sortMode, results) {
    const query=String(filter || "").trim().toLocaleLowerCase();
    const shown=rows.filter(row=>!row.isParent && (!query || String(row.name || "").toLocaleLowerCase().includes(query)));
    if (!sortMode) return shown;
    // Never compare an allocated folder total to apparent file length as
    // though those were one unit of ranking. Keep the existing folder group.
    function metric(row) {
        if (row.isDir) {
            const item=results[key(row)];
            return item?.state==="ready" ? item.bytes : null;
        }
        return row.kind==="f" && Number.isSafeInteger(row.sizeBytes) && row.sizeBytes>=0 ? row.sizeBytes : null;
    }
    return shown.sort((a,b)=>{
        if (a.isDir!==b.isDir) return a.isDir ? -1 : 1;
        const x=metric(a),y=metric(b);
        if (x===null && y!==null) return 1;
        if (x!==null && y===null) return -1;
        if (x!==null && y!==null && x!==y) return sortMode===1 ? y-x : x-y;
        return String(a.name).localeCompare(String(b.name));
    });
}
function measured(result, target, allowance) {
    if (!result || !target || result.path!==target.path || result.dev!==target.identity[0]
            || result.ino!==target.identity[1] || result.basis!=="allocated"
            || !["ready","partial","stale","error"].includes(result.state)
            || !Number.isSafeInteger(result.entries) || result.entries<0 || result.entries>allowance) return null;
    if (result.state==="stale" || result.state==="error") return {state:result.state,entries:result.entries};
    if (![result.bytes,result.files,result.folders].every(n=>Number.isSafeInteger(n) && n>=0)
            || typeof result.limited!=="boolean" || (result.state==="ready" && result.limited)) return null;
    return {state:result.state,entries:result.entries,bytes:result.bytes,files:result.files,folders:result.folders};
}
function storageLabel(bytes) {
    if (!Number.isSafeInteger(bytes) || bytes<0) return "";
    const units=["B","KiB","MiB","GiB","TiB","PiB"];
    let i=0,n=bytes;
    while (n>=1024 && i<units.length-1) {n/=1024;i++;}
    return (i===0 ? String(bytes) : n.toFixed(n>=10 ? 1 : 2))+" "+units[i];
}
function resultLabel(result, compact=false) {
    if (compact) {
        if (!result) return "NOT MEASURED";
        if (result.state === "stale") return "CHANGED";
        if (result.state === "error") return "UNAVAILABLE";
        return (result.state === "partial" ? "≥ " : "") + storageLabel(result.bytes);
    }
    if (!result) return "NOT MEASURED";
    if (result.state==="stale") return "FOLDER CHANGED";
    if (result.state==="error") return "COULD NOT MEASURE";
    return (result.state==="partial" ? "AT LEAST " : "")+storageLabel(result.bytes)+" ON DISK";
}

function counted(result,target,allowance) {
    if (!result || !target || result.path!==target.path || result.dev!==target.identity[0]
            || result.ino!==target.identity[1] || result.basis!=="immediate"
            || !["ready","partial","stale","error"].includes(result.state)
            || !Number.isSafeInteger(result.entries) || result.entries<0 || result.entries>allowance) return null;
    if (result.state==="stale" || result.state==="error") return {state:result.state,entries:result.entries};
    if (![result.items,result.folders].every(n=>Number.isSafeInteger(n)&&n>=0)
            || result.items!==result.entries || result.folders>result.items
            || typeof result.limited!=="boolean" || (result.state==="ready"&&result.limited)
            || (result.state==="partial"&&!result.limited)) return null;
    return {state:result.state,entries:result.entries,items:result.items,folders:result.folders};
}
function countLabel(result,compact=false) {
    if (!result) return "COUNTING…";
    if (result.state==="stale") return "COUNT CHANGED";
    if (result.state==="error") return "COUNT UNAVAILABLE";
    const prefix=result.state==="partial"?"≥":"";
    return prefix+result.items+(compact?" I":result.items===1?" ITEM":" ITEMS")+" / "+prefix+result.folders+(compact?" D":result.folders===1?" FOLDER":" FOLDERS");
}
// Use actual viewport geometry; no prefetch of hidden or offscreen folders.
function visibleCountCandidates(rows,parent,results,first,last,selected) {
    const visible=rows.slice(first,last);
    // Selected Details is visibly showing this exact row even if it was scrolled away.
    if (selected && destination(selected,parent) && !visible.some(row=>key(row)===key(selected)))
        visible.unshift(selected);
    return visible.filter(row=>!!destination(row,parent)&&!results[key(row)]).slice(0,maxCountFolders);
}
function rememberCount(results,k,value) {
    const next=Object.assign({},results,{[k]:value});
    const keys=Object.keys(next);
    for(let i=0;i<keys.length-maxCountCache;i++)delete next[keys[i]];
    return next;
}
