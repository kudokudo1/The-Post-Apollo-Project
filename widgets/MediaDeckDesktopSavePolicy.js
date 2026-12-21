.pragma library

function offer(kind, media, rect, output) {
    if (!output || typeof output.name !== "string" || !output.name || !media || !rect
            || ![output.width, output.height, rect.x, rect.y].every(Number.isFinite)) return null;
    let receipt, size;
    if (kind==="take" && media.kind==="take" && typeof media.ref==="string"
            && /^file:\/\/\/[^?#\u0000-\u001f]+\.wav$/i.test(media.ref)
            && typeof media.identity==="string" && media.identity) {
        receipt=Object.freeze({kind,uri:media.ref,identity:media.identity});
        size=media.diameter;
        if (size!==rect.width || size!==rect.height) return null;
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

function equalSavedRecord(result, offer) {
    if (!result || !offer || result.size!==offer.size) return false;
    const a=result.receipt, b=offer.receipt, p=result.pose, q=offer.pose;
    return !!a && !!b && !!p && !!q && a.kind===b.kind && a.identity===b.identity
        && a.uri===b.uri && a.folder===b.folder && p.output===q.output
        && p.screenWidth===q.screenWidth && p.screenHeight===q.screenHeight
        && p.x===q.x && p.y===q.y;
}
