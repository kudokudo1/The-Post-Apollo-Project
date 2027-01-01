.pragma library

var maxFiles=128;
function spec(value){
    if(!value||!["extensions,mode,title","extensions,mode,startDirectory,title"].includes(Object.keys(value).sort().join(","))
       ||!["file","files","directory"].includes(value.mode)
       ||typeof value.title!=="string"||!value.title.length||value.title.length>120||/[\x00-\x1f\x7f]/.test(value.title)
       ||!Array.isArray(value.extensions)||value.extensions.length>64
       ||!value.extensions.every(x=>typeof x==="string"&&/^[a-z0-9][a-z0-9._+-]{0,23}$/.test(x))
       ||new Set(value.extensions).size!==value.extensions.length
       ||(value.startDirectory!==undefined&&value.startDirectory!==""&&!path(value.startDirectory)))return null;
    return Object.freeze({mode:value.mode,title:value.title,extensions:Object.freeze(value.extensions.slice()),startDirectory:value.startDirectory??""});
}
function path(value){
    return typeof value==="string"&&value.startsWith("/")&&value.length<=4096&&!/[\x00-\x1f\x7f]/.test(value)
        &&(value==="/"||value.slice(1).split("/").every(p=>!!p&&p!=="."&&p!==".."));
}
function ids(value){return Array.isArray(value)&&value.length===2&&value.every(v=>typeof v==="string"&&/^[0-9]+$/.test(v));}
function visible(value,row){
    if(!row)return false;
    if(row.isDir)return true;
    if(value.mode==="directory"||row.kind!=="f"||row.isParent)return false;
    return !value.extensions.length||value.extensions.some(ext=>String(row.name).toLowerCase().endsWith("."+ext));
}
function file(value,row,folder){
    return value.mode!=="directory"&&visible(value,row)&&!row.isDir&&row.kind==="f"&&path(row.path)
        &&row.path===(folder==="/"?"/":folder+"/")+row.name&&ids(row.identity)
        &&typeof row.modifiedExact==="string"&&!!row.modifiedExact&&typeof row.changeExact==="string"&&!!row.changeExact;
}
function url(value){
    if(!path(value))return null;
    try{const output="file://"+value.split("/").map(encodeURIComponent).join("/");
        return output.length<=4096?output:null;}catch(_){return null;}
}
function selection(value,provider,rows){
    if(!spec(value)||!provider||provider.scanLoading||provider.scanError||provider.browseRowsDirectory!==provider.currentDir
       ||!path(provider.currentDir)||!Array.isArray(provider.entries)||!Array.isArray(rows))return null;
    if(value.mode==="directory"){
        const selected=url(provider.currentDir);
        return rows.length===0&&ids(provider.measuredDirectoryIdentity)&&selected?[selected]:null;
    }
    if(!rows.length||rows.length>(value.mode==="file"?1:maxFiles)||new Set(rows).size!==rows.length)return null;
    if(!rows.every(row=>provider.entries.includes(row)&&file(value,row,provider.currentDir)))return null;
    const out=rows.map(row=>url(row.path));
    return out.every(x=>!!x)&&new Set(out).size===out.length?out:null;
}
