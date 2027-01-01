.pragma library
// Initial authored animation cels are distinct editable drawings in the
// existing layer owner. No frame-duration/playback or timelapse conflation.
var MAX_CELS=64;
var DEFAULT_CELS=24;
function validCount(n){return Number.isInteger(n)&&n>=1&&n<=MAX_CELS;}
function layerIds(board){return board?.animation?.celIds??[];}
function isCel(board,id){return typeof id==="string"&&layerIds(board).includes(id);}
function activeIndex(board){return layerIds(board).indexOf(board?.animation?.activeCelId);}
function initial(count){
    if(!validCount(count))return null;
    const celIds=Array.from({length:count},(_,i)=>"layer-"+(i+1));
    return {version:1,celIds,activeCelId:celIds[0]};
}
function validBoard(board){
    if(!board||!("animation" in board))return true;
    const a=board.animation,layers=board.layers;
    if(!a||Object.keys(a).sort().join(",")!=="activeCelId,celIds,version"||a.version!==1||
        !Array.isArray(a.celIds)||!validCount(a.celIds.length)||!Array.isArray(layers)||
        !board.metadata||board.metadata.colorExpression==="CMYK"||board.printComposite)return false;
    if(!a.celIds.every(id=>typeof id==="string"&&/^layer-[1-9][0-9]{0,8}$/.test(id))||
        new Set(a.celIds).size!==a.celIds.length||!a.celIds.includes(a.activeCelId))return false;
    if(isCel(board,board.selectedLayerId)&&board.selectedLayerId!==a.activeCelId)return false;
    // Keep initial drawing slots identifiable and mutually exclusive.
    // Ordinary layer additions may be shared artwork, but cannot clip/link
    // a cel as a hidden dependent; no folder or guide pretends to be a cel.
    for(const id of a.celIds){
        const l=layers.find(v=>v.id===id);
        if(!l||l.visible!==(id===a.activeCelId)||l.folderId||l.clipBaseId||l.linkGroupId||
            l.referenceLayer===true||["adjustment","perspective3d","ruler-frame","file-object"].includes(l.storageType))return false;
    }
    return !layers.some(l=>l.clipBaseId&&a.celIds.includes(l.clipBaseId));
}
function select(record,id){
    if(!validBoard(record)||!isCel(record,id))return false;
    record.animation.activeCelId=id;
    for(const l of record.layers)if(isCel(record,l.id))l.visible=l.id===id;
    record.selectedLayerId=id;record.selectedFolderId="";return true;
}
