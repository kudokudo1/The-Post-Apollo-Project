.pragma library
.import "SoulFolderPolicy.js" as Folders
// Export scopes are immutable value receipts, detached from the live document.
// Each capture is a bounded logical page, never editor/paper/guide pixels.
var MAX_PAGES=128
var MAX_SNAPSHOT_BYTES=33554432
function refuse(reason){return {ok:false,reason:reason};}
function copy(o){return JSON.parse(JSON.stringify(o));}
function dimensions(w,h){return Number.isInteger(w)&&Number.isInteger(h)&&w>=1&&h>=1&&w<=8192&&h<=8192&&w*h<=16777216;}
function artwork(l){return !!l&&Array.isArray(l.content)&&!["adjustment","perspective3d","ruler-frame"].includes(l.storageType)&&!l.content.some(m=>!!m.cmyk);}
function boardSnapshot(b,layers){
    // Export retains only renderer inputs, not unrelated histories, guide
    // network state or editable viewport state. Asset paths are the actual
    // admitted local archive-owned sources, never fetched by this policy.
    const v={id:b.id,width:b.width??b.size,height:b.height??b.size,layers:layers,layerFolders:b.layerFolders??[],assetSources:b.assetSources??{},metadata:b.metadata??null};
    if(b.printComposite)v.printComposite=b.printComposite;
    if(b.workingProfile)v.workingProfile=b.workingProfile;
    return copy(v);
}
function singleBoard(b,layers,source){
    const v=boardSnapshot(b,layers),assetIds=new Set();
    for(const m of source.content){if(m.kind==="image")assetIds.add(m.sha256);else if(m.kind==="rgba-tiled")for(const tile of m.tiles??[])assetIds.add(tile.sha256);}
    const admitted={};for(const key of Object.keys(v.assetSources))if(assetIds.has(key))admitted[key]=v.assetSources[key];v.assetSources=admitted;
    return v;
}
function visibleInk(b,l){return artwork(l)&&l.draftLayer!==true&&l.visible===true&&Folders.visible(b,l)&&Number.isInteger(l.opacity)&&l.opacity>=0&&l.opacity<=100;}
function singleLayer(b,layerId){
    if(!b||!Array.isArray(b.layers)||typeof layerId!=="string"||!dimensions(b.width??b.size,b.height??b.size))return refuse("SINGLE LAYER EXPORT // INVALID PAGE OR LAYER");
    const l=b.layers.find(v=>v.id===layerId);
    if(!visibleInk(b,l))return refuse("SELECT VISIBLE RGB ARTWORK // DRAFT, GUIDES AND ADJUSTMENTS ARE NOT STANDALONE ARTWORK");
    if(b.printComposite||b.metadata?.colorExpression==="CMYK")return refuse("SINGLE LAYER EXPORT // USE THE PROFILED CMYK EXPORT OWNER");
    const target=copy(l),ranks=b.layers.map(v=>v.id===layerId?target:{id:v.id,folderId:v.folderId??"",storageType:v.storageType??"",visible:v.visible,opacity:v.opacity,clipBaseId:v.clipBaseId??null});
    const scopeBoard=singleBoard(b,ranks,target),layer=scopeBoard.layers.find(v=>v.id===layerId);
    let clipMask=null,transparentClip=false;
    if(target.clipBaseId){
        const baseId=Folders.resolvedClip(b,l),base=b.layers.find(v=>v.id===baseId);
        // A hidden, draft, missing or truly empty clipping base suppresses
        // the visible target; never silently unclip or export base pigment.
        const group=baseId?.startsWith("folder-")?Folders.folderScope(b,baseId):null;
        if(group){
            // Keep rank records for hidden/draft members in the detached root
            // while rendering only admitted export artwork; do not include RGB.
            const groupLayers=group.layers.filter(v=>v.draftLayer!==true);
            const maskBoard=boardSnapshot(group.board,group.layers);delete maskBoard.printComposite;
            const assetIds=new Set();for(const l of groupLayers)for(const m of l.content??[]){if(m.kind==="image")assetIds.add(m.sha256);else if(m.kind==="rgba-tiled")for(const t of m.tiles??[])assetIds.add(t.sha256);}
            const admitted={};for(const key of Object.keys(maskBoard.assetSources))if(assetIds.has(key))admitted[key]=maskBoard.assetSources[key];maskBoard.assetSources=admitted;
            clipMask={board:maskBoard,layers:copy(groupLayers)};
        }
        else if(!visibleInk(b,base)||base.opacity===0||!base.content.length)transparentClip=true;
        else{
            const m=copy(base);delete m.folderId;delete m.clipBaseId;
            // Include base opacity, mask, style and Fill, but not ancestor
            // opacity again: the selected target already traverses its group.
            // Clip root's RGB is never included in the final export.
            const maskBoard=singleBoard(b,[m],m);maskBoard.layerFolders=[];delete maskBoard.printComposite;
            clipMask={board:maskBoard,layers:[m]};
        }
        delete target.clipBaseId;delete layer.clipBaseId;
    }
    const result={ok:true,scope:"single-layer",boardId:b.id,layerId:layerId,name:l.name,width:scopeBoard.width,height:scopeBoard.height,dpi:b.metadata?.dpi??96,board:scopeBoard,layers:[target],clipMask:clipMask,transparentClip:transparentClip};
    if(JSON.stringify(result).length>MAX_SNAPSHOT_BYTES)return refuse("EXPORT SNAPSHOT LIMIT");
    return result;
}
function pages(doc,ids){
    if(!doc||!Array.isArray(ids)||!ids.length||ids.length>MAX_PAGES||new Set(ids).size!==ids.length||!Array.isArray(doc.openBoardIds))return refuse("SELECT DISTINCT OPEN CANVASES");
    let size=0;const result=[];
    for(const id of ids){
        if(typeof id!=="string"||!doc.openBoardIds.includes(id))return refuse("CANVAS NO LONGER OPEN");
        const b=doc.board(id),w=doc.boardWidth(b),h=doc.boardHeight(b);
        if(!b||!dimensions(w,h))return refuse("EXPORT PAGE LIMITED TO 16M PIXELS // MAX SIDE 8192");
        const ls=doc.layerList(b);if(!Array.isArray(ls))return refuse("CANVAS ARTWORK UNAVAILABLE");
        const board=boardSnapshot(b,ls),page={ok:true,scope:"page",boardId:id,name:doc.label(id),width:w,height:h,dpi:b.metadata?.dpi??96,board:board,layers:copy(ls),clipMask:null,transparentClip:false};
        size+=JSON.stringify(page).length;if(size>MAX_SNAPSHOT_BYTES)return refuse("EXPORT SNAPSHOT LIMIT");result.push(page);
    }
    return {ok:true,pages:result};
}
// Input bytes are actual straight RGBA captured from the shared renderer.
// Multiply alpha only: a clipping root never supplies pigment to this output.
function clipAlpha(target,base,blank=false){
    if(!target||!Number.isInteger(target.length)||target.length<4||target.length%4!==0||target.length>512*512*4||!blank&&(!base||base===target||base.length!==target.length))return false;
    for(let i=0;i<target.length;i+=4){
        const a=target[i+3];if(!Number.isInteger(a)||a<0||a>255)return false;
        const b=blank?0:base[i+3];if(!Number.isInteger(b)||b<0||b>255)return false;
    }
    for(let i=0;i<target.length;i+=4){target[i+3]=blank?0:Math.round(target[i+3]*base[i+3]/255);if(!target[i+3])target[i]=target[i+1]=target[i+2]=0;}
    return true;
}
