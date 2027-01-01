.pragma library

function offer(kind, media, rect, output, cues=null, angle=0) {
    if (!output || typeof output.name !== "string" || !output.name || !media || !rect
            || ![output.width, output.height, rect.x, rect.y].every(Number.isFinite)) return null;
    let receipt, size;
    if (kind==="take" && media.kind==="take" && typeof media.ref==="string"
            && /^file:\/\/\/[^?#\u0000-\u001f]+\.wav$/i.test(media.ref)
            && typeof media.identity==="string" && media.identity) {
        receipt=Object.freeze({kind,uri:media.ref,identity:media.identity});
        size=media.diameter;
        if (size!==rect.width || size!==rect.height) return null;
    } else if (kind==="optical-written" && media.kind==="px9-data-cdr-written"
            && media.writtenReceipt?.kind===media.kind && media.ref===media.writtenReceipt.uri
            && media.identity===media.writtenReceipt.file_identity && typeof media.name==="string"
            && Array.isArray(cues) && cues.length===3 && cues.every(ms=>Number.isSafeInteger(ms)&&ms>=-1)) {
        const written=media.writtenReceipt;
        receipt=Object.freeze({kind,uri:media.ref,identity:media.identity,written,name:media.name,
            cues:Object.freeze(cues.slice())});
        size=media.diameter;
        if (size!==rect.width || size!==rect.height) return null;
    } else if(kind==="photo"&&media.kind==="shelf-file"&&/\.(png|jpe?g)$/i.test(media.name??"")
            &&media.shelfFile?.photo&&typeof media.shelfFile.path==="string"&&typeof media.shelfFile.folder==="string"
            &&typeof media.shelfFile.uri==="string"&&media.shelfFile.uri.startsWith("file:///")
            &&media.identity===media.shelfFile.identity&&/^[0-9]+:[0-9]+:[0-9]+:-?[0-9]+:-?[0-9]+$/.test(media.identity)
            &&Number.isFinite(angle)&&Math.abs(angle)<=360){
        const f=media.shelfFile;
        receipt=Object.freeze({kind,uri:f.uri,path:f.path,folder:f.folder,name:f.name,identity:f.identity,angle});
        size=media.diameter;if(size!==rect.width||size!==rect.height)return null;
    } else if (kind==="cassette" && typeof media.folder==="string" && media.folder.startsWith("/")
            && typeof media.desktopFolderIdentity==="string" && /^\d+:\d+:\d+$/.test(media.desktopFolderIdentity)) {
        receipt=Object.freeze({kind,folder:media.folder,identity:media.desktopFolderIdentity});
        size=media.scale;
        if (225.5*size!==rect.width || 132.5*size!==rect.height) return null;
    } else return null;
    if (!Number.isFinite(size) || size<=0 || rect.x<0 || rect.y<0
            || rect.x+rect.width>output.width || rect.y+rect.height>output.height) return null;
    return Object.freeze({receipt,size,pose:Object.freeze({output:output.name,
        screenWidth:output.width,screenHeight:output.height,x:rect.x,y:rect.y})});
}

function sameSource(a,b) {
    if (!a || !b || a.kind!==b.kind || a.identity!==b.identity || a.uri!==b.uri || a.folder!==b.folder) return false;
    if(a.kind==="photo")return a.path===b.path&&a.name===b.name;
    if (a.kind!=="optical-written") return true;
    const x=a.written,y=b.written;
    return !!x && !!y && a.name===b.name && x.blank?.instance===y.blank?.instance
        && x.blank?.stock_id===y.blank?.stock_id && ["uri","file_identity","source_identity","sha256","bytes","codec","format","kind"].every(k=>x[k]===y[k]);
}
function sameReceipt(a,b) {
    // Native Repeater modelData can expose nested arrays as QVariantList.
    // Compare each exact numeric slot, not JS Array's runtime type/methods.
    return sameSource(a,b) && (a.kind!=="photo"||a.angle===b.angle) && (a.kind!=="optical-written" || a.cues?.length===3 && b.cues?.length===3
        && [0,1,2].every(i=>Number.isSafeInteger(a.cues[i]) && a.cues[i]>=-1 && a.cues[i]===b.cues[i]));
}
function equalSavedRecord(result, offer) {
    if (!result || !offer || result.size!==offer.size) return false;
    const a=result.receipt, b=offer.receipt, p=result.pose, q=offer.pose;
    return !!p && !!q && sameReceipt(a,b) && p.output===q.output
        && p.screenWidth===q.screenWidth && p.screenHeight===q.screenHeight
        && p.x===q.x && p.y===q.y;
}
