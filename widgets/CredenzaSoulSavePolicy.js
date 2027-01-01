.pragma library
// Pure first-party destination intent; backend independently pins and checks
// the chosen directory and publishes a new file without replacing a target.
var suffixes={png:".png",jpeg:".jpg",webp:".webp",svg:".svg",gif:".gif",markdown:".md",mp4:".mp4",tiff:".tiff"};
function generic(value){
    return value&&Object.keys(value).sort().join(",")==="format,kind,name,title"&&value.kind==="new"
        &&["markdown","mp4","tiff"].includes(value.format)&&typeof value.name==="string"&&value.name.length>0&&value.name.length<=96
        &&typeof value.title==="string"&&value.title.length>0&&value.title.length<=120&&!/[\x00-\x1f\x7f]/.test(value.title);
}
function spec(value){
    return generic(value)||value&&Object.keys(value).sort().join(",")==="background,format,name"
        && ["png","jpeg","webp","svg","gif","tiff"].includes(value.format)
        && ["paper","guide","alpha"].includes(value.background)
        && !(["jpeg","gif"].includes(value.format)&&value.background==="alpha")
        && typeof value.name==="string"&&value.name.length>0&&value.name.length<=48;
}
function proposed(value){
    if(!spec(value))return "";
    let name=value.name.replace(/[\\/:*?"<>|\x00-\x1f\x7f]/g,"_").replace(/^[. ]+|[. ]+$/g,"")||"Canvas";
    name=name.replace(generic(value)?/\.(md|markdown|mp4|tiff?)$/i:/\.(png|jpe?g|webp|svg|gif|tiff?)$/i,"")||"Canvas";
    return name+suffixes[value.format];
}
function filename(value,format){
    if(typeof value!=="string"||!Object.prototype.hasOwnProperty.call(suffixes,format))return "";
    const name=value.trim();
    if(!name||name==="."||name===".."||name.length>240||/[\\/\x00-\x1f\x7f]/.test(name))return "";
    const at=name.lastIndexOf("."),ext=at>0?name.slice(at).toLowerCase():"";
    if(ext&&ext!==suffixes[format]&&!(format==="jpeg"&&ext===".jpeg")&&!(format==="markdown"&&ext===".markdown")&&!(format==="tiff"&&ext===".tif"))return "";
    const complete=ext?name:name+suffixes[format];
    try{return complete.length<=240&&encodeURIComponent(complete).replace(/%[a-fA-F0-9]{2}/g,"x").length<=255?complete:"";}
    catch(_){return "";}
}
function folder(path){
    return typeof path==="string"&&path.startsWith("/")&&path.length<=4096&&!/[\x00-\x1f\x7f]/.test(path)
      && (path==="/"||path.slice(1).split("/").every(p=>!!p&&p!=="."&&p!==".."));
}
function ids(value){return Array.isArray(value)&&value.length===2&&value.every(v=>typeof v==="string"&&/^[0-9]+$/.test(v));}
function destination(value,name,provider){
    if(!spec(value)||!provider||provider.scanLoading||provider.scanError||provider.browseRowsDirectory!==provider.currentDir
       ||!folder(provider.currentDir)||!ids(provider.measuredDirectoryIdentity)||!Array.isArray(provider.entries))return null;
    const fn=filename(name,value.format);
    if(!fn||provider.entries.some(row=>!row.isParent&&row.name===fn))return null;
    return {folder:provider.currentDir,parent:provider.measuredDirectoryIdentity.slice(),name:fn};
}
