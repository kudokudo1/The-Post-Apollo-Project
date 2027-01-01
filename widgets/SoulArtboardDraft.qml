import "SoulFillLayerPolicy.js" as FillPaint
import "SoulPerspectiveLayerPolicy.js" as PerspectiveLayer
import "SoulRulerFramePolicy.js" as RulerFrame
import "SoulFileObjectPolicy.js" as FileObject
import "SoulHalftonePolicy.js" as Tone
import "SoulLayerLinkPolicy.js" as Links
import "SoulProtectAlphaPolicy.js" as Alpha
import "SoulCoverageLayerPolicy.js" as Coverage
import QtQuick
import "SoulLayerStylePolicy.js" as Style
import "SoulAdjustmentPolicy.js" as Adjustment
import "SoulPrintDocumentPolicy.js" as PrintDoc
import "SoulRgbaTilePolicy.js" as RgbaTile
import "SoulTiledAffinePolicy.js" as TiledAffine
import "../components"
import "SoulRegionPolicy.js" as Region
import "SoulSparseRegionPolicy.js" as Sparse
import "SoulSelectionMenuPolicy.js" as SelectionMenu
import "SoulLayerSelectionPolicy.js" as LayerSelection
import "SoulBlendPolicy.js" as Blend
import "SoulFolderPolicy.js" as Folders
import "SoulTextPolicy.js" as TextPolicy
import "SoulSelectionTransform.js" as Selection
import "SoulSelectionMesh.js" as Mesh
import "SoulStampBrushPolicy.js" as Stamp
import "SoulPixelBrushPolicy.js" as Pixel
import "SoulRasterEraserPolicy.js" as RasterEraser
import "SoulBrushDabPolicy.js" as Brush
import "SoulLogicalStrokePolicy.js" as Logical
import "SoulStrokeStabilizer.js" as Stabilizer
import "SoulPressureStroke.js" as Pressure
import "SoulBlendBrushPolicy.js" as Smudge
import "SoulTimelapsePolicy.js" as Timelapse
import "SoulCelPolicy.js" as Cels

// Session-owned logical document. Never allocate a bitmap proportional to
// document size. The camera is separate from the exact board geometry.
QtObject{
    id:doc
    readonly property int maxWorld:1000000
    readonly property int maxBoards:128
    readonly property real minZoom:1/4096
    readonly property real maxZoom:16
    property int documentWidth:960
    property int documentHeight:720
    property var boardIds:["square-1"]
    property var closedIds:[]
    readonly property var openBoardIds:boardIds.filter(id=>!closedIds.includes(id))
    property var boards:({"square-1":{id:"square-1",defaultCanvasNumber:1,x:420,y:300,size:120,skySeed:newSkySeed(),layers:[newLayer(1)],selectedLayerId:"layer-1",nextLayerId:2}})
    property string selectedId:"square-1"
    // Identity serial never resets. Only the suggested default display name
    // is user-resettable; closed documents remain in the used-name scan.
    property int nextId:2
    property int nextCanvasNumber:2
    readonly property string nextCanvasLabel:"Canvas "+unusedCanvasNumber(nextCanvasNumber)
    property var deleted:null
    property string notice:""
    property real zoom:1
    property int cameraRotation:0 // view only; increments of 30°
    property bool cameraMirrorY:false // screen-space top/bottom reflection, never artwork
    property bool cameraMirrorX:false // screen-space left/right reflection, never artwork
    property real cameraX:0
    property real cameraY:0
    property bool cameraReady:false
    property bool switchingCamera:false
    property int cameraRevision:0
    property var cameras:({})
    property var pendingStroke:null
    property var pendingPrint:null
    signal printStrokeRequested(var receipt)
    signal printStackRequested(var receipt)
    signal printStackResolved(int serial,bool ok,string reason)
    property var pendingPrintStack:null
    property bool rgbaTileEnabled:false
    property int rgbaTileSerial:0
    property var pendingRaster:null
    property var deferredStroke:null
    property var deferredStrokes:[]
    readonly property var tabletStrokePreviews:deferredStrokes.concat(deferredStroke?[deferredStroke]:[])
    onPendingRasterChanged:if(!pendingRaster&&tabletStrokePreviews.length)Qt.callLater(drainTabletStrokes)
    signal rasterMarkRequested(var receipt)
    property var pendingBlend:null
    property var mergeSelections:({})
    property string maskEditBoardId:""
    property string maskEditLayerId:""
    readonly property bool maskEditing:!!selectedBoard&&selectedBoard.id===maskEditBoardId&&maskTarget(selectedBoard)?.id===maskEditLayerId&&maskTarget(selectedBoard)?.mask?.enabled===true
    function maskTarget(b){return selectedFolder(b)??selectedLayer(b);}
    function maskTargetById(b,id){return folders(b).find(f=>f.id===id)??layerList(b).find(l=>l.id===id);}
    function maskTargetLocked(b,l){return !l||(l.id.startsWith("folder-")?Folders.folderLocked(b,l.id):Folders.locked(b,l));}
    function maskTargetVisible(b,l){return !!l&&(l.id.startsWith("folder-")?(Folders.folderPath(b,l.id)??[]).every(f=>f.visible!==false):Folders.visible(b,l));}
    property string maskOverlayBoardId:""
    property string maskOverlayId:""
    readonly property var activeMaskOverlay:selectedBoard?.id===maskOverlayBoardId?maskTargetById(selectedBoard,maskOverlayId)?.mask??null:null
    function toggleMaskOverlay(id){
        const b=selectedBoard,t=maskTargetById(b,id);if(!b||!t?.mask)return false;
        if(maskOverlayBoardId===b.id&&maskOverlayId===id){maskOverlayBoardId="";maskOverlayId="";return true;}
        maskOverlayBoardId=b.id;maskOverlayId=id;return true;
    }
    function chooseMaskThumbnail(id){
        const b=selectedBoard,t=maskTargetById(b,id);if(!b||!t?.mask||maskTargetLocked(b,t)||pendingStroke||pendingRaster||pendingGradient||pendingBlend||transformDraft)return false;
        if(!t.mask.enabled){notice="MASK DISABLED // SHIFT CLICK TO ENABLE";return false;}
        if(t.id.startsWith("folder-")?!chooseFolderRow(id):!chooseLayerRow(id))return false;
        maskEditBoardId=b.id;maskEditLayerId=id;notice="EDITING MASK // WHITE REVEALS · BLACK / ERASER HIDES";return true;
    }
    function leaveLayerMask(){maskEditBoardId="";maskEditLayerId="";return true;}
    readonly property var rowSelectionIds:(mergeSelections[selectedId]??[]).filter(id=>layerList(selectedBoard).some(l=>l.id===id)||folders(selectedBoard).some(f=>f.id===id))
    readonly property var mergeSelectionIds:rowSelectionIds.filter(id=>layerList(selectedBoard).some(l=>l.id===id))
    property var transformDraft:null
    readonly property bool transformActive:!!transformDraft&&transformSourceValid(transformDraft.receipt)
    readonly property var transformSelection:transformActive?transformDraft.selection:null
    readonly property int linkedLayerCount:linkedMembers(selectedBoard,selectedLayer(selectedBoard)).length
    onBoardsChanged:{if(transformDraft&&!transformSourceValid(transformDraft.receipt))transformDraft=null;if(pendingBlend&&!blendSourceValid(pendingBlend))pendingBlend=null;}
    onMergeSelectionsChanged:if((transformDraft?.multi||transformDraft?.tiled)&&!transformSourceValid(transformDraft.receipt))transformDraft=null
    onRegionHistoriesChanged:{if(transformDraft&&!transformSourceValid(transformDraft.receipt))transformDraft=null;if(pendingBlend&&!blendSourceValid(pendingBlend))pendingBlend=null;}
    property var selectionClipboard:null // private local artwork clipboard; no OS clipboard authority
    // Transient per-artboard/layer selectors; never exported as artwork.
    property var regionHistories:({})
    property real editSequence:0
    readonly property int maxRegionHistoryBytes:8388608
    readonly property var regionSelection:selectionHistory()?.current??null
    property var pendingLasso:null
    property var pendingGradient:null
    property var wandWitness:null
    signal tiledWandResampleRequested(var witness)
    function validRegionDimensions(w,h){return Number.isInteger(w)&&Number.isInteger(h)&&w>=1&&h>=1&&w<=maxWorld&&h<=maxWorld;}
    function regionSignature(board){return JSON.stringify([layerList(board),board?.layerFolders,board?.assetSources]);}
    property int wandTolerance:24
    property bool regionContiguous:true
    property bool regionSampleVisible:false
    property bool regionSampleReference:false
    readonly property string regionSourceMode:regionSampleReference?"reference":regionSampleVisible?"visible":"active"
    function setRegionSampleMode(mode){if(!["active","visible","reference"].includes(mode))return false;regionSampleReference=mode==="reference";regionSampleVisible=mode==="visible";return true;}
    property string regionOperation:"replace"
    readonly property var activeRegion:regionSelection?.boardId===selectedId&&regionSelection?.layerId===selectedLayer(selectedBoard)?.id&&regionSelection.width===boardWidth(selectedBoard)&&regionSelection.height===boardHeight(selectedBoard)?regionSelection:null
    onWandToleranceChanged:recomputeWand()
    onRegionContiguousChanged:recomputeWand()
    onRegionOperationChanged:recomputeWand()
    onRegionSampleVisibleChanged:{if(regionSampleVisible)regionSampleReference=false;wandWitness=null;}
    onRegionSampleReferenceChanged:{if(regionSampleReference)regionSampleVisible=false;wandWitness=null;}
    function regionKey(board=selectedBoard,layer=selectedLayer(board)){return board&&layer?board.id+"/"+layer.id:"";}
    function selectionHistory(){
        const b=selectedBoard,l=selectedLayer(b),h=regionHistories[regionKey(b,l)];
        return h&&h.width===boardWidth(b)&&h.height===boardHeight(b)?h:null;
    }
    function cancelRegionScratch(){pendingLasso=null;pendingGradient=null;wandWitness=null;}
    function clearRegion(){
        cancelRegionScratch();
        if(!activeRegion){notice="";return true;}
        return recordRegion(null);
    }
    function recordRegion(after){
        const b=selectedBoard,l=selectedLayer(b),key=regionKey(b,l);if(!key)return false;
        const prior=selectionHistory()??{boardId:b.id,layerId:l.id,width:boardWidth(b),height:boardHeight(b),current:null,undo:[],redo:[]};
        if(JSON.stringify(prior.current)===JSON.stringify(after))return true;
        const next=Object.assign({},regionHistories),h=Object.assign({},prior,{current:after,undo:prior.undo.concat([{before:prior.current,after:after,sequence:editSequence+1}]).slice(-32),redo:[]});
        next[key]=h;
        for(const other of Object.keys(next)){const r=next[other];if(other!==key&&r.boardId===b.id&&r.redo.length)next[other]=Object.assign({},r,{redo:[]});}
        // Bound retained masks and history globally. Drop oldest entries from
        // this scope only; if even its current+last edit cannot fit, refuse
        // rather than silently losing another layer's selection history.
        while(h.undo.length>1&&JSON.stringify(next).length>maxRegionHistoryBytes)h.undo.shift();
        if(JSON.stringify(next).length>maxRegionHistoryBytes){notice="SELECTION HISTORY LIMIT // CHANGE NOT RECORDED";return false;}
        editSequence++;regionHistories=next;
        const art=strokeHistories[b.id];
        if(art?.redo.length){const histories=Object.assign({},strokeHistories);histories[b.id]=Object.assign({},art,{redo:[]});strokeHistories=histories;}
        notice=after?after.pixels+" PIXELS SELECTED":"";return true;
    }
    function clearRegionRedos(boardId){
        const next=Object.assign({},regionHistories);let changed=false;
        for(const key of Object.keys(next)){const h=next[key];if(h.boardId===boardId&&h.redo.length){next[key]=Object.assign({},h,{redo:[]});changed=true;}}
        if(changed)regionHistories=next;
    }
    function boardRegionScopes(b=selectedBoard){
        return b?Object.keys(regionHistories).filter(key=>{
            const h=regionHistories[key];return h.boardId===b.id&&h.width===boardWidth(b)&&h.height===boardHeight(b);
        }):[];
    }
    function replayRegion(reverse,key=regionKey()){
        const b=selectedBoard,h=regionHistories[key],entries=reverse?h?.undo:h?.redo;
        if(!boardRegionScopes(b).includes(key)||!entries?.length||!layerList(b).some(l=>l.id===h.layerId))return false;
        const entry=entries[entries.length-1],expected=reverse?entry.after:entry.before,value=reverse?entry.before:entry.after;
        if(JSON.stringify(h.current)!==JSON.stringify(expected)){notice="SELECTION HISTORY CHANGED";return false;}
        if(selectedLayer(b)?.id!==h.layerId&&!selectLayer(h.layerId))return false;
        cancelRegionScratch();
        const next=Object.assign({},regionHistories),moved=Object.assign({},entry);
        if(reverse)moved.undoOrder=++editSequence;
        next[key]=Object.assign({},h,{current:value,undo:reverse?h.undo.slice(0,-1):h.undo.concat([moved]),redo:reverse?h.redo.concat([moved]):h.redo.slice(0,-1)});
        regionHistories=next;notice=value?value.pixels+" PIXELS SELECTED":"";return true;
    }
    // Both keyboard and History use the same board-scoped journal. The
    // actual per-layer mask is conserved, and replay selects its owner.
    function nextHistoryEntry(reverse,b=selectedBoard){
        if(!b)return null;
        const side=reverse?"undo":"redo",art=strokeHistories[b.id]?.[side];
        let best=art?.length?{entry:art[art.length-1],scope:""}:null;
        const order=e=>reverse?(e.sequence??0):(e.undoOrder??0);
        for(const scope of boardRegionScopes(b)){
            const entries=regionHistories[scope][side],entry=entries[entries.length-1];
            if(entry&&(!best||order(entry)>order(best.entry)))best={entry,scope};
        }
        return best;
    }
    function replayHistoryEntry(reverse){
        const next=nextHistoryEntry(reverse);
        if(!next)return false;
        return next.scope?replayRegion(reverse,next.scope):reverse?undoStroke():redoStroke();
    }
    function undoEdit(){if(pendingPrint)return cancelPrintStroke();if(transformDraft)return cancelTransform();return replayHistoryEntry(true);}
    function redoEdit(){if(pendingPrint)return cancelPrintStroke();if(transformDraft)return cancelTransform();return replayHistoryEntry(false);}
    function historyLabel(entry,scope){
        if(scope)return entry.after?"Selection · "+entry.after.pixels+" px":"Deselect";
        const labels={"layer-add":"Add layer","layer-solo":"Solo / restore layer visibility","layer-duplicate":"Duplicate layer","folder-duplicate":"Duplicate folder and contents","layer-properties":"Layer properties","folder-properties":"Folder properties","layer-delete":"Delete layer","layer-clear":"Clear layer pixels","folder-delete":"Delete folder and contents","folder-group":"New folder and group selection","folder-ungroup":"Ungroup layer folders","layer-move":"Move layer","layer-clip":entry.to?"Clip to layer":"Remove clipping","layer-mask":"Edit layer mask","layer-merge":"Merge / transfer layers","layer-flatten":"Flatten image","layer-guide":"Edit ruler / frame","layer-file-object":"Edit file object","layer-coverage-tint":"Coverage color","layer-reference":entry.on?"Reference layers on":"Reference layers off","halftone-recipe":"Halftone screen","layer-style":"Layer style","perspective-scene-add":"Add perspective stage and box","layer-perspective":"Transform perspective layer","layer-adjustment":"Edit adjustment","print-cmyk-edit":"CMYK separation edit","protect-alpha":entry.to?"Protect Alpha on":"Protect Alpha off","layer-link":entry.unlink?"Unlink layers":"Link layers","linked-move":"Move linked layers","text-edit":"Edit text","selection-transform":"Transform selection","raster-edit":"Raster edit"};
        if(entry.kind==="print-cmyk-edit"&&entry.tool)return "CMYK "+entry.tool+" stroke";
        if(entry.kind==="print-stack")return "CMYK "+entry.action;
        if(entry.kind==="rgba-tile-edit")return "Tiled raster "+entry.tool;
        if(entry.kind==="folder-blend")return "Folder blend mode";
        if(entry.kind==="paper-color")return "Paper color / visibility";
        if(labels[entry.kind])return labels[entry.kind];
        const mark=entry.mark;
        if(mark?.kind==="region-fill")return mark.paint?.kind==="gradient"?"Gradient":"Fill selection";
        if(mark?.kind==="text")return "Text";
        if(mark?.kind==="raster-cut"||mark?.kind==="raster-keep")return "Cut / mask artwork";
        const tool=mark?.tool;
        return tool?tool[0].toUpperCase()+tool.slice(1):"Artwork edit";
    }
    function historyTimeline(b=selectedBoard){
        if(!b)return {rows:[],current:-1,boardId:"",receipt:""};
        const before=[],after=[];
        function collect(history,scope){
            if(!history)return;
            for(const entry of history.undo)before.push({entry,scope});
            for(const entry of history.redo)after.push({entry,scope});
        }
        collect(strokeHistories[b.id],"");
        for(const scope of boardRegionScopes(b))collect(regionHistories[scope],scope);
        before.sort((a,z)=>a.entry.sequence-z.entry.sequence);
        after.sort((a,z)=>(z.entry.undoOrder??0)-(a.entry.undoOrder??0));
        const current=before.length,rows=[{key:0,label:"Earliest retained state",scope:"",current:current===0,future:false}];
        for(const item of before.concat(after)){
            const e=item.entry,at=rows.length;
            rows.push({key:e.sequence,label:historyLabel(e,item.scope),
                scope:item.scope?regionHistories[item.scope].layerId:e.layerId??e.layer?.id??"",
                current:at===current,future:at>current});
        }
        // Metadata-only stable token: never duplicate an artwork snapshot.
        const receipt=JSON.stringify([b.id,current,rows.map(r=>r.key)]);
        return {rows,current,boardId:b.id,receipt};
    }
    function jumpHistory(boardId,key,receipt){
        const t=historyTimeline();
        const target=t.rows.findIndex(r=>r.key===key);
        if(t.boardId!==boardId||t.receipt!==receipt||target<0){notice="HISTORY CHANGED // SELECT AGAIN";return false;}
        if(target===t.current)return true;
        if(pendingStroke||pendingPrint||pendingRaster||pendingLasso||pendingGradient||pendingBlend||transformDraft){notice="FINISH CURRENT ARTWORK EDIT FIRST";return false;}
        // One synchronous owner transaction. Roll back exact original references
        // on refusal (locked/changed source), never leave a half-jumped canvas.
        // No retained duplicate history and no new redo/branch semantics.
        const saved={boards:boards,art:strokeHistories,region:regionHistories,merge:mergeSelections,sequence:editSequence,
            maskBoard:maskEditBoardId,maskLayer:maskEditLayerId,wand:wandWitness};
        const backwards=target<t.current;
        for(let step=0;step<Math.abs(target-t.current);step++){
            if(!replayHistoryEntry(backwards)){
                boards=saved.boards;strokeHistories=saved.art;regionHistories=saved.region;mergeSelections=saved.merge;
                editSequence=saved.sequence;maskEditBoardId=saved.maskBoard;maskEditLayerId=saved.maskLayer;wandWitness=saved.wand;
                notice="HISTORY MOVE REFUSED // CANVAS UNCHANGED";return false;
            }
        }
        const result=historyTimeline();
        if(result.rows[result.current]?.key!==key){
            boards=saved.boards;strokeHistories=saved.art;regionHistories=saved.region;mergeSelections=saved.merge;
            editSequence=saved.sequence;maskEditBoardId=saved.maskBoard;maskEditLayerId=saved.maskLayer;wandWitness=saved.wand;
            notice="HISTORY DIVERGED // CANVAS UNCHANGED";return false;
        }
        notice="";return true;
    }
    function maskReceipt(result,operation,existing){
        const b=selectedBoard,l=selectedLayer(b);if(!b||!l||!result.ok){notice=result.reason??"REGION UNAVAILABLE";return false;}
        const w=boardWidth(b),h=boardHeight(b),combined=Sparse.combine(w,h,existing??[],result.runs,operation);
        if(!combined.ok){notice=combined.reason;return false;}
        return recordRegion({boardId:b.id,layerId:l.id,width:w,height:h,runs:combined.runs,pixels:combined.pixels,bounds:combined.bounds});
    }
    function beginLasso(x,y,addForGesture=false,operationOverride=""){
        const b=selectedBoard,l=selectedLayer(b);if(!b||!l||!validRegionDimensions(boardWidth(b),boardHeight(b))){notice="INVALID REGION BOARD";return false;}
        const p=strokePoint(x,y,b);if(!p)return false;
        const operation=["replace","add","subtract","intersect"].includes(operationOverride)?operationOverride:addForGesture===true?"add":regionOperation;
        wandWitness=null;pendingLasso={boardId:b.id,layerId:l.id,operation:operation,points:[p]};return true;
    }
    function beginShapeSelection(x,y,shape,operationOverride=""){
        if(pendingLasso||pendingStroke||pendingRaster||pendingGradient||pendingPrint||transformActive||!Sparse.selectionShapeValid(shape))return false;
        if(!beginLasso(x,y,false,operationOverride))return false;
        const q=pendingLasso,p=q.points[0];pendingLasso=Object.assign({},q,{shape:copy(shape),start:p,end:p});return true;
    }
    function appendShapeSelection(x,y){
        const b=selectedBoard,q=pendingLasso;if(!q?.shape||q.boardId!==b?.id||q.layerId!==selectedLayer(b)?.id)return false;
        const p=strokePoint(x,y,b);if(!p)return false;
        pendingLasso=Object.assign({},q,{end:p,points:Sparse.selectionShapeOutline(q.shape,q.start,p)});return true;
    }
    function appendLasso(x,y){const b=selectedBoard,q=pendingLasso;if(!q||q.shape||q.boardId!==b?.id||q.layerId!==selectedLayer(b)?.id)return false;const p=strokePoint(x,y,b);if(!p||q.points.length>=Region.MAX_VERTICES)return false;const last=q.points[q.points.length-1];if(Math.hypot(p[0]-last[0],p[1]-last[1])<.25)return true;const next=copy(q);next.points.push(p);pendingLasso=next;return true;}
    function finishLasso(){
        const q=pendingLasso,b=selectedBoard;pendingLasso=null;
        if(!q||q.boardId!==b?.id||q.layerId!==selectedLayer(b)?.id)return false;
        const w=boardWidth(b),h=boardHeight(b);
        return maskReceipt(q.shape?Sparse.shapeSelection(w,h,q.shape,q.start,q.end):Sparse.lasso(w,h,q.points),q.operation,activeRegion?.runs??[]);
    }
    function acceptWand(rgba,w,h,x,y){const b=selectedBoard,l=selectedLayer(b);if(!b||!l||w!==boardWidth(b)||h!==boardHeight(b))return false;wandWitness={boardId:b.id,layerId:l.id,signature:regionSignature(b),rgba:rgba,w:w,h:h,x:x,y:y,baseRuns:activeRegion?.runs??[]};return recomputeWand();}
    function recomputeWand(){const q=wandWitness,b=selectedBoard;if(!q||q.boardId!==b?.id||q.layerId!==selectedLayer(b)?.id||q.signature!==regionSignature(b)||q.w!==boardWidth(b)||q.h!==boardHeight(b))return false;
        if(q.tiled){tiledWandResampleRequested(q);return true;}
        const result=regionContiguous?Region.flood(q.rgba,q.w,q.h,q.x,q.y,wandTolerance):Region.globalMatch(q.rgba,q.w,q.h,q.x,q.y,wandTolerance);
        return maskReceipt(result,regionOperation,q.baseRuns);
    }
    function acceptTiledWand(result,witness){const b=selectedBoard,l=selectedLayer(b);if(!b||!l||!witness||witness.boardId!==b.id||witness.layerId!==l.id||witness.signature!==regionSignature(b)||witness.w!==boardWidth(b)||witness.h!==boardHeight(b))return false;if(!result.ok){notice=result.reason;return false;}wandWitness=Object.assign({},witness,{tiled:true});return maskReceipt(result,witness.operation,witness.baseRuns??[]);}
    function selectionMenuReason(action){
        const b=selectedBoard,l=selectedLayer(b),r=activeRegion;
        if(action==="highlight")return "";
        if(!b||!l)return "SELECT A LAYER FIRST";
        if(pendingStroke||pendingRaster||pendingLasso||pendingGradient||pendingBlend||pendingPrint||pendingPrintStack||transformDraft)return "FINISH CURRENT EDIT";
        if(action==="all"||action==="inverse"){
            if(boardWidth(b)*boardHeight(b)>Sparse.MAX_SELECTED_PIXELS||boardHeight(b)>Sparse.MAX_RUNS)return "SELECTION PAGE LIMIT";
            if(action==="inverse"&&!r)return "SELECT PIXELS FIRST";
            return "";
        }
        if(action==="deselect")return r?"":"NO ACTIVE SELECTION";
        if(action==="opacity"||action==="brightness"){
            if(maskEditing)return "RETURN TO ARTWORK BEFORE LAYER SELECTION";
            if(isGuideLayer(l)||Adjustment.isLayer(l)||printMark(b))return "SELECT AN INDEPENDENT RGB OR COVERAGE ARTWORK LAYER";
            return LayerSelection.capacity(boardWidth(b),boardHeight(b))?"":"LAYER SELECTION SAMPLE LIMIT";
        }
        if(!r?.runs?.length)return "SELECT PIXELS FIRST";
        if(action==="expand"||action==="contract")return "";
        if(action==="transform"&&wantsTiledTransform())return tiledTransformPlan().reason??"";
        if(action==="transform"&&rowSelectionIds.length>1)return multiTransformPlan().reason??"";
        if(action==="mesh"&&wantsTiledTransform())return "TILED MESH NOT SUPPORTED";
        if(action==="mesh"&&rowSelectionIds.length>1)return "MESH REQUIRES ONE LAYER";
        if(action==="transform"||action==="mesh")return clipboardCaptureFailure("transform");
        if(action==="border"){
            if(maskEditing)return "RETURN TO ARTWORK";
            if(isGuideLayer(l)||FileObject.isLayer(l)||FillPaint.isLayer(l)||Adjustment.isLayer(l)||vectorLayer(l)||printMark())return "SELECT A PAINTABLE RGB OR COVERAGE LAYER";
            if(!Folders.visible(b,l)||Folders.locked(b,l))return "LAYER HIDDEN OR LOCKED";
            return "";
        }
        return "UNKNOWN SELECTION COMMAND";
    }
    function layerSelectionReceipt(action){
        const why=selectionMenuReason(action);if(why){notice=why;return null;}
        if(!["opacity","brightness"].includes(action))return null;
        const b=selectedBoard,l=selectedLayer(b),source=copy(l);
        // Select the layer's OWN rendered coverage, even when hidden: no
        // parent/folder opacity, clipping base, backdrop, paper or guide.
        source.visible=true;source.blendMode="normal";source.folderId="";
        delete source.clipBaseId;
        const board=Object.assign({},b,{layers:[source],layerFolders:[]});
        delete board.printComposite;
        return {mode:action,boardId:b.id,layerId:l.id,signature:regionSignature(b),
            selectionSignature:JSON.stringify(activeRegion),w:boardWidth(b),h:boardHeight(b),board:board,layers:[source]};
    }
    function layerSelectionReceiptValid(receipt){
        const b=selectedBoard,l=selectedLayer(b);
        return !!receipt&&!!b&&!!l&&receipt.boardId===b.id&&receipt.layerId===l.id&&
            receipt.signature===regionSignature(b)&&receipt.selectionSignature===JSON.stringify(activeRegion)&&
            receipt.w===boardWidth(b)&&receipt.h===boardHeight(b)&&!selectionMenuReason(receipt.mode);
    }
    function acceptLayerSelection(receipt,result){
        if(!layerSelectionReceiptValid(receipt)||!result?.ok){notice=result?.reason??"LAYER SELECTION SOURCE CHANGED // NO PARTIAL MASK";return false;}
        cancelRegionScratch();return maskReceipt(result,"replace",[]);
    }
    function selectionMenuMask(action){
        const reason=selectionMenuReason(action);if(reason){notice=reason;return false;}
        const b=selectedBoard,w=boardWidth(b),h=boardHeight(b),r=activeRegion;
        cancelRegionScratch();
        if(action==="deselect")return clearRegion();
        const result=action==="all"?SelectionMenu.all(w,h):action==="inverse"?SelectionMenu.inverse(w,h,r.runs):
            SelectionMenu.step(w,h,r.runs,action==="expand");
        return maskReceipt(result,"replace",[]);
    }
    function drawSelectionBorder(color,opacity,erase=false){
        const reason=selectionMenuReason("border");if(reason){notice=reason;return false;}
        if(!/^#[0-9a-fA-F]{6}$/.test(color)||!Number.isInteger(opacity)||opacity<1||opacity>100)return false;
        const b=selectedBoard,r=activeRegion,result=SelectionMenu.border(boardWidth(b),boardHeight(b),r.runs);
        if(!result.ok){notice=result.reason;return false;}
        return commitRegion(result.runs,erase?{kind:"erase",opacity}:{kind:"solid",color:color.toLowerCase(),opacity});
    }
    function wholeMask(b){const w=boardWidth(b),h=boardHeight(b);if(!validRegionDimensions(w,h)||w*h>16777216||h>32768)return null;return Array.from({length:h},(_,y)=>({x:0,y:y,w:w}));}
    function commitRegion(runs,paint){
        if(maskEditing){notice="MASK EDITING // USE A DRAWING BRUSH OR RETURN TO ARTWORK";return false;}
        const b=selectedBoard,l=selectedLayer(b),stats=inkStats(b),w=boardWidth(b),h=boardHeight(b);
        if(isGuideLayer(l)||FileObject.isLayer(l)||FillPaint.isLayer(l)||Adjustment.isLayer(l)){notice="SELECT A PAINTABLE LAYER";return false;}
        if(vectorLayer(l)){notice="PIXEL REGION FILL REQUIRES RASTER OR ARTWORK LAYER";return false;}
        if(l&&Folders.locked(b,l)){notice="LAYER OR FOLDER LOCKED";return false;}if(!b||!l||!Folders.visible(b,l)||!Sparse.validRuns(w,h,runs)||runs.length>32768||(!rgbaTileAdmissible(b,l)&&(stats.runs+runs.length>32768||stats.strokes>=maxDocumentStrokes||stats.layers>=maxStrokeLayers&&!Cels.isCel(b,l.id)&&!l.content.some(v=>v.kind!=="image")))){notice="REGION FILL LIMIT OR EMPTY";return false;}
        const mark={kind:"region-fill",width:w,height:h,runs:copy(runs),paint:copy(paint)};
        if(l.protectAlpha&&paint.kind==="erase"){notice="PROTECT ALPHA // CAN NOT ERASE COVERAGE";return false;}
        if(rasterLayer(l))return requestRasterMark(mark);
        if(!editLayers(record=>{const layer=record.layers.find(v=>v.id===l.id);if(!layer||!Folders.visible(record,layer)||Folders.locked(record,layer))return false;layer.content=layer.content.concat([mark]);if(JSON.stringify(record.layers).length>780000){notice="REGION DOCUMENT BYTE LIMIT";return false;}return true;}))return false;
        const histories=copy(strokeHistories),history=histories[b.id]??{undo:[],redo:[]};history.undo=history.undo.concat([{layerId:l.id,mark:copy(mark),sequence:++editSequence}]).slice(-64);history.redo=[];histories[b.id]=history;strokeHistories=histories;clearRegionRedos(b.id);wandWitness=null;return true;
    }
    function bucket(rgba,w,h,x,y,color,opacity,erase=false){if(!/^#[0-9a-fA-F]{6}$/.test(color)||!Number.isInteger(opacity)||opacity<1||opacity>100)return false;const r=activeRegion;let runs;
        if(r){if(!Sparse.contains(r.runs,x,y)){notice="CLICK INSIDE SELECTION";return false;}runs=r.runs;}else{const result=Region.flood(rgba,w,h,x,y,wandTolerance);if(!result.ok){notice=result.reason;return false;}runs=result.runs;}return commitRegion(runs,erase?{kind:"erase",opacity:opacity}:{kind:"solid",color:color.toLowerCase(),opacity:opacity});}
    function commitTiledBucket(result,color,opacity,erase=false){if(!result?.ok||!/^#[0-9a-fA-F]{6}$/.test(color)||!Number.isInteger(opacity)||opacity<1||opacity>100){notice=result?.reason??"INVALID FLOOD FILL";return false;}return commitRegion(result.runs,erase?{kind:"erase",opacity:opacity}:{kind:"solid",color:color.toLowerCase(),opacity:opacity});}
    function beginGradient(x,y,a,b,opacity){if(maskEditing){notice="MASK EDITING // USE A DRAWING BRUSH OR RETURN TO ARTWORK";return false;}const board=selectedBoard,layer=selectedLayer(board);if(isGuideLayer(layer)||FileObject.isLayer(layer)||FillPaint.isLayer(layer)||Adjustment.isLayer(layer)){notice="SELECT A PAINTABLE LAYER";return false;}if(coverageLayer(layer)){notice="COVERAGE GRADIENT NOT YET SUPPORTED";return false;}if(vectorLayer(layer)){notice="PIXEL GRADIENT REQUIRES RASTER OR ARTWORK LAYER";return false;}if(layer&&Folders.locked(board,layer)){notice="LAYER OR FOLDER LOCKED";return false;}if(!board||!layer||!Folders.visible(board,layer)||!validRegionDimensions(boardWidth(board),boardHeight(board))||!a||!b||!Number.isInteger(opacity)||opacity<1||opacity>100){notice="GRADIENT BOARD LIMIT OR INK UNAVAILABLE";return false;}const point=strokePoint(x,y,board),runs=activeRegion?.runs??wholeMask(board);if(!point||!runs?.length){notice="GRADIENT SELECTION LIMIT OR EMPTY";return false;}pendingGradient={boardId:board.id,layerId:layer.id,start:point,end:point,colorA:a,colorB:b,opacity:opacity,runs:runs,protectAlpha:!!layer.protectAlpha};return true;}
    function appendGradient(x,y){const board=selectedBoard,q=pendingGradient;if(!q||q.boardId!==board?.id||q.layerId!==selectedLayer(board)?.id)return false;const p=strokePoint(x,y,board);if(!p)return false;const next=copy(q);next.end=p;pendingGradient=next;return true;}
    function finishGradient(){const q=pendingGradient,board=selectedBoard;pendingGradient=null;if(!q||q.boardId!==board?.id||q.layerId!==selectedLayer(board)?.id||Math.hypot(q.end[0]-q.start[0],q.end[1]-q.start[1])<1)return false;return commitRegion(q.runs,{kind:"gradient",colorA:q.colorA,colorB:q.colorB,opacity:q.opacity,start:q.start,end:q.end});}
    property var strokeHistories:({})
    readonly property int maxStrokePoints:2048
    readonly property int maxDocumentPoints:20000
    readonly property int maxDocumentStrokes:256
    readonly property int maxStrokeLayers:selectedBoard?.animation?7:8
    readonly property int maxAnimationCels:Cels.MAX_CELS
    readonly property int defaultAnimationCels:Cels.DEFAULT_CELS
    readonly property var animationCelIds:Cels.layerIds(selectedBoard)
    readonly property int animationCelIndex:Cels.activeIndex(selectedBoard)
    readonly property var selectedBoard:board(selectedId)
    function newSkySeed(){return Math.floor(Math.random()*2147483647)+1;}
    property int issRetrySerial:0
    function setSkyIss(enabled){
        const b=selectedBoard;if(!b||typeof enabled!=="boolean"||enabled&&!["fixed","live"].includes(b.skyGuide?.mode))return false;
        const next=copy(boards);if(enabled)next[b.id].skyIss=true;else delete next[b.id].skyIss;boards=next;return true;
    }
    function requestIssRetry(){if(!selectedBoard?.skyIss||!["fixed","live"].includes(selectedBoard.skyGuide?.mode))return false;issRetrySerial++;return true;}
    function validSkyGuide(value){
        if(value?.mode==="checker")return Object.keys(value).length===1;
        if(value?.mode==="live"&&value.observer==="cpu")return Object.keys(value).length===2;
        if(!value||!["fixed","live"].includes(value.mode)||Object.keys(value).length!==(value.observer==="cpu"&&value.mode==="fixed"?5:4)||("observer" in value&&!(value.mode==="fixed"&&value.observer==="cpu"))||!Number.isFinite(value.lat)||!Number.isFinite(value.lon)||Math.abs(value.lat)>90||Math.abs(value.lon)>180||typeof value.utc!=="string"||!/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}$/.test(value.utc))return false;
        const date=new Date(value.utc+"Z");return Number.isFinite(date.getTime())&&date.toISOString().slice(0,19)===value.utc;
    }
    function setSkyGuide(mode,lat=0,lon=0,utc="",observer="manual"){
        const b=selectedBoard;if(!b||!["random","fixed","live","checker"].includes(mode)||!["manual","cpu"].includes(observer))return false;
        const value=mode==="checker"?{mode:mode}:observer==="cpu"&&mode==="live"?{mode:mode,observer:"cpu"}:observer==="cpu"&&mode==="fixed"?{mode:mode,observer:"cpu",lat:lat,lon:lon,utc:utc}:{mode:mode,lat:lat,lon:lon,utc:utc};
        if(mode!=="random"&&!validSkyGuide(value))return false;
        const next=copy(boards);if(mode==="random")delete next[b.id].skyGuide;else next[b.id].skyGuide=value;boards=next;return true;
    }
    function setGuideOpacity(value){
        const b=selectedBoard;if(!b||!Number.isFinite(value))return false;
        const next=copy(boards),amount=Math.max(0,Math.min(100,Math.round(value)));
        // Explicit full coverage is a real setting; absence now means the patterned default.
        next[b.id].guideOpacity=amount;
        boards=next;return true;
    }
    function newLayer(n,content=[]){return {id:"layer-"+n,name:"Layer "+n,visible:true,opacity:100,locked:false,tagId:"none",blendMode:"normal",content:copy(content)};}
    readonly property var presetLayerTags:[{id:"none",name:"None",hex:"transparent"},{id:"red",name:"Red",hex:String(Colors.red)},{id:"orange",name:"Orange",hex:String(Colors.orange)},{id:"yellow",name:"Yellow",hex:String(Colors.yellow)},{id:"green",name:"Green",hex:String(Colors.green)},{id:"omnitrix",name:"Omnitrix",hex:String(Colors.omnitrix)},{id:"cyan",name:"Cyan",hex:String(Colors.cyan)},{id:"blue",name:"Blue",hex:String(Colors.blue)},{id:"purple",name:"Purple",hex:String(Colors.purple)},{id:"magenta",name:"Magenta",hex:String(Colors.magenta)},{id:"rose",name:"Rose",hex:String(Colors.rose)},{id:"black",name:"Black",hex:String(Colors.black)},{id:"white",name:"White",hex:String(Colors.white)}]
    function tagList(board){return presetLayerTags.concat(board?.layerTags??[]);}
    function layerTag(board,layer){return tagList(board).find(tag=>tag.id===(layer?.tagId??"none"))??presetLayerTags[0];}
    function setLayerTag(id,tagId){return editLayers(b=>{const l=b.layers.find(v=>v.id===id);if(!l||Folders.locked(b,l)||!tagList(b).some(v=>v.id===tagId))return false;l.tagId=tagId;return true;});}
    function createLayerTag(name,hex){if(!validName(name)||!/^#[0-9a-fA-F]{6}$/.test(hex))return false;const n=name.trim(),color=hex.toLowerCase();return editLayers(b=>{const l=b.layers.find(v=>v.id===b.selectedLayerId);if(!l||Folders.locked(b,l))return false;const prior=tagList(b).find(v=>v.name.toLowerCase()===n.toLowerCase());if(prior){if(prior.hex.toLowerCase()!==color){notice="TAG NAME ALREADY EXISTS";return false;}l.tagId=prior.id;return true;}const tags=b.layerTags??[],serial=b.nextLayerTagId??1;if(tags.length>=64||serial>=1000000000){notice="TAG LIMIT";return false;}const tag={id:"tag-"+serial,name:n,hex:color};b.layerTags=tags.concat([tag]);b.nextLayerTagId=serial+1;l.tagId=tag.id;return true;});}
    function blendAllowed(record){const layers=record.layers??[];return !layers.some(l=>Folders.visible(record,l)&&l.opacity>0&&(Adjustment.isLayer(l)||(l.blendMode??"normal")!=="normal"||!!l.folderId||!!l.clipBaseId||l.mask?.enabled&&(l.mask.version===2||l.mask.content.length>0)))||layers.filter(l=>Folders.visible(record,l)&&l.opacity>0&&(l.content.length>0||Adjustment.isLayer(l))).length<=16;}
    function layerLocked(board,layer){return Folders.locked(board,layer);}
    function layerVisible(board,layer){return Folders.visible(board,layer);}
    function adjustmentLayer(l){return Adjustment.isLayer(l);}
    function adjustmentDefaults(){return Adjustment.defaults();}
    function replayAdjustment(record,entry,reverse){const l=record.layers.find(v=>v.id===entry.layerId),expected=reverse?entry.to:entry.from,value=reverse?entry.from:entry.to;if(!Adjustment.isLayer(l)||Folders.locked(record,l)||JSON.stringify(l.adjustment)!==JSON.stringify(expected)||!Adjustment.valid(value))return false;l.adjustment=copy(value);return true;}
    function setAdjustment(boardId,id,expected,value){const b=selectedBoard,l=selectedLayer(b);if(b?.id!==boardId||l?.id!==id||!Adjustment.isLayer(l)||!Adjustment.valid(value)||Folders.locked(b,l)||pendingStroke||pendingRaster||pendingLasso||pendingGradient||pendingBlend||transformDraft||JSON.stringify(l.adjustment)!==JSON.stringify(expected)){notice="ADJUSTMENT SOURCE CHANGED OR LOCKED";return false;}if(JSON.stringify(expected)===JSON.stringify(value))return true;const entry={kind:"layer-adjustment",layerId:id,from:copy(expected),to:copy(value)};if(!editLayers(record=>replayAdjustment(record,entry,false)))return false;pushArtworkHistory(b.id,entry);return true;}
    // Session-local recipe clipboard, intentionally separate from the
    // artwork clipboard. No pixels, names, masks or layer IDs are copied.
    property var copiedLayerStyle:null
    function styleTransferTarget(b,l){return !!b&&!!l&&!printMark(b)&&Style.fillSupported(l)&&!isGuideLayer(l)&&!Adjustment.isLayer(l);}
    function canCopyLayerStyle(b,l){return styleTransferTarget(b,l)&&!!Style.normalize(l.layerStyle);}
    function canPasteLayerStyle(b,l){return styleTransferTarget(b,l)&&!!Style.normalize(copiedLayerStyle)&&Style.validLayer(Object.assign({},l,{layerStyle:copiedLayerStyle}))&&!Folders.locked(b,l)&&!maskEditing&&!pendingPrintStack&&!pendingPrint&&!pendingStroke&&!pendingRaster&&!pendingLasso&&!pendingGradient&&!pendingBlend&&!transformDraft;}
    function copyLayerStyle(id){
        const b=selectedBoard,l=layerList(b).find(v=>v.id===id);
        if(!canCopyLayerStyle(b,l)){notice="SELECT A LAYER WITH A STYLE";return false;}
        copiedLayerStyle=Style.normalize(l.layerStyle);notice="LAYER STYLE COPIED";return true;
    }
    function pasteLayerStyle(id){
        const b=selectedBoard,l=layerList(b).find(v=>v.id===id);
        if(!canPasteLayerStyle(b,l)){notice="SELECT AN UNLOCKED STYLE-CAPABLE LAYER";return false;}
        if(!setLayerStyle(b.id,id,l.layerStyle??null,copy(copiedLayerStyle)))return false;
        notice="LAYER STYLE PASTED";return true;
    }
    function layerStyleDefaults(){return Style.defaults();}
    function replayLayerStyle(record,entry,reverse){
        const l=record.layers.find(v=>v.id===entry.layerId),expected=reverse?entry.to:entry.from,value=reverse?entry.from:entry.to;
        if(!l||Folders.locked(record,l)||JSON.stringify(l.layerStyle??null)!==JSON.stringify(expected))return false;
        if(value)l.layerStyle=copy(value);else delete l.layerStyle;return true;
    }
    function setLayerStyle(boardId,id,expected,value){
        const b=selectedBoard,l=layerList(b).find(v=>v.id===id),to=Style.normalize(value);
        if(!b||b.id!==boardId||!l||!to||!styleTransferTarget(b,l)||!Style.validLayer(Object.assign({},l,{layerStyle:to}))||Folders.locked(b,l)||pendingStroke||pendingRaster||pendingLasso||pendingGradient||pendingBlend||transformDraft||JSON.stringify(l.layerStyle??null)!==JSON.stringify(expected??null)){notice="LAYER STYLE SOURCE CHANGED OR LOCKED";return false;}
        if(JSON.stringify(l.layerStyle??null)===JSON.stringify(to)||!l.layerStyle&&JSON.stringify(to)===JSON.stringify(Style.defaults()))return true;
        const entry={kind:"layer-style",layerId:id,from:l.layerStyle?copy(l.layerStyle):null,to:to};
        if(!editLayers(record=>replayLayerStyle(record,entry,false)))return false;pushArtworkHistory(b.id,entry);return true;
    }
    function setLayerBlend(id,mode){if(!Blend.validMode(mode))return false;return editLayers(b=>{const l=b.layers.find(v=>v.id===id);if(!l||Folders.locked(b,l)){notice="LAYER LOCKED";return false;}l.blendMode=mode;return true;});}
    function toggleLayerMask(){
        const b=selectedBoard,l=maskTarget(b);if(!b||!l||printMark(b)||isGuideLayer(l)||pendingStroke||pendingRaster||pendingGradient||pendingBlend||transformDraft||maskTargetLocked(b,l)){notice="SELECT AN UNLOCKED ARTWORK LAYER";return false;}
        if(maskEditing){leaveLayerMask();notice="EDITING ARTWORK";return true;}
        if(!b.selectedFolderId&&!l.mask&&canMaskFromSelection()){if(!maskFromSelection())return false;}
        else if(!l.mask||!l.mask.enabled){const next=l.mask?Object.assign({},l.mask,{enabled:true}):{version:1,enabled:true,content:[]};if(!changeLayerMask(b,l,next))return false;}
        maskEditBoardId=b.id;maskEditLayerId=l.id;notice="EDITING LAYER MASK // WHITE REVEALS · BLACK / ERASER HIDES";return true;
    }
    // V2 masks have a uniform grayscale base and optional bounded exact
    // board-space selection region of the opposite value. Brush strokes
    // remain separately editable. Invert source colors and basis, not pixels.
    function maskRecordValid(mask){
        if(!mask)return true;
        if(typeof mask.enabled!=="boolean"||!Array.isArray(mask.content)||mask.content.length>128)return false;
        if(mask.version===1)return Object.keys(mask).sort().join(",")==="content,enabled,version";
        if(mask.version!==2||Object.keys(mask).sort().join(",")!=="base,content,enabled,region,version"||![0,255].includes(mask.base))return false;
        const q=mask.region;return q===null||!!q&&Object.keys(q).sort().join(",")==="height,runs,width"&&Sparse.validRuns(q.width,q.height,q.runs);
    }
    function canInvertLayerMask(id){
        const b=selectedBoard,l=maskTargetById(b,id);
        return !!b&&!!l?.mask&&!isGuideLayer(l)&&!printMark(b)&&!maskTargetLocked(b,l)&&!pendingStroke&&!pendingRaster&&!pendingLasso&&!pendingGradient&&!pendingBlend&&!transformDraft;
    }
    function invertLayerMask(id){
        const b=selectedBoard,l=maskTargetById(b,id);
        if(!canInvertLayerMask(id))return false;
        const old=l.mask,mask={version:2,enabled:old.enabled,base:255-(old.base??255),region:copy(old.region??null),content:copy(old.content)};
        function invert(hex){return "#"+(255-parseInt(hex.slice(1,3),16)).toString(16).padStart(2,"0").repeat(3);}
        for(const m of mask.content){m.color=invert(m.color);if(m.figure)m.figure.fillHex=invert(m.figure.fillHex);}
        if(!changeLayerMask(b,l,mask))return false;
        notice="LAYER MASK INVERTED // UNDO AVAILABLE";return true;
    }
    function invertActiveMask(){if(!maskEditing){notice="EDIT THE LAYER MASK FIRST";return false;}return invertLayerMask(maskEditLayerId);}
    function canMaskFromSelection(){
        const b=selectedBoard,l=selectedLayer(b),q=activeRegion;
        return !!b&&!b.selectedFolderId&&!!l&&!l.mask&&!isGuideLayer(l)&&!printMark(b)&&!maskTargetLocked(b,l)&&!!q?.runs?.length&&q.layerId===l.id&&!pendingStroke&&!pendingRaster&&!pendingLasso&&!pendingGradient&&!pendingBlend&&!transformDraft;
    }
    function maskFromSelection(){
        const b=selectedBoard,l=selectedLayer(b),q=activeRegion;
        if(!canMaskFromSelection()){notice="SELECT ARTWORK ON AN UNLOCKED LAYER WITHOUT AN EXISTING MASK";return false;}
        const mask={version:2,enabled:true,base:0,region:{width:q.width,height:q.height,runs:copy(q.runs)},content:[]};
        const stats=inkStats(b);if(stats.runs+q.runs.length>32768||!l.content.length&&stats.layers>=maxStrokeLayers&&!Cels.isCel(b,l.id)){notice="MASK SELECTION DOCUMENT LIMIT";return false;}
        if(!maskRecordValid(mask)||!changeLayerMask(b,l,mask))return false;
        notice="SELECTION REVEALED BY EDITABLE MASK // ORIGINAL PIGMENT RETAINED";return true;
    }
    function setLayerMaskEnabled(id,on){const b=selectedBoard,l=maskTargetById(b,id);if(!l?.mask||printMark(b)||pendingPrint||pendingPrintStack||pendingLasso||pendingGradient||pendingBlend||transformDraft||typeof on!=="boolean"||l.mask.enabled===on||maskTargetLocked(b,l)||pendingStroke||pendingRaster)return false;const ok=changeLayerMask(b,l,Object.assign({},l.mask,{enabled:on}));if(ok&&!on&&maskEditLayerId===id)leaveLayerMask();return ok;}
    function changeLayerMask(b,l,value){const entry={kind:"layer-mask",layerId:l.id,from:l.mask?copy(l.mask):null,to:value?copy(value):null};if(!editLayers(record=>replayLayerMask(record,entry,false)&&maskStatsAllowed(record)&&JSON.stringify([record.layers,record.layerFolders]).length<=780000))return false;pushArtworkHistory(b.id,entry);return true;}
    function replayLayerMask(record,entry,reverse){const l=maskTargetById(record,entry.layerId),expected=reverse?entry.to:entry.from,value=reverse?entry.from:entry.to;if(!l||maskTargetLocked(record,l)||JSON.stringify(l.mask??null)!==JSON.stringify(expected))return false;if(value)l.mask=copy(value);else delete l.mask;return true;}
    function maskColor(hex){const n=Math.round(.2126*parseInt(hex.slice(1,3),16)+.7152*parseInt(hex.slice(3,5),16)+.0722*parseInt(hex.slice(5,7),16));return "#"+n.toString(16).padStart(2,"0").repeat(3);}
    function layerClipTarget(board,layer){return Folders.clipTarget(board,layer);}
    function layerClipUnavailableReason(board,layer){return Folders.clipUnavailableReason(board,layer);}
    function layerClipResolved(board,layer){return Folders.resolvedClip(board,layer);}
    function toggleLayerClip(){
        const b=selectedBoard,l=selectedLayer(b);if(!b||b.selectedFolderId||!l||isGuideLayer(l)||pendingStroke||pendingRaster||pendingGradient||pendingBlend||transformDraft||Folders.locked(b,l)){notice="SELECT AN UNLOCKED ARTWORK OR CORRECTION LAYER";return false;}
        const prior=l.clipBaseId??null,next=prior?null:Folders.clipTarget(b,l);if(!prior&&!next){notice=Folders.clipUnavailableReason(b,l);return false;}
        const entry={kind:"layer-clip",layerId:l.id,from:prior,to:next};if(!editLayers(record=>replayLayerClip(record,entry,false)))return false;pushArtworkHistory(b.id,entry);notice=next?(next.startsWith("folder-")?"CLIPPED TO NORMAL FOLDER":"CLIPPED TO LOWER LAYER"):"CLIPPING REMOVED";return true;
    }
    function replayLayerClip(record,entry,reverse){
        const l=record.layers.find(v=>v.id===entry.layerId),expected=reverse?entry.to:entry.from,value=reverse?entry.from:entry.to;
        if(!l||Folders.locked(record,l)||(l.clipBaseId??null)!==expected)return false;
        if(value)l.clipBaseId=value;else delete l.clipBaseId;return true;
    }
    function setLayerLocked(id,on){if(typeof on!=="boolean")return false;if(on){if(pendingStroke?.layerId===id)cancelStroke();if(pendingGradient?.layerId===id)pendingGradient=null;}return editLayers(b=>{const layer=b.layers.find(l=>l.id===id);if(!layer||Folders.folderLocked(b,layer.folderId??""))return false;layer.locked=on;return true;});}
    function layerList(b){return b?.layers??(b?[newLayer(1,b.content??[])]:[]);}
    function selectedLayer(b){if(b?.selectedFolderId)return null;return layerList(b).find(l=>l.id===(b?.selectedLayerId??"layer-1"))??null;}
    property var timelapseDiskOwner:null
    function timelapseState(b=selectedBoard){return Timelapse.state(b?.timelapse);}
    function timelapseFrameCount(b=selectedBoard){return Timelapse.count(b?.timelapse);}
    function timelapseBytes(b=selectedBoard){return b?.timelapse?.version===2?(timelapseDiskOwner?.bytesFor(b.id)??0):b?.timelapse?Timelapse.utf8(JSON.stringify(b.timelapse)):0;}
    readonly property int timelapseFrameLimit:Timelapse.MAX_FRAMES // legacy v1 only
    readonly property int timelapseByteLimit:Timelapse.MAX_BYTES // legacy v1 only
    function timelapsePending(b=selectedBoard){return !!b&&!!timelapseDiskOwner?.pendingFor(b.id);}
    function newTimelapse(){return timelapseDiskOwner?Timelapse.diskStart():Timelapse.start();}
    function recordTimelapseCheckpoint(b,forceResume=false){
        if(!b?.timelapse?.enabled||b.timelapse.paused)return false;
        if(!timelapseDiskOwner){b.timelapse=Timelapse.capture(b,b.timelapse);return true;}
        const checkpoint=Timelapse.checkpoint(b);
        if(!checkpoint||!timelapseDiskOwner.enqueue(b.id,b.timelapse,checkpoint,forceResume)){
            b.timelapse=Object.assign({},b.timelapse,{paused:true});
            return false;
        }
        return true;
    }
    function acceptTimelapseReceipt(id,receipt,failed=false){
        const b=board(id);if(!b?.timelapse)return false;
        const before=b.timelapse;
        if(receipt&&receipt.version===2){
            if(before.version===2&&before.sessionId&&before.sessionId!==receipt.sessionId)return false;
            if(before.version===2&&receipt.frameCount<before.frameCount)return false;
        }
        const next=Object.assign({},boards);
        next[id]=Object.assign({},b,{timelapse:Object.assign({},receipt??before,{enabled:before.enabled,paused:before.paused||failed})});
        boards=next;return true;
    }
    function timelapseFrame(index,b=selectedBoard){return Timelapse.materialize(b?.timelapse,index,b?.assetSources??{});}
    function requestTimelapseFrame(index,callback,b=selectedBoard){
        if(b?.timelapse?.version===2)return !!timelapseDiskOwner?.readFrame(b.timelapse,index,callback);
        const frame=timelapseFrame(index,b);if(!frame)return false;Qt.callLater(()=>callback(frame));return true;
    }
    function recordTimelapsePreview(){
        const b=selectedBoard;if(timelapseState(b)!=="recording")return false;
        const p=pendingStroke,g=pendingGradient,render=copy(b);let mark=null,layerId="";
        if(p?.boardId===b.id){mark=p.mark;layerId=p.layerId;}
        else if(g?.boardId===b.id&&Math.hypot(g.end[0]-g.start[0],g.end[1]-g.start[1])>=1){mark={kind:"region-fill",width:boardWidth(b),height:boardHeight(b),runs:g.runs,paint:{kind:"gradient",colorA:g.colorA,colorB:g.colorB,opacity:g.opacity,start:g.start,end:g.end}};layerId=g.layerId;}
        if(!mark||mark.tool==="figure"&&mark.points.length<2)return false;
        const layer=p?.maskTarget?maskTargetById(render,layerId):render.layers.find(l=>l.id===layerId);if(!layer||maskTargetLocked(render,layer)||(coverageLayer(layer)||layer.protectAlpha)&&!p?.maskTarget)return false;if(p?.maskTarget){if(!layer.mask?.enabled)return false;layer.mask.content=layer.mask.content.concat([mark]);}else layer.content=layer.content.concat([mark]);
        if(timelapseDiskOwner){const accepted=recordTimelapseCheckpoint(render);if(render.timelapse.paused){const next=Object.assign({},boards);next[b.id]=Object.assign({},b,{timelapse:render.timelapse});boards=next;}return accepted;}
        const record=Timelapse.capture(render,b.timelapse);if(record===b.timelapse)return false;const next=Object.assign({},boards);next[b.id]=Object.assign({},b,{timelapse:record});boards=next;return true;
    }
    function setTimelapseEnabled(on){
        const b=selectedBoard;if(printMark(b)){notice="PRINT CMYK // TIMELAPSE NOT YET SUPPORTED";return false;}if(!b||typeof on!=="boolean")return false;const next=copy(boards),r=next[b.id];
        if(on&&r.timelapse?.paused&&!timelapseDiskOwner){notice="TIMELAPSE LIMIT // PREVIOUS CHECKPOINTS RETAINED";return false;}
        if(on&&timelapsePending(b)){notice="WAIT FOR PENDING TIMELAPSE CHECKPOINTS";return false;}
        if(!on&&!r.timelapse)return true;
        r.timelapse=Object.assign({},r.timelapse??newTimelapse(),{enabled:on,paused:on&&timelapseDiskOwner?false:r.timelapse?.paused??false});if(on)recordTimelapseCheckpoint(r,!!timelapseDiskOwner);boards=next;notice=on?(r.timelapse.paused?"TIMELAPSE PAUSED // PREVIOUS CHECKPOINTS RETAINED":"TIMELAPSE RECORDING ARTWORK"):"TIMELAPSE STOPPED // CHECKPOINTS RETAINED";return true;
    }
    function printMark(b=selectedBoard){return PrintDoc.active(b)??PrintDoc.mark(b);}
    function printComposite(b=selectedBoard){return b?.printComposite??printMark(b);}
    function printEditable(b=selectedBoard){return !!printMark(b)&&PrintDoc.valid(b)&&Folders.visible(b,selectedLayer(b))&&!Folders.locked(b,selectedLayer(b))&&!pendingPrintStack&&!pendingPrint&&!pendingStroke&&!pendingRaster&&!pendingGradient&&!pendingBlend&&!transformDraft;}
    function validAnimationCelCount(count){return Cels.validCount(count);}
    function isAnimationCel(b,id){return Cels.isCel(b,id);}
    function canSelectAnimationCel(b=selectedBoard){
        return !!b?.animation&&!pendingStroke&&!pendingRaster&&!pendingPrint&&!pendingPrintStack&&!pendingLasso
            &&!pendingGradient&&!pendingBlend&&!transformDraft&&!maskEditing&&!tabletStrokePreviews.length;
    }
    function selectAnimationCel(value){
        const b=selectedBoard,ids=Cels.layerIds(b),id=Number.isInteger(value)?ids[value]:value;
        if(!canSelectAnimationCel(b)||!ids.includes(id)){notice="FINISH ACTIVE EDIT BEFORE SWITCHING CELS";return false;}
        if(b.animation.activeCelId===id&&b.selectedLayerId===id&&!b.selectedFolderId)return true;
        endPerspectiveEdit();leaveLayerMask();
        if(!editLayers(r=>Cels.select(r,id)))return false;
        clearLayerMerge();cancelRegionScratch();notice="CEL "+(ids.indexOf(id)+1)+" / "+ids.length;return true;
    }
    function editLayers(edit,printTransition=false,rgbaTransition=false){
        const b=selectedBoard;if(!b)return false;const next=copy(boards),record=next[b.id];
        if(!record.layers){record.layers=layerList(record);record.selectedLayerId="layer-1";record.nextLayerId=2;delete record.content;}
        if(!edit(record))return false;
        if(!soloValid(record)){notice="RESTORE SOLO VISIBILITY BEFORE CHANGING LAYER STRUCTURE";return false;}
        if(b.animation&&(!record.animation||JSON.stringify(b.animation.celIds)!==JSON.stringify(record.animation.celIds))||!Cels.validBoard(record)){
            notice="ANIMATION CEL STRUCTURE PROTECTED // SELECT CELS IN THE CEL STRIP";return false;
        }
        // A removed explicit snap target must never silently become another
        // object. Selection and artwork history remain independent.
        if(record.classicPerspectiveTargetId&&!record.layers.some(l=>l.id===record.classicPerspectiveTargetId&&PerspectiveLayer.isLayer(l)))record.classicPerspectiveTargetId="";
        if(!RgbaTile.boardValid(record)||!rgbaTransition&&layerList(b).some(old=>{const prior=RgbaTile.mark(old),current=record.layers.find(l=>l.id===old.id);return prior&&current&&JSON.stringify(RgbaTile.mark(current))!==JSON.stringify(prior);})){notice="TILED RASTER // USE NATIVE TILE EDIT";return false;}
        if(!PrintDoc.valid(record)||printMark(b)&&(!printMark(record)||!printTransition&&(JSON.stringify(PrintDoc.rows(b))!==JSON.stringify(PrintDoc.rows(record))||JSON.stringify(b.printComposite??null)!==JSON.stringify(record.printComposite??null)))){notice="PROFILED CMYK // USE PRINT CHANNEL FILL";return false;}if(!record.layers.every(l=>!("draftLayer" in l)||typeof l.draftLayer==="boolean")){notice="INVALID DRAFT LAYER FLAG";return false;}if(!record.layers.every(l=>(l.referenceLayer===undefined||typeof l.referenceLayer==="boolean"&&(!l.referenceLayer||!Adjustment.isLayer(l))))){notice="INVALID REFERENCE LAYER";return false;}if(!record.layers.every(l=>FillPaint.validLayer(l))){notice="EDIT FILL IN LAYER PROPERTIES OR RASTERIZE FIRST";return false;}if(!FileObject.validBoard(record.layers)){notice="FILE OBJECT SOURCE IS IMMUTABLE // RASTERIZE TO PAINT";return false;}if(!RulerFrame.validBoard(record.layers)){notice="RULER / FRAME GUIDE // NO ARTWORK OR MASK";return false;}if(!PerspectiveLayer.validBoard(record.layers)){notice="PERSPECTIVE GUIDE // NO PIGMENT, MASK, CLIP OR LINKS";return false;}if(!record.layers.every(l=>Adjustment.validLayer(l))){notice="ADJUSTMENT LAYER: NO PIXELS, LINKS OR STYLE";return false;}if(!record.layers.every(l=>!("positionLocked" in l)||typeof l.positionLocked==="boolean"&&positionLockEligible(record,l))){notice="INVALID POSITION LOCK";return false;}if(!record.layers.concat(record.layerFolders??[]).every(l=>maskRecordValid(l.mask))){notice="INVALID LAYER MASK";return false;}if(!record.layers.every(l=>Style.validLayer(l))){notice="INVALID LAYER STYLE";return false;}if(!Links.validBoard(record.layers,record.nextLinkGroupId)){notice="INVALID LAYER LINK GROUP";return false;}if(!record.layers.every(l=>Alpha.validLayer(l))){notice="PROTECT ALPHA REQUIRES A COLOR RASTER LAYER";return false;}if(!record.layers.every(l=>Coverage.validLayer(l))){notice="INVALID COVERAGE LAYER PIXELS";return false;}if(!vectorLayersValid(record.layers)){notice="VECTOR LAYER REQUIRES EDITABLE PATHS OR TEXT // USE RASTER LAYER";return false;}if(!blendAllowed(record)){notice="BLENDED LAYER LIMIT // 16";return false;}recordTimelapseCheckpoint(record);boards=next;notice="";return true;
    }
    // Additive pointer selection shares the existing board-local merge set.
    // Keep exactly one active editing layer; never broadcast brush edits.
    // Range selection follows the actual displayed top-first list. The
    // primary editing layer remains the anchor; brush edits are not broadcast.
    function selectRowRange(id,visibleIds,append=false){
        const b=selectedBoard,rank=layerRows(b).map(v=>v.id);
        if(!b||!Array.isArray(visibleIds)||new Set(visibleIds).size!==visibleIds.length||visibleIds.some((v,i)=>!rank.includes(v)||i>0&&rank.indexOf(v)<=rank.indexOf(visibleIds[i-1])))return false;
        const active=selectedFolder(b)??selectedLayer(b),a=visibleIds.indexOf(active?.id),z=visibleIds.indexOf(id);
        if(z<0)return false;
        if(a<0)return folders(b).some(f=>f.id===id)?chooseFolderRow(id):chooseLayerRow(id);
        const span=visibleIds.slice(Math.min(a,z),Math.max(a,z)+1),ids=append?Array.from(new Set(rowSelectionIds.concat(span))):span;
        const next=Object.assign({},mergeSelections);next[selectedId]=ids;mergeSelections=next;return true;
    }
    function addRowToSelection(id){
        if(!layerList(selectedBoard).some(l=>l.id===id)&&!folders(selectedBoard).some(f=>f.id===id))return false;
        const active=selectedFolder(selectedBoard)??selectedLayer(selectedBoard);
        const next=Object.assign({},mergeSelections),ids=rowSelectionIds.slice();
        if(active&&!ids.includes(active.id))ids.push(active.id);
        if(!ids.includes(id))ids.push(id);
        next[selectedId]=ids;mergeSelections=next;return true;
    }
    function addLayerToSelection(id){return layerList(selectedBoard).some(l=>l.id===id)&&addRowToSelection(id);}
    function chooseLayerRow(id){
        leaveLayerMask();
        if(!selectLayer(id))return false;
        return clearLayerMerge();
    }
    function chooseFolderRow(id){
        if(!selectFolder(id))return false;
        return clearLayerMerge();
    }
    function toggleRowSelection(id){
        if(!layerList(selectedBoard).some(l=>l.id===id)&&!folders(selectedBoard).some(f=>f.id===id))return false;
        const next=Object.assign({},mergeSelections),ids=rowSelectionIds.slice(),i=ids.indexOf(id);
        if(i>=0)ids.splice(i,1);else ids.push(id);
        next[selectedId]=ids;mergeSelections=next;return true;
    }
    function toggleLayerMerge(id){return layerList(selectedBoard).some(l=>l.id===id)&&toggleRowSelection(id);}
    function clearLayerMerge(){const next=Object.assign({},mergeSelections);next[selectedId]=[];mergeSelections=next;return true;}
    function mergeSourceValid(r){
        const b=selectedBoard;return !!r&&!!b&&r.boardId===b.id&&r.signature===regionSignature(b)&&r.width===boardWidth(b)&&r.height===boardHeight(b)&&r.selectedLayerId===b.selectedLayerId&&r.selectedFolderId===b.selectedFolderId&&r.mergeSelectionSignature===JSON.stringify(rowSelectionIds)&&(r.mode!=="flatten-paper"||r.paper===(b.metadata?.paperColor??"#ffffff"))&&!pendingStroke&&!pendingGradient&&!pendingBlend&&!transformDraft;
    }
    // Merge whole isolated Normal groups only when every selected root is a
    // contiguous sibling and no unselected layer depends on their clip base.
    // A selected group contributes its actual composite, not its raw children.
    function selectedFolderMerge(b,w,h){
        const refuse=reason=>({ok:false,reason:reason}),ls=layerList(b),fs=folders(b),selected=new Set(rowSelectionIds);
        if(b.selectedFolderId)selected.add(b.selectedFolderId);
        const roots=Array.from(selected).filter(id=>{const f=fs.find(x=>x.id===id),l=ls.find(x=>x.id===id),path=Folders.folderPath(b,f?f.parentId??"":l?.folderId??"");return !!(f||l)&&!path?.some(x=>selected.has(x.id));});
        if(!roots.length)return refuse("SELECT A FOLDER OR ADJACENT SIBLINGS");
        const first=fs.find(f=>f.id===roots[0])??ls.find(l=>l.id===roots[0]),parent=first.parentId??first.folderId??"",siblings=Folders.siblings(b,parent),entries=siblings.filter(e=>roots.includes(e.data.id));
        const start=siblings.indexOf(entries[0]);if(entries.length!==roots.length||entries.some((e,i)=>siblings[start+i]!==e))return refuse("MERGE FOLDERS REQUIRES ADJACENT SIBLINGS IN SAME PARENT");
        if(entries.some(e=>(e.data.blendMode??"normal")!=="normal"||e.kind==="layer"&&Adjustment.isLayer(e.data)))return refuse("SELECT NORMAL ISOLATED FOLDERS / ARTWORK SIBLINGS");
        const folderIds=[],ids=[];
        for(const e of entries){if(e.kind==="folder"){const p=folderDeletePlan(e.data.id,b);if(!p.ok)return p;if(!p.layerRows.length)return refuse("EMPTY FOLDER // MERGE REQUIRES ARTWORK");folderIds.push(...p.folderRows.map(q=>q.record.id));ids.push(...p.layerRows.map(q=>q.record.id));}else ids.push(e.data.id);}
        if(fs.some(f=>folderIds.includes(f.id)&&(f.visible===false||f.opacity===0))||ls.some(l=>ids.includes(l.id)&&(!Folders.visible(b,l)||!l.opacity||Folders.locked(b,l)||isGuideLayer(l)||l.draftLayer===true||RgbaTile.mark(l)||Cels.isCel(b,l.id))))return refuse("MERGE GROUP REQUIRES VISIBLE UNLOCKED SUPPORTED ARTWORK // HIDDEN SOURCE RETAINED");
        if(ls.some(l=>ids.includes(l.id)?l.clipBaseId&&(!ids.includes(l.clipBaseId)&&!folderIds.includes(l.clipBaseId)||Folders.resolvedClip(b,l)!==l.clipBaseId):l.clipBaseId&&(ids.includes(l.clipBaseId)||folderIds.includes(l.clipBaseId))))return refuse("CLIP DEPENDENCY OUTSIDE SELECTED GROUPS");
        const source=ls.filter(l=>ids.includes(l.id)),sourceFolders=fs.filter(f=>folderIds.includes(f.id));
        // Retain nested masks/corrections and detach only the selected roots:
        // the untouched common parent still applies opacity/mask exactly once.
        const sampleLayers=source.map(l=>roots.includes(l.id)?Object.assign({},l,{folderId:""}):l);
        const sampleFolders=sourceFolders.map(f=>roots.includes(f.id)?Object.assign({},f,{parentId:""}):f);
        const sampleBoard=Object.assign({},b,{layers:sampleLayers,layerFolders:sampleFolders});
        return {ok:true,mode:"selected",width:w,height:h,ids:source.map(l=>l.id),folderId:parent,mergeFolders:folderIds,mergeRoots:roots,mergeName:entries[0].data.name,sampleBoard:sampleBoard};
    }
    function mergePlan(mode,layerId=null){
        function refuse(reason){return {ok:false,reason:reason};}
        if(maskEditing){return refuse("RETURN TO ARTWORK BEFORE MERGE / TRANSFER");}
        const b=selectedBoard,l=layerId?layerList(b).find(v=>v.id===layerId):selectedLayer(b);if(!b||!["below","selected","visible","transfer","visible-copy","rasterize","convert-raster","convert-vector","convert-8","convert-1","convert-halftone","flatten-alpha","flatten-paper"].includes(mode)||pendingStroke||pendingRaster||pendingGradient||pendingBlend||transformDraft)return refuse("FINISH ACTIVE ARTWORK EDIT");
        if(mode==="rasterize"||mode.startsWith("convert-")){
            const w=boardWidth(b),h=boardHeight(b);
            if(mode.startsWith("convert-")){
                if(!l||printMark(b)||isGuideLayer(l)||Adjustment.isLayer(l)||Folders.locked(b,l)||RgbaTile.mark(l))return refuse("SELECT UNLOCKED SUPPORTED ARTWORK");
                const target={"convert-raster":"raster","convert-vector":"vector","convert-8":"coverage8","convert-1":"coverage1","convert-halftone":"halftone"}[mode];
                if(l.storageType===target)return refuse("ALREADY THIS LAYER TYPE");
                if(target!=="raster"&&l.protectAlpha)return refuse("TURN OFF PROTECT ALPHA BEFORE CONVERSION");
                if(target==="vector"&&!l.content.every(m=>m.kind==="text"||m.kind==="stroke"&&m.tool!=="pixel"&&!("clip" in m)))return refuse("VECTOR CONVERSION REQUIRES EXISTING EDITABLE PATHS OR TEXT");
                if(target!=="vector"&&(w*h>16777216||Math.ceil(w/512)*Math.ceil(h/512)>128))return refuse("CONVERSION PAGE SAMPLE LIMIT");
                return {ok:true,mode:mode,width:w,height:h,ids:[l.id],folderId:l.folderId??""};
            }
            if(!l||printMark(b)||rasterLayer(l)||isGuideLayer(l)||Adjustment.isLayer(l)||coverageLayer(l)||Folders.locked(b,l))return refuse("SELECT AN UNLOCKED NON-RASTER ARTWORK LAYER");
            if(w*h>16777216||Math.ceil(w/512)*Math.ceil(h/512)>128)return refuse("RASTERIZE PAGE SAMPLE LIMIT // NO CHANGE");
            return {ok:true,mode:mode,width:w,height:h,ids:[l.id],folderId:l.folderId??""};
        }
        const flatten=mode==="flatten-alpha"||mode==="flatten-paper",visibleCopy=mode==="visible-copy",fullVisible=mode==="visible"||visibleCopy||flatten;
        if(flatten&&(printMark(b)||layerList(b).some(v=>Folders.locked(b,v)||isGuideLayer(v)||v.draftLayer===true||RgbaTile.mark(v))||folders(b).some(f=>Folders.folderLocked(b,f.id))))return refuse("FLATTEN REQUIRES UNLOCKED RGB ARTWORK WITHOUT 3D, DRAFT OR TILED SOURCE LAYERS");
        if(visibleCopy&&(printMark(b)||layerList(b).length>=128))return refuse("VISIBLE COPY REQUIRES RGB AND A FREE LAYER SLOT");
        
        if(mode!=="transfer"&&b.nextLayerId>=1000000000)return refuse("LAYER ID LIMIT // NO CHANGE");
        const w=boardWidth(b),h=boardHeight(b),layers=layerList(b);if(w*h>16777216||Math.ceil(w/512)*Math.ceil(h/512)>128){return refuse("MERGE PAGE SAMPLE LIMIT // NO PARTIAL MERGE");}
        if(mode==="selected"&&(b.selectedFolderId||rowSelectionIds.some(id=>folders(b).some(f=>f.id===id)))){if(printMark(b))return refuse("PROFILED PRINT // GROUP MERGE UNAVAILABLE");return selectedFolderMerge(b,w,h);}
        if(!fullVisible&&layers.some(v=>Adjustment.isLayer(v)))return refuse("PARTIAL MERGE WITH ADJUSTMENT LAYERS NOT SUPPORTED");
        const ops=Folders.build(b,layers.filter(v=>!isGuideLayer(v)).map(v=>({layer:v,item:v.id})))??[],order=ops.filter(v=>v.kind==="layer"||fullVisible&&v.kind==="adjustment").map(v=>v.item);
        let ids=[],folderId="";
        if(fullVisible)ids=order.slice();
        else{
            if(!l){return refuse("SELECT AN ARTWORK LAYER");}
            if(mode==="below"||mode==="transfer"){const i=order.indexOf(l.id);if(i<=0){return refuse("NO VISIBLE LAYER BELOW");}ids=[order[i-1],l.id];}
            else {ids=order.filter(id=>mergeSelectionIds.includes(id));if(ids.length!==mergeSelectionIds.length){return refuse("SELECT VISIBLE NONZERO LAYERS TO MERGE");}}
            if(ids.length<2){return refuse("SELECT AT LEAST TWO LAYERS TO MERGE");}
            const start=order.indexOf(ids[0]);if(ids.some((id,i)=>order[start+i]!==id)){return refuse("MERGE SELECTED REQUIRES ADJACENT VISUAL LAYERS");}
            const first=layers.find(v=>v.id===ids[0]);folderId=first.folderId??"";
            if(ids.some(id=>{const v=layers.find(q=>q.id===id);return (v.folderId??"")!==folderId||(v.blendMode??"normal")!=="normal";})){return refuse("MERGE BELOW/SELECTED REQUIRES NORMAL LAYERS IN SAME FOLDER");}
        }
        if(b.animation&&(flatten||ids.some(id=>Cels.isCel(b,id))))return refuse("ANIMATION CELS // MERGE / FLATTEN WOULD ALTER INDEPENDENT DRAWINGS");
        if(layers.some(v=>ids.includes(v.id)&&RgbaTile.mark(v)))return refuse("TILED RASTER // MERGE / TRANSFER NOT YET SUPPORTED");
        if(layers.some(v=>ids.includes(v.id)&&v.draftLayer===true))return refuse("DRAFT LAYERS // UNMARK BEFORE MERGE OR TRANSFER");
        // Partial flattening cannot safely alter an alpha base or clipped
        // member while its other dependents remain. Full visible merge is
        // separately composed by the actual renderer.
        if(!fullVisible&&layers.some(v=>ids.includes(v.id)&&(v.clipBaseId||(v.mask?.version===2||!!v.mask?.content.length))||v.clipBaseId&&ids.includes(v.clipBaseId))){return refuse("CLIPPED OR MASKED LAYERS REQUIRE FULL VISIBLE MERGE // NO CHANGE");}
        if(!fullVisible&&layers.some(v=>ids.includes(v.id)&&Style.active(v.layerStyle)))return refuse("STYLED LAYERS REQUIRE FULL VISIBLE MERGE // NO CHANGE");
        if(mode==="transfer"&&ids.some(id=>layers.find(v=>v.id===id)?.protectAlpha))return refuse("PROTECT ALPHA // TRANSFER REFUSED");
        if(mode==="transfer"&&ids.some(id=>FillPaint.isLayer(layers.find(v=>v.id===id))))return refuse("RASTERIZE FILL BEFORE TRANSFER");
        if(mode==="transfer"&&ids.some(id=>coverageLayer(layers.find(v=>v.id===id))))return refuse("TRANSFER COVERAGE LAYERS AS COLOR RASTER VIA MERGE INSTEAD");
        if(mode==="transfer"&&(!l.content.length||layers.find(v=>v.id===ids[0])?.storageType==="vector")){return refuse("TRANSFER REQUIRES SOURCE INK AND RASTER-CAPABLE LOWER LAYER");}
        if(flatten?ids.length===0:visibleCopy?ids.length===0:ids.length<2||ids.some(id=>Folders.locked(b,layers.find(v=>v.id===id)))){return refuse(flatten||visibleCopy?"NO VISIBLE ARTWORK":"TWO UNLOCKED VISIBLE LAYERS REQUIRED");}
        return {ok:true,mode:mode,width:w,height:h,ids:ids,folderId:folderId};
    }
    function mergeReceipt(mode){
        const plan=mergePlan(mode);if(!plan.ok){notice=plan.reason;return null;}
        const b=selectedBoard;
        return {mode:mode,boardId:b.id,signature:regionSignature(b),width:plan.width,height:plan.height,selectedLayerId:b.selectedLayerId,selectedFolderId:b.selectedFolderId,mergeSelectionSignature:JSON.stringify(rowSelectionIds),ids:plan.ids,folderId:plan.folderId,mergeFolders:plan.mergeFolders??[],mergeRoots:plan.mergeRoots??[],mergeName:plan.mergeName??"",paper:mode==="flatten-paper"?(b.metadata?.paperColor??"#ffffff"):null};
    }
    function commitMergedLayers(r,marks){
        const b=selectedBoard;if(!mergeSourceValid(r)||!Array.isArray(marks)){notice="MERGE SOURCE CHANGED";return false;}
        const flatten=r.mode==="flatten-alpha"||r.mode==="flatten-paper";
        const entry={kind:flatten?"layer-flatten":"layer-merge",before:copy(layerList(b)),selectedBefore:b.selectedLayerId,folderBefore:b.selectedFolderId??"",setBefore:copy(mergeSelectionIds),foldersSignature:JSON.stringify(folders(b))};
        if(flatten||r.mergeFolders.length){entry.beforeFolders=copy(folders(b));entry.setBefore=copy(rowSelectionIds);if(!flatten)entry.afterFolders=entry.beforeFolders.filter(f=>!r.mergeFolders.includes(f.id));}
        let output=null;
        if(!editLayers(record=>{
            const before=record.layers,first=before.find(v=>v.id===r.ids[0]),at=Math.min.apply(null,r.ids.map(id=>before.findIndex(v=>v.id===id)));
            if(!first||at<0||r.mode!=="transfer"&&r.mode!=="rasterize"&&!r.mode.startsWith("convert-")&&record.nextLayerId>=1000000000||r.mode!=="visible-copy"&&r.ids.some(id=>Folders.locked(record,before.find(v=>v.id===id))))return false;
            let layer;
            if(flatten){
                if(before.some(v=>Folders.locked(record,v)||isGuideLayer(v)||v.draftLayer===true||RgbaTile.mark(v))||folders(record).some(f=>Folders.folderLocked(record,f.id)))return false;
                layer=newLayer(record.nextLayerId++,copy(marks));layer.storageType="raster";layer.name="Flattened Image";
                record.layers=[layer];record.layerFolders=[];
            }else if(r.mode.startsWith("convert-")){
                const target={"convert-raster":"raster","convert-vector":"vector","convert-8":"coverage8","convert-1":"coverage1","convert-halftone":"halftone"}[r.mode];
                const tint=first.coverageTint??"#000000";
                first.content=copy(marks);first.storageType=target;
                if(Coverage.active(target))first.coverageTint=tint;else delete first.coverageTint;
                if(target==="halftone")first.halftoneRecipe=Tone.defaults();else delete first.halftoneRecipe;
                layer=first;
            }else if(r.mode==="rasterize"){
                // Sampler captured only the raw layer at unit opacity, ignoring
                // its presentation. Keep ID, visibility, opacity, mask, style,
                // clip, group, and other properties without baking them twice.
                first.content=copy(marks);first.storageType="raster";layer=first;
            }else if(r.mode==="transfer"){
                const upper=before.find(v=>v.id===r.ids[1]);
                if(!upper||!upper.content.length||first.storageType==="vector")return false;
                // Exact sampled alpha already includes the two layer opacities.
                // Preserve lower identity/name/tag and avoid applying opacity twice.
                first.content=copy(marks);first.storageType="raster";first.opacity=100;delete first.fill;
                upper.content=[];layer=upper;
            }else if(r.mode==="visible-copy"){
                if(before.length>=128)return false;
                layer=newLayer(record.nextLayerId++,copy(marks));layer.storageType="raster";layer.name="Visible Composite";
                // Copy only: retain every source, lock, group, mask and hidden
                // layer byte-for-byte. A new top-level raster is independent.
                record.layers=before.concat([layer]);
            }else{
                layer=newLayer(record.nextLayerId++,copy(marks));layer.storageType="raster";layer.name=r.mode==="visible"?"Merged Visible":r.mergeName||first.name;
                if(r.folderId)layer.folderId=r.folderId;if(r.mode!=="visible"&&first.tagId)layer.tagId=first.tagId;
                const retained=before.filter(v=>!r.ids.includes(v.id));retained.splice(r.mode==="visible"?retained.length:Math.min(at,retained.length),0,layer);
                record.layers=retained;if(r.mergeFolders.length){record.layerFolders=copy(entry.afterFolders);if(!unchangedClipRelations(b,record))return false;}
            }
            record.selectedLayerId=layer.id;record.selectedFolderId="";const stats=inkStats(record);
            if(stats.strokes>maxDocumentStrokes||stats.layers>maxStrokeLayers||stats.runs>32768||JSON.stringify(record.layers).length>780000){notice="MERGED ARTWORK DOCUMENT LIMIT // NO CHANGE";return false;}
            output=copy(layer);entry.after=copy(record.layers);entry.selectedAfter=layer.id;return true;
        }))return false;
        clearLayerMerge();pushArtworkHistory(b.id,entry);notice=flatten?"IMAGE FLATTENED // ALL SOURCE LAYERS REPLACED // UNDO AVAILABLE":r.mode.startsWith("convert-")?"LAYER CONVERTED // ORIGINAL ID RETAINED // UNDO AVAILABLE":r.mode==="rasterize"?"LAYER RASTERIZED // ORIGINAL ID AND SETTINGS RETAINED // UNDO AVAILABLE":r.mode==="visible-copy"?"VISIBLE COMPOSITE COPIED // ORIGINALS RETAINED // UNDO AVAILABLE":r.mode==="transfer"?"TRANSFERRED TO LOWER LAYER // UNDO AVAILABLE":"MERGED "+r.ids.length+" LAYERS // UNDO AVAILABLE";return !!output;
    }
    function replayFlatten(record,entry,reverse){
        if(JSON.stringify(folders(record))!==JSON.stringify(reverse?[]:entry.beforeFolders)||JSON.stringify(record.layers)!==JSON.stringify(reverse?entry.after:entry.before))return false;
        record.layers=copy(reverse?entry.before:entry.after);record.layerFolders=copy(reverse?entry.beforeFolders:[]);record.selectedLayerId=reverse?entry.selectedBefore:entry.selectedAfter;record.selectedFolderId=reverse?entry.folderBefore:"";return true;
    }
    function replayMerge(record,entry,reverse){
        if(JSON.stringify(folders(record))!==(entry.beforeFolders?JSON.stringify(reverse?entry.afterFolders:entry.beforeFolders):entry.foldersSignature)||JSON.stringify(record.layers)!==JSON.stringify(reverse?entry.after:entry.before))return false;
        if(entry.beforeFolders)record.layerFolders=copy(reverse?entry.beforeFolders:entry.afterFolders);record.layers=copy(reverse?entry.before:entry.after);record.selectedLayerId=reverse?entry.selectedBefore:entry.selectedAfter;record.selectedFolderId=reverse?entry.folderBefore:"";return true;
    }
    function hitCandidates(b){
        const layers=layerList(b),ops=Folders.build(b,layers.filter(l=>l.content.length).map(l=>({layer:l,item:l.id})))??[];
        return ops.filter(op=>op.kind==="layer").reverse().map(op=>{const l=layers.find(v=>v.id===op.item),path=Folders.ancestors(b,l)??[];const base=op.clipped?layers.find(v=>v.id===op.clipBaseId):null,clipScope=op.clipped&&op.clipBaseId?.startsWith("folder-")?Folders.folderScope(b,op.clipBaseId):null;return {layer:l,clipBase:base??null,clipScope:clipScope,opacity:l.opacity/100*path.reduce((n,f)=>n*(f.opacity??100)/100,1)*(base?base.opacity/100:1)};});
    }
    // Select an actual visible vector mark layer, not the guide.
    // Raster or masked layers await exact sampling, rather than inferred hits.
    function selectAt(x,y){
        if(!Number.isFinite(x)||!Number.isFinite(y))return false;
        const layers=layerList(selectedBoard);
        function within(mark){const points=mark.points,r=mark.width/2;for(let i=0;i<points.length;i++){
            const a=points[i],b=points[Math.max(0,i-1)],dx=a[0]-b[0],dy=a[1]-b[1],den=dx*dx+dy*dy;
            const t=den?Math.max(0,Math.min(1,((x-b[0])*dx+(y-b[1])*dy)/den)):0;
            if(Math.hypot(x-(b[0]+t*dx),y-(b[1]+t*dy))<=r)return true;
        }return false;}
        for(let i=layers.length-1;i>=0;i--){const l=layers[i];if(!Folders.visible(selectedBoard,l)||l.opacity===0||l.clipBaseId||Folders.ancestors(selectedBoard,l)?.some(f=>f.mask?.enabled))continue;
            if(l.content.slice().reverse().some(m=>TextPolicy.hit(m,x,y)))return selectLayer(l.id);
            if(l.content.some(m=>m.kind!=="stroke"||m.tool==="eraser"||m.tool==="spray"||m.tool==="figure"))continue;
            if(l.content.some(within))return selectLayer(l.id);
        }
        notice="NO SUPPORTED VECTOR HIT";return false;
    }
    function selectLayer(id){if(Cels.isCel(selectedBoard,id))return selectAnimationCel(id);if(!PerspectiveLayer.isLayer(layerList(selectedBoard).find(l=>l.id===id)))endPerspectiveEdit();if(id!==maskEditLayerId)leaveLayerMask();return editLayers(b=>{if(!b.layers.some(l=>l.id===id))return false;b.selectedLayerId=id;b.selectedFolderId="";return true;});}
    function folders(board){return board?.layerFolders??[];}
    function selectedFolder(board){return folders(board).find(f=>f.id===board?.selectedFolderId)??null;}
    // P6 is a top-first visual stack. Storage/render/export remain bottom-first.
    function layerRows(board){return Folders.rows(board,layerList(board),true);}
    function folderDepth(board,id){let n=0;const fs=folders(board);while(id){const f=fs.find(x=>x.id===id);if(!f||++n>8)return 99;id=f.parentId;}return n;}
    function createFolder(){return editLayers(b=>{const fs=folders(b),serial=b.nextLayerFolderId??1,parent=b.selectedFolderId||(b.layers.find(l=>l.id===b.selectedLayerId)?.folderId??"");if(fs.length>=64||serial>=1000000000||folderDepth(b,parent)>=8||Folders.folderLocked(b,parent)){notice="FOLDER LIMIT OR LOCKED";return false;}const folder={id:"folder-"+serial,name:"Folder "+serial,parentId:parent,collapsed:false,visible:true,locked:false,opacity:100,blendMode:"normal"};b.layerFolders=fs.concat([folder]);b.nextLayerFolderId=serial+1;b.selectedFolderId=folder.id;return true;});}
    function createFolderForSelectedLayer(){
        const b=selectedBoard;if(!b||printMark(b)||pendingPrintStack||pendingPrint||pendingStroke||pendingRaster||pendingLasso||pendingGradient||pendingBlend||transformDraft||maskEditing){notice="FINISH ACTIVE EDIT BEFORE GROUPING";return false;}
        const active=selectedFolder(b)??(b.selectedLayerId?selectedLayer(b):null);
        const ids=rowSelectionIds.slice();if(active&&!ids.includes(active.id))ids.push(active.id);
        const plan=Folders.groupPlan(Object.assign({},b,{layers:layerList(b)}),ids,b.nextLayerFolderId??1);
        if(!plan.ok){notice=plan.reason;return false;}
        const entry=Object.assign({kind:"folder-group",selectedBefore:b.selectedLayerId??"",folderBefore:b.selectedFolderId??"",
            selectedAfter:b.selectedLayerId??"",folderAfter:active&&active.id.startsWith("layer-")? "":plan.folder.id,setBefore:copy(rowSelectionIds)},plan);
        if(!editLayers(record=>Folders.replayGroup(record,entry,false))){notice=notice||"GROUP SOURCE CHANGED";return false;}
        clearLayerMerge();pushArtworkHistory(b.id,entry);notice="FOLDER CREATED // UNDO AVAILABLE";return true;
    }

    function ungroupFoldersPlan(){
        const b=selectedBoard;if(!b||printMark(b)||pendingPrintStack||pendingPrint||pendingStroke||pendingRaster||pendingLasso||pendingGradient||pendingBlend||transformDraft||maskEditing)return {ok:false,reason:"FINISH ACTIVE EDIT BEFORE UNGROUPING"};
        const ids=rowSelectionIds.slice();if(b.selectedFolderId&&!ids.includes(b.selectedFolderId))ids.push(b.selectedFolderId);
        return Folders.ungroupPlan(Object.assign({},b,{layers:layerList(b)}),ids);
    }
    function ungroupSelectedFolders(){
        const b=selectedBoard,plan=ungroupFoldersPlan();if(!plan.ok){notice=plan.reason;return false;}
        const entry=Object.assign({kind:"folder-ungroup",selectedBefore:b.selectedLayerId??"",folderBefore:b.selectedFolderId??"",
            selectedAfter:plan.firstChild||b.selectedLayerId||"",setBefore:copy(rowSelectionIds)},plan);
        if(!editLayers(record=>Folders.replayUngroup(record,entry,false))){notice=notice||"UNGROUP SOURCE CHANGED";return false;}
        clearLayerMerge();pushArtworkHistory(b.id,entry);notice="FOLDERS UNGROUPED // CONTENT PRESERVED // UNDO AVAILABLE";return true;
    }

    function selectFolder(id){endPerspectiveEdit();leaveLayerMask();return editLayers(b=>{if(!folders(b).some(f=>f.id===id))return false;b.selectedFolderId=id;return true;});}
    function folderLocked(board,id){return Folders.folderLocked(board,id);}
    function setFolderVisible(id,value){if(selectedBoard?.soloVisibility){notice="RESTORE SOLO VISIBILITY FIRST // ALT+CLICK SOLO EYE";return false;}if(typeof value!=="boolean")return false;return editLayers(b=>{const f=folders(b).find(v=>v.id===id);if(!f)return false;f.visible=value;return true;});}
    function setFolderLocked(id,value){if(typeof value!=="boolean")return false;const old=selectedBoard;if(value){const layer=selectedLayer(old);if((selectedFolder(old)?Folders.folderPath(old,selectedFolder(old).id):Folders.ancestors(old,layer))?.some(f=>f.id===id)){cancelStroke();pendingGradient=null;}}return editLayers(b=>{const f=folders(b).find(v=>v.id===id);if(!f||Folders.folderLocked(b,f.parentId??""))return false;f.locked=value;return true;});}
    function setFolderOpacity(id,value){if(!Number.isFinite(value))return false;return editLayers(b=>{const f=folders(b).find(v=>v.id===id);if(!f||Folders.folderLocked(b,id))return false;f.opacity=Math.max(0,Math.min(100,Math.round(value)));return true;});}
    function setFolderBlend(id,value){
        const b=selectedBoard,f=folders(b).find(v=>v.id===id);
        if(!b||!f||!Blend.validFolderMode(value)||Folders.folderLocked(b,id)||pendingStroke||pendingRaster||pendingLasso||pendingGradient||pendingBlend||transformDraft||maskEditing)return false;
        const prior=f.blendMode??null;if((prior??"normal")===value)return true;
        if(value!=="normal"&&layerList(b).some(l=>l.clipBaseId===id)){notice="REMOVE FOLDER CLIPPING BEFORE CHANGING BLEND MODE";return false;}
        const entry={kind:"folder-blend",folderId:id,from:prior,to:value};
        if(!editLayers(record=>replayFolderBlend(record,entry,false)))return false;
        pushArtworkHistory(b.id,entry);return true;
    }
    function replayFolderBlend(record,entry,reverse){
        const f=folders(record).find(v=>v.id===entry.folderId),from=reverse?entry.to:entry.from,to=reverse?entry.from:entry.to;
        if(!f||Folders.folderLocked(record,f.id)||(f.blendMode??null)!==from||to!==null&&!Blend.validFolderMode(to))return false;
        if((to??"normal")!=="normal"&&layerList(record).some(l=>l.clipBaseId===f.id)){notice="REMOVE FOLDER CLIPPING BEFORE CHANGING BLEND MODE";return false;}
        if(to===null)delete f.blendMode;else f.blendMode=to;return true;
    }
    function renameFolder(id,value){if(!validName(value))return false;return editLayers(b=>{const f=folders(b).find(v=>v.id===id);if(!f||Folders.folderLocked(b,id))return false;f.name=value.trim();return true;});}
    function toggleFolder(id){return editLayers(b=>{const f=folders(b).find(v=>v.id===id);if(!f)return false;f.collapsed=!f.collapsed;return true;});}
    function moveLayerToFolder(id,folderId){return moveLayerAt(id,folderId,"",true,true);}
    function placeLayer(record,id,folderId,index){
        const source=record.layers.findIndex(v=>v.id===id),layer=record.layers[source];
        if(!layer||Folders.locked(record,layer)||Folders.folderLocked(record,folderId)||!Number.isInteger(index)||index<0||index>=record.layers.length)return false;
        const before=Object.assign({},record,{layers:record.layers.map(v=>Object.assign({},v))});
        record.layers.splice(source,1);layer.folderId=folderId;record.layers.splice(index,0,layer);
        if(!unchangedClipRelations(before,record)){notice="MOVE CLIPPING BASE AND DEPENDENTS TOGETHER";return false;}return true;
    }
    function moveLayerAt(id,folderId,anchorId="",after=true,keepIndex=false){
        const board=selectedBoard;if(!board||pendingStroke||pendingGradient||!board.layers)return false;
        const layer=board.layers.find(l=>l.id===id),from=board.layers.findIndex(l=>l.id===id);
        if(!layer||Folders.locked(board,layer)||Folders.folderLocked(board,folderId)||anchorId===id)return false;
        const remain=board.layers.filter(l=>l.id!==id);let dest=after?remain.length:0;
        if(anchorId){const anchor=remain.findIndex(l=>l.id===anchorId);if(anchor<0||(remain[anchor].folderId??"")!==folderId)return false;dest=anchor+(after?1:0);}
        else if(folderId){if(after){for(let i=remain.length-1;i>=0;i--){if(Folders.ancestors(board,remain[i])?.some(f=>f.id===folderId)){dest=i+1;break;}}}else for(let i=0;i<remain.length;i++){if(Folders.ancestors(board,remain[i])?.some(f=>f.id===folderId)){dest=i;break;}}}
        if(keepIndex)dest=from;
        if(from===dest&&(layer.folderId??"")===folderId)return true;
        const entry={kind:"layer-move",layerId:id,fromIndex:from,toIndex:dest,fromFolder:layer.folderId??"",toFolder:folderId};
        if(!editLayers(b=>placeLayer(b,id,folderId,dest)))return false;
        const histories=copy(strokeHistories),history=histories[board.id]??{undo:[],redo:[]};
        entry.sequence=++editSequence;history.undo=history.undo.concat([entry]).slice(-64);history.redo=[];histories[board.id]=history;strokeHistories=histories;clearRegionRedos(board.id);return true;
    }
    function replayLayerMove(record,entry,reverse){
        const expectedIndex=reverse?entry.toIndex:entry.fromIndex,index=reverse?entry.fromIndex:entry.toIndex;
        const expectedFolder=reverse?entry.toFolder:entry.fromFolder,folderId=reverse?entry.fromFolder:entry.toFolder;
        const l=record.layers[expectedIndex];
        return !!l&&l.id===entry.layerId&&(l.folderId??"")===expectedFolder&&placeLayer(record,l.id,folderId,index);
    }
    function linkedMembers(b,l){return Links.members(layerList(b),l);}
    function layerLinked(b,l){return linkedMembers(b,l).length>1;}
    // A reference role changes sampling only, never the active editing target.
    function referencePlan(){
        const b=selectedBoard,l=selectedLayer(b);
        if(!b||b.selectedFolderId||pendingStroke||pendingRaster||pendingGradient||pendingBlend||transformDraft||maskEditing)return {ok:false,reason:"FINISH ACTIVE ARTWORK EDIT"};
        const ids=mergeSelectionIds.length?mergeSelectionIds:[l?.id].filter(v=>!!v),layers=ids.map(id=>layerList(b).find(v=>v.id===id));
        if(layers.some(v=>RgbaTile.mark(v)))return {ok:false,reason:"TILED RASTER // REFERENCE ROLE NOT AVAILABLE"};
        if(layers.some(v=>FileObject.isLayer(v)))return {ok:false,reason:"FILE OBJECT // REFERENCE ROLE NOT AVAILABLE"};
        if(!layers.length||layers.some(v=>!v||isGuideLayer(v)||Adjustment.isLayer(v)||Folders.locked(b,v)))return {ok:false,reason:"SELECT UNLOCKED ARTWORK LAYERS"};
        const on=layers.every(v=>v.referenceLayer===true);
        return {ok:true,ids:ids,on:on};
    }
    function replayReferenceLayer(record,entry,reverse){
        const from=reverse?entry.after:entry.before,to=reverse?entry.before:entry.after;
        for(const v of from){const l=record.layers.find(q=>q.id===v.id);if(!l||Adjustment.isLayer(l)||Folders.locked(record,l)||(l.referenceLayer??null)!==v.flag)return false;}
        for(const v of to){const l=record.layers.find(q=>q.id===v.id);if(v.flag===null)delete l.referenceLayer;else l.referenceLayer=v.flag;}
        return true;
    }
    function toggleReferenceLayer(){
        const b=selectedBoard,plan=referencePlan();if(!plan.ok){notice=plan.reason;return false;}
        const entry={kind:"layer-reference",before:plan.ids.map(id=>({id:id,flag:layerList(b).find(v=>v.id===id).referenceLayer??null})),after:plan.ids.map(id=>({id:id,flag:plan.on?null:true})),on:!plan.on};
        if(!editLayers(record=>replayReferenceLayer(record,entry,false)))return false;
        pushArtworkHistory(b.id,entry);notice=plan.on?"REFERENCE ROLE REMOVED":"REFERENCE LAYERS SET";return true;
    }
    function regionSource(board,target,mode){
        if(mode==="active")return target&&!isGuideLayer(target)?{ok:true,layers:[target],groups:false}:{ok:false,reason:"CHOOSE A LAYER"};
        if(mode==="visible")return {ok:true,layers:layerList(board).filter(l=>!isGuideLayer(l)),groups:true};
        if(mode!=="reference")return {ok:false,reason:"INVALID REGION SOURCE"};
        const marked=layerList(board).filter(l=>l.referenceLayer===true);
        const layers=marked.filter(l=>!Adjustment.isLayer(l)&&l.draftLayer!==true&&Folders.visible(board,l)&&l.opacity!==0&&(Folders.ancestors(board,l)??[]).every(v=>v.opacity!==0));
        if(!layers.length)return {ok:false,reason:"NO VISIBLE REFERENCE ARTWORK LAYERS"};
        // Clipped reference artwork must have its exact designated base too;
        // never sample an unrelated base or silently omit a clipped reference.
        if(layers.some(l=>l.clipBaseId?.startsWith("folder-")))return {ok:false,reason:"FOLDER CLIP REFERENCE // USE VISIBLE ARTWORK SOURCE"};
        if(layers.some(l=>l.clipBaseId&&!layers.some(base=>base.id===Folders.resolvedClip(board,l))))return {ok:false,reason:"REFERENCE CLIP REQUIRES ITS VISIBLE BASE ALSO MARKED REFERENCE"};
        return {ok:true,layers:layers,groups:true};
    }
    function linkPlan(){
        const b=selectedBoard,l=selectedLayer(b);
        function refuse(reason){return {ok:false,reason:reason};}
        if(!b||b.selectedFolderId||pendingStroke||pendingRaster||pendingGradient||pendingBlend||transformDraft||maskEditing)return refuse("FINISH ACTIVE ARTWORK EDIT");
        const ids=mergeSelectionIds.length?mergeSelectionIds:[l?.id].filter(v=>!!v),layers=ids.map(id=>layerList(b).find(v=>v.id===id));
        if(layers.some(v=>RgbaTile.mark(v)))return refuse("TILED RASTER // LINKED MOVE NOT YET SUPPORTED");
        if(!layers.length||layers.some(v=>!v||isGuideLayer(v)||FileObject.isLayer(v)||FillPaint.isLayer(v)||Adjustment.isLayer(v)||Folders.locked(b,v)||!Folders.visible(b,v)))return refuse("SELECT VISIBLE UNLOCKED LAYERS");
        const first=layers[0],same=!!first.linkGroupId&&layers.every(v=>v.linkGroupId===first.linkGroupId);
        if(same)return {ok:true,unlink:true,ids:ids};
        if(layers.length<2)return refuse("SHIFT-SELECT TWO OR MORE LAYERS");
        if(!layers.every(v=>(v.folderId??"")===(first.folderId??"")))return refuse("LINK LAYERS WITHIN THE SAME FOLDER");
        if((b.nextLinkGroupId??1)>=1000000000)return refuse("LINK GROUP ID LIMIT");
        return {ok:true,unlink:false,ids:ids};
    }
    function replayLayerLinks(record,entry,reverse){
        const from=reverse?entry.after:entry.before,to=reverse?entry.before:entry.after;
        for(const r of from){const l=record.layers.find(v=>v.id===r.id);if(!l||Folders.locked(record,l)||(l.linkGroupId??"")!==r.token)return false;}
        for(const r of to){const l=record.layers.find(v=>v.id===r.id);if(r.token)l.linkGroupId=r.token;else delete l.linkGroupId;}
        if(entry.next)record.nextLinkGroupId=Math.max(record.nextLinkGroupId??1,entry.next);
        return true;
    }
    function toggleLayerLink(){
        const b=selectedBoard,p=linkPlan();if(!p.ok){notice=p.reason;return false;}
        const serial=b.nextLinkGroupId??1,token=p.unlink?"":"link-"+serial;
        const entry={kind:"layer-link",before:p.ids.map(id=>({id:id,token:layerList(b).find(v=>v.id===id).linkGroupId??""})),after:p.ids.map(id=>({id:id,token:token})),next:p.unlink?0:serial+1,unlink:p.unlink};
        if(!editLayers(record=>replayLayerLinks(record,entry,false)))return false;
        pushArtworkHistory(b.id,entry);clearLayerMerge();notice=p.unlink?"LAYERS UNLINKED":"LAYERS LINKED // MOVE AS ONE";return true;
    }
    function linkedMovePlan(){
        const b=selectedBoard,l=selectedLayer(b),members=linkedMembers(b,l);
        function refuse(reason){return {ok:false,reason:reason};}
        if(!b||members.length<2||b.selectedFolderId||maskEditing||pendingStroke||pendingRaster||pendingGradient||pendingBlend)return refuse("SELECT LINKED ARTWORK LAYERS");
        if(members.some(v=>v.positionLocked))return refuse("LINKED MEMBER POSITION LOCKED");
        if(members.some(v=>Folders.locked(b,v)||!Folders.visible(b,v)))return refuse("LINKED MOVE REQUIRES ALL MEMBERS VISIBLE AND UNLOCKED");
        if(members.some(v=>(v.folderId??"")!==(l.folderId??"")))return refuse("LINKED MOVE REQUIRES ONE FOLDER");
        if(members.some(v=>regionHistories[regionKey(b,v)]?.current?.runs?.length))return refuse("DESELECT REGIONS ON ALL LINKED LAYERS");
        if(members.some(v=>v.content.some(m=>m.kind==="image")))return refuse("LINKED MOVE DOES NOT YET SUPPORT PAGE-ANCHORED IMAGES");
        const ids=members.map(v=>v.id);
        if(layerList(b).some(v=>v.clipBaseId&&ids.includes(v.id)!==ids.includes(Folders.resolvedClip(b,v))))return refuse("LINKED MOVE REQUIRES CLIPPING BASE AND DEPENDENTS TOGETHER");
        if(!members.some(v=>v.content.length||(v.mask?.version===2||v.mask?.content.length)))return refuse("LINKED LAYERS HAVE NO ARTWORK");
        return {ok:true,members:members,ids:ids};
    }
    function linkedMoveSourceValid(r){
        const b=selectedBoard,l=selectedLayer(b);if(!r||!b||!l||b.id!==r.boardId||l.id!==r.layerId||r.signature!==regionSignature(b)||r.width!==boardWidth(b)||r.height!==boardHeight(b)||r.groupId!==l.linkGroupId)return false;
        const plan=linkedMovePlan();return plan.ok&&JSON.stringify(plan.ids)===JSON.stringify(r.ids);
    }
    function beginLinkedMove(){
        const b=selectedBoard,l=selectedLayer(b),p=linkedMovePlan();if(!p.ok){notice=p.reason;return false;}
        const receipt={kind:"linked-move",boardId:b.id,layerId:l.id,groupId:l.linkGroupId,ids:p.ids,signature:regionSignature(b),width:boardWidth(b),height:boardHeight(b)};
        transformDraft={receipt:receipt,mode:"move",linked:true,dx:0,dy:0,sx:100,sy:100,angle:0,shear:0,selection:null,marks:[]};
        notice="DRAG LINKED LAYERS // APPLY OR CANCEL";return true;
    }
    function updateLinkedMove(changes){
        const d=transformDraft;if(!d?.linked||!linkedMoveSourceValid(d.receipt)){cancelTransform();notice="LINKED MOVE SOURCE CHANGED";return false;}
        const q=Object.assign({},d,changes);
        if(!Number.isInteger(q.dx)||!Number.isInteger(q.dy)||q.sx!==100||q.sy!==100||q.angle!==0||q.shear!==0)return false;
        const plan=linkedMovePlan(),result=Links.move(plan.members,q.dx,q.dy,d.receipt.width,d.receipt.height);
        if(!result.ok){notice=result.reason;return false;}
        q.marks=q.dx||q.dy?result.records:[];transformDraft=q;notice="LINKED MOVE PREVIEW // APPLY OR CANCEL";return true;
    }
    function replayLinkedMove(record,entry,reverse){
        const from=reverse?entry.after:entry.before,to=reverse?entry.before:entry.after;
        for(const r of from){const l=record.layers.find(v=>v.id===r.id);if(!l||l.linkGroupId!==entry.groupId||l.positionLocked||Folders.locked(record,l)||JSON.stringify(Links.snapshot(l))!==JSON.stringify(r))return false;}
        record.layers=record.layers.map(l=>{const r=to.find(v=>v.id===l.id);return r?Links.apply(l,r):l;});return true;
    }
    function applyLinkedMove(){
        const d=transformDraft,b=selectedBoard;if(!d?.linked||!linkedMoveSourceValid(d.receipt)||!d.marks.length){notice="NO VALID LINKED MOVE PREVIEW";return false;}
        const p=linkedMovePlan(),entry={kind:"linked-move",groupId:d.receipt.groupId,before:p.members.map(l=>Links.snapshot(l)),after:copy(d.marks)};
        if(!editLayers(record=>replayLinkedMove(record,entry,false)))return false;
        transformDraft=null;pushArtworkHistory(b.id,entry);notice="LINKED LAYERS MOVED // UNDO AVAILABLE";return true;
    }
    function vectorLayer(layer){return layer?.storageType==="vector";}
    function vectorLayersValid(layers){return !layers?.some(l=>vectorLayer(l)&&(!Array.isArray(l.content)||!l.content.every(m=>m.kind==="text"||m.kind==="stroke"&&m.tool!=="pixel"&&!("clip" in m))));}
    function coverageLayer(layer){return Coverage.active(layer?.storageType);}
    function canProtectAlpha(layer=selectedLayer(selectedBoard)){const b=selectedBoard;return !!b&&!b.selectedFolderId&&Alpha.permitted(layer)&&!Folders.locked(b,layer)&&!pendingStroke&&!pendingRaster&&!pendingGradient&&!pendingBlend&&!transformDraft&&!maskEditing;}
    function replayProtectAlpha(record,entry,reverse){const l=record.layers.find(v=>v.id===entry.layerId),expected=reverse?entry.to:entry.from;if(!Alpha.permitted(l)||Folders.locked(record,l)||!!l.protectAlpha!==expected)return false;const value=reverse?entry.from:entry.to;if(value)l.protectAlpha=true;else delete l.protectAlpha;return true;}
    function toggleProtectAlpha(){const b=selectedBoard,l=selectedLayer(b);if(!canProtectAlpha(l)){notice="PROTECT ALPHA REQUIRES AN UNLOCKED COLOR RASTER LAYER";return false;}
        const entry={kind:"protect-alpha",layerId:l.id,from:!!l.protectAlpha,to:!l.protectAlpha};if(!editLayers(record=>replayProtectAlpha(record,entry,false)))return false;pushArtworkHistory(b.id,entry);notice=entry.to?"PROTECT ALPHA ON // RECOLOR EXISTING PIXELS":"PROTECT ALPHA OFF";return true;}
    function replayCoverageTint(record,entry,reverse){const l=record.layers.find(v=>v.id===entry.layerId),expected=reverse?entry.to:entry.from;if(!coverageLayer(l)||Folders.locked(record,l)||l.coverageTint!==expected)return false;l.coverageTint=reverse?entry.from:entry.to;return true;}
    function setCoverageTint(id,hex){const b=selectedBoard,l=layerList(b).find(v=>v.id===id);if(!coverageLayer(l)||!Coverage.validTint(hex)||Folders.locked(b,l))return false;const to=hex.toLowerCase();if(l.coverageTint===to)return true;const entry={kind:"layer-coverage-tint",layerId:id,from:l.coverageTint,to:to};if(!editLayers(record=>replayCoverageTint(record,entry,false)))return false;pushArtworkHistory(b.id,entry);return true;}
    function replayHalftoneRecipe(record,entry,reverse){
        const l=record.layers.find(v=>v.id===entry.layerId),expected=reverse?entry.to:entry.from,value=reverse?entry.from:entry.to;
        if(l?.storageType!=="halftone"||Folders.locked(record,l)||JSON.stringify(Tone.normalize(l.halftoneRecipe))!==JSON.stringify(Tone.normalize(expected))||!Tone.normalize(value))return false;
        l.halftoneRecipe=copy(value);return true;
    }
    function setHalftoneRecipe(boardId,layerId,expected,input){
        const b=selectedBoard,l=layerList(b).find(v=>v.id===layerId),to=Tone.normalize(input);
        if(!b||b.id!==boardId||b.selectedLayerId!==layerId||b.selectedFolderId||l?.storageType!=="halftone"||Folders.locked(b,l)||pendingStroke||pendingRaster||pendingGradient||pendingBlend||transformDraft||!to||JSON.stringify(l.halftoneRecipe)!==JSON.stringify(expected)){notice="HALFTONE SOURCE CHANGED OR LOCKED";return false;}
        if(JSON.stringify(to)===JSON.stringify(Tone.normalize(expected)))return true;
        const entry={kind:"halftone-recipe",layerId:layerId,from:copy(expected),to:to};
        if(!editLayers(record=>replayHalftoneRecipe(record,entry,false)))return false;pushArtworkHistory(b.id,entry);return true;
    }
    function rgbaTileMark(layer){return RgbaTile.mark(layer);}
    function wantsRgbaTile(b,l){return !!RgbaTile.mark(l)||rgbaTileEnabled&&b?.metadata?.colorExpression==="RGB"&&l?.storageType==="raster"&&!l.content.length;}
    function rgbaTileAdmissible(b,l){if(!wantsRgbaTile(b,l)||!rgbaTileEnabled||l.linkGroupId||b.metadata?.colorExpression!=="RGB"||b.width>8192||b.height>8192||b.width*b.height>16000000)return false;const n=b.layers.filter(v=>RgbaTile.mark(v)).length+(RgbaTile.mark(l)?0:1);return n<=32&&n*b.width*b.height<=128000000;}
    function rasterLayer(layer){const m=layer?.content??[];return coverageLayer(layer)||layer?.storageType==="raster"||m.length>0&&m.every(v=>["raster-patch","raster-cut","raster-keep"].includes(v.kind));}
    function layerType(layer){if(FillPaint.isLayer(layer))return "Fill";if(FileObject.isLayer(layer))return "File Object R"+layer.content[0].object.revision;if(RulerFrame.isLayer(layer))return layer.rulerFrame.kind==="frame"?"Frame Guide":"Ruler Guide";if(RgbaTile.mark(layer))return "Tiled Raster";if(layer?.content?.[0]?.cmyk)return "CMYK Print";if(PerspectiveLayer.isLayer(layer))return layer.perspective3d.role==="stage"?"3D Stage":layer.perspective3d.role==="plane"?"3D Plane":"3D Box";if(Adjustment.isLayer(layer))return "Adjustment";if(coverageLayer(layer))return layer.storageType==="halftone"?"Halftone":layer.storageType==="coverage8"?"8-bit":"1-bit";if(vectorLayer(layer))return "Vector";if(layer?.storageType==="raster")return "Raster";const marks=layer?.content??[];if(marks.length&&marks.every(m=>m.kind==="raster-patch"||m.kind==="raster-cut"||m.kind==="raster-keep"))return "Raster";if(marks.length&&marks.every(m=>m.kind==="text"))return "Text";if(!marks.length)return "Empty";if(marks.every(m=>m.kind==="image"))return "Image";if(marks.every(m=>m.kind==="stroke"))return "Vector";if(marks.every(m=>m.kind==="region-fill"))return "Fill";return "Artwork";}
    // Solo is an actual visibility transaction, not a second renderer.
    // Keep exact original visibility in the editable archive until restored.
    function visibilityRows(b){return layerList(b).map(l=>({id:l.id,visible:l.visible!==false})).concat(folders(b).map(f=>({id:f.id,visible:f.visible!==false})));}
    function applyVisibilityRows(b,rows){
        const byId=new Map(rows.map(v=>[v.id,v.visible]));
        for(const l of layerList(b).concat(folders(b)))if(byId.has(l.id))l.visible=byId.get(l.id);else return false;
        return byId.size===layerList(b).length+folders(b).length;
    }
    function soloProjection(b,state){
        const ls=layerList(b),fs=folders(b),before=new Map(state.rows.map(v=>[v.id,v.visible]));
        const target=ls.find(l=>l.id===state.target),folder=fs.find(f=>f.id===state.target),shown=new Set();
        if(target){
            shown.add(target.id);for(const f of Folders.ancestors(b,target)??[])shown.add(f.id);
            const base=Folders.resolvedClip(b,target);if(base){shown.add(base);if(base.startsWith("folder-")){const scope=Folders.folderScope(b,base);if(!scope)return null;for(const l of scope.layers)if(before.get(l.id))shown.add(l.id);for(const f of scope.board.layerFolders)if(before.get(f.id))shown.add(f.id);}}
        }else if(folder){
            for(const f of Folders.folderPath(b,folder.id)??[])shown.add(f.id);
            for(const l of ls)if(Folders.ancestors(b,l)?.some(f=>f.id===folder.id)&&before.get(l.id))shown.add(l.id);
            for(const f of fs)if(Folders.folderPath(b,f.id)?.some(v=>v.id===folder.id)&&before.get(f.id))shown.add(f.id);
        }else return null;
        return visibilityRows(b).map(v=>({id:v.id,visible:shown.has(v.id)}));
    }
    function soloValid(b){
        if(!b?.soloVisibility)return true;
        const q=b.soloVisibility,rows=visibilityRows(b);
        if(!q||Object.keys(q).sort().join(",")!=="rows,target,version"||q.version!==1||typeof q.target!=="string"||!Array.isArray(q.rows)||q.rows.length!==rows.length||q.rows.some((v,i)=>v?.id!==rows[i].id)||b.animation||printMark(b))return false;
        const ids=new Set(rows.map(v=>v.id));
        if(q.rows.some(v=>!v||Object.keys(v).sort().join(",")!=="id,visible"||typeof v.visible!=="boolean"||!ids.delete(v.id)))return false;
        const expected=soloProjection(b,q);return !!expected&&JSON.stringify(expected)===JSON.stringify(rows);
    }
    function soloAvailable(b,id){
        if(!b||b.animation||printMark(b)||pendingStroke||pendingRaster||pendingLasso||pendingGradient||pendingBlend||transformDraft||maskEditing)return false;
        if(b.soloVisibility?.target===id)return true;
        const l=layerList(b).find(v=>v.id===id);
        return !!folders(b).find(f=>f.id===id)||!!l&&!Adjustment.isLayer(l)&&!isGuideLayer(l)&&(!l.clipBaseId||!!Folders.resolvedClip(b,l));
    }
    function visibilitySnapshot(b){return {rows:visibilityRows(b),solo:copy(b.soloVisibility??null)};}
    function replaySolo(record,entry,reverse){
        const from=reverse?entry.to:entry.from,to=reverse?entry.from:entry.to;
        if(JSON.stringify(visibilitySnapshot(record))!==JSON.stringify(from)||!applyVisibilityRows(record,to.rows))return false;
        if(to.solo)record.soloVisibility=copy(to.solo);else delete record.soloVisibility;
        return soloValid(record);
    }
    function toggleSolo(id){
        const b=selectedBoard;if(!soloAvailable(b,id))return false;
        const from=visibilitySnapshot(b),prior=b.soloVisibility,original=copy(prior?.rows??from.rows);
        const state=prior?.target===id?null:{version:1,target:id,rows:original};
        const projected=state?soloProjection(b,state):original;if(!projected)return false;
        const to={rows:projected,solo:state},entry={kind:"layer-solo",from:from,to:to};
        if(!editLayers(record=>replaySolo(record,entry,false)))return false;
        pushArtworkHistory(b.id,entry);notice=state?"SOLO // ALT+CLICK EYE AGAIN TO RESTORE VISIBILITY":"ORIGINAL VISIBILITY RESTORED";return true;
    }
    function setLayerVisible(id,value){if(selectedBoard?.soloVisibility){notice="RESTORE SOLO VISIBILITY FIRST // ALT+CLICK SOLO EYE";return false;}if(Cels.isCel(selectedBoard,id)){notice="USE CEL STRIP TO CHANGE VISIBLE CEL";return false;}if(printMark())return requestPrintStack("visible",id,value);return editLayers(b=>{const layer=b.layers.find(l=>l.id===id);if(!layer||typeof value!=="boolean")return false;layer.visible=value;return true;});}
    function layerFillSupported(l){return Style.fillSupported(l);}
    function canSetLayerFill(l=selectedLayer(selectedBoard)){
        const b=selectedBoard;return !!b&&Style.fillSupported(l)&&!printMark(b)&&!Folders.locked(b,l)&&!pendingStroke&&!pendingRaster&&!pendingPrint&&!pendingPrintStack&&!pendingLasso&&!pendingGradient&&!pendingBlend&&!transformDraft&&!maskEditing;
    }
    function setLayerFill(id,value){
        const b=selectedBoard,l=layerList(b).find(v=>v.id===id);
        if(!l||!canSetLayerFill(l)||!Number.isInteger(value)||value<0||value>100)return false;
        if((l.fill??100)===value)return true;
        const from=layerPropertiesRecord(l),to=copy(from);if(value===100)delete to.fill;else to.fill=value;
        const entry={kind:"layer-properties",layerId:id,storageType:l.storageType??"",from:from,to:to};
        if(!editLayers(r=>replayLayerProperties(r,entry,false)))return false;pushArtworkHistory(b.id,entry);notice="LAYER FILL UPDATED // UNDO AVAILABLE";return true;
    }
    function setLayerOpacity(id,value){if(printMark())return requestPrintStack("opacity",id,Math.max(0,Math.min(100,Math.round(value))));return editLayers(b=>{const layer=b.layers.find(l=>l.id===id);if(!layer||Folders.locked(b,layer)||!Number.isFinite(value))return false;layer.opacity=Math.max(0,Math.min(100,Math.round(value)));return true;});}
    function renameLayer(id,value){if(!validName(value))return false;return editLayers(b=>{const layer=b.layers.find(l=>l.id===id);if(!layer||Folders.locked(b,layer))return false;layer.name=value.trim();return true;});}
    // Exact, type-aware local transaction for Layer Properties. Keep raw
    // property presence on replay so legacy optional fields are not invented.
    function positionLockEligible(b,l){return !!b&&!!l&&!FillPaint.isLayer(l)&&!printMark(b)&&!Adjustment.isLayer(l)&&!PerspectiveLayer.isLayer(l);}
    function canSetPositionLock(b,l){return positionLockEligible(b,l)&&!Folders.locked(b,l)&&!pendingStroke&&!pendingRaster&&!pendingLasso&&!pendingGradient&&!pendingBlend&&!transformDraft&&!maskEditing;}
    function setLayerPositionLocked(id,on){
        const b=selectedBoard,l=layerList(b).find(v=>v.id===id);
        if(typeof on!=="boolean"||!canSetPositionLock(b,l))return false;
        if(!!l.positionLocked===on)return true;
        const from=layerPropertiesRecord(l),to=copy(from);
        if(on)to.positionLocked=true;else delete to.positionLocked;
        const entry={kind:"layer-properties",layerId:id,storageType:l.storageType??"",from:from,to:to};
        if(!editLayers(record=>replayLayerProperties(record,entry,false)))return false;
        pushArtworkHistory(b.id,entry);notice=on?"LAYER POSITION LOCKED // PAINTING STILL AVAILABLE":"LAYER POSITION UNLOCKED";return true;
    }
    function shapeFillLayer(l){
        const m=l?.content?.[0];return l?.content?.length===1&&m?.kind==="stroke"&&m.tool==="figure"&&!m.erase&&["rectangle","ellipse","polygon","star"].includes(m.figure?.mode);
    }
    function shapeFillRecipe(figure){return figure?.fillRecipe??FillPaint.seed("solid",{hex:figure.fillHex,alpha:figure.fillAlpha},{hex:"#ffffff",alpha:255});}
    function layerPropertiesRecord(l){
        if(!l)return null;
        const keys=["name","opacity","fill","blendMode","tagId","draftLayer","coverageTint","halftoneRecipe","adjustment","positionLocked"],v={};
        for(const key of keys)if(Object.prototype.hasOwnProperty.call(l,key))v[key]=copy(l[key]);
        if(FillPaint.isLayer(l))v.fillRecipe=copy(l.content[0].recipe);else if(l.fillRecipe)v.fillRecipe=copy(l.fillRecipe);
        if(shapeFillLayer(l))v.shapeFigure=copy(l.content[0].figure);else if(l.shapeFigure)v.shapeFigure=copy(l.shapeFigure);
        return v;
    }
    function normalizedLayerProperties(l,input,b){
        if(!l||!input||!validName(input.name)||!Number.isInteger(input.opacity)||input.opacity<0||input.opacity>100||typeof input.draftLayer!=="boolean"||!Blend.validMode(input.blendMode)||!tagList(b).some(t=>t.id===input.tagId))return null;
        if((isGuideLayer(l)||Adjustment.isLayer(l))&&input.blendMode!=="normal")return null;
        const from=layerPropertiesRecord(l),to=copy(from);
        to.name=input.name.trim();to.opacity=input.opacity;
        if(Object.prototype.hasOwnProperty.call(input,"fill")){
            if(!Style.fillSupported(l)||!Number.isInteger(input.fill)||input.fill<0||input.fill>100)return null;
            if((from.fill??100)!==input.fill){if(input.fill===100)delete to.fill;else to.fill=input.fill;}
        }
        if((from.blendMode??"normal")!==input.blendMode)to.blendMode=input.blendMode;
        if((from.tagId??"none")!==input.tagId)to.tagId=input.tagId;
        if(Object.prototype.hasOwnProperty.call(input,"shapeFill")){
            if(!shapeFillLayer(l)||typeof input.shapeFill.enabled!=="boolean"||!FillPaint.valid(input.shapeFill.recipe))return null;
            const f=to.shapeFigure,q=input.shapeFill.recipe;
            if(f.fill!==input.shapeFill.enabled||Timelapse.stable(shapeFillRecipe(f))!==Timelapse.stable(q)){
                f.fill=input.shapeFill.enabled;
                f.fillRecipe=copy(q);f.fillAlpha=255;f.fillHex=q.colorA.hex;
            }
        }
        if(Object.prototype.hasOwnProperty.call(input,"fillRecipe")){if(!FillPaint.isLayer(l)||!FillPaint.valid(input.fillRecipe))return null;to.fillRecipe=copy(input.fillRecipe);}
        if(Object.prototype.hasOwnProperty.call(input,"positionLocked")){
            if(typeof input.positionLocked!=="boolean"||!positionLockEligible(b,l))return null;
            if(input.positionLocked)to.positionLocked=true;else delete to.positionLocked;
        }
        if(!!from.draftLayer!==input.draftLayer){if(input.draftLayer)to.draftLayer=true;else delete to.draftLayer;}
        if(coverageLayer(l)){
            if(!Coverage.validTint(input.coverageTint))return null;
            if(from.coverageTint.toLowerCase()!==input.coverageTint.toLowerCase())to.coverageTint=input.coverageTint.toLowerCase();
        }
        if(l.storageType==="halftone"){
            const v=Tone.normalize(input.halftoneRecipe);if(!v)return null;to.halftoneRecipe=v;
        }
        if(Adjustment.isLayer(l)){
            if(!Adjustment.valid(input.adjustment))return null;to.adjustment=copy(input.adjustment);
        }
        return layerPropertiesRecord(to);
    }
    function replayLayerProperties(record,entry,reverse){
        const l=record.layers.find(v=>v.id===entry.layerId),from=reverse?entry.to:entry.from,to=reverse?entry.from:entry.to;
        if(!l||Folders.locked(record,l)||(l.storageType??"")!==entry.storageType||Timelapse.stable(layerPropertiesRecord(l))!==Timelapse.stable(from))return false;
        if(to.tagId&&!tagList(record).some(t=>t.id===to.tagId))return false;
        if(FillPaint.isLayer(l)){if(!FillPaint.valid(to.fillRecipe))return false;l.content=[{kind:"fill-layer",recipe:copy(to.fillRecipe)}];}
        if(shapeFillLayer(l)){if(!validFigure(to.shapeFigure))return false;l.content[0].figure=copy(to.shapeFigure);}
        for(const key of ["name","opacity","fill","blendMode","tagId","draftLayer","coverageTint","halftoneRecipe","adjustment","positionLocked"]){
            if(Object.prototype.hasOwnProperty.call(to,key))l[key]=copy(to[key]);else delete l[key];
        }
        return true;
    }
    function setLayerProperties(boardId,layerId,expected,input){
        const b=selectedBoard,l=layerList(b).find(v=>v.id===layerId);
        if(!b||b.id!==boardId||!l||Folders.locked(b,l)||pendingStroke||pendingRaster||pendingLasso||pendingGradient||pendingBlend||transformDraft||maskEditing||Timelapse.stable(layerPropertiesRecord(l))!==Timelapse.stable(expected)){notice="LAYER PROPERTIES SOURCE CHANGED OR LOCKED";return false;}
        const to=normalizedLayerProperties(l,input,b);if(!to){notice="INVALID LAYER PROPERTIES";return false;}
        if(Timelapse.stable(expected)===Timelapse.stable(to))return true;
        const entry={kind:"layer-properties",layerId:layerId,storageType:l.storageType??"",from:copy(expected),to:to};
        if(!editLayers(record=>replayLayerProperties(record,entry,false)))return false;
        pushArtworkHistory(b.id,entry);notice="LAYER PROPERTIES UPDATED // UNDO AVAILABLE";return true;
    }
    function folderPropertiesRecord(f){if(!f)return null;const v={name:f.name};if(Object.prototype.hasOwnProperty.call(f,"opacity"))v.opacity=f.opacity;return v;}
    function replayFolderProperties(record,entry,reverse){
        const f=folders(record).find(v=>v.id===entry.folderId),from=reverse?entry.to:entry.from,to=reverse?entry.from:entry.to;
        if(!f||Folders.folderLocked(record,f.id)||Timelapse.stable(folderPropertiesRecord(f))!==Timelapse.stable(from))return false;
        f.name=to.name;if(Object.prototype.hasOwnProperty.call(to,"opacity"))f.opacity=to.opacity;else delete f.opacity;return true;
    }
    function setFolderProperties(boardId,id,expected,input){
        const b=selectedBoard,f=folders(b).find(v=>v.id===id);
        if(!b||b.id!==boardId||!f||Folders.folderLocked(b,id)||pendingStroke||pendingRaster||pendingLasso||pendingGradient||pendingBlend||transformDraft||maskEditing||Timelapse.stable(folderPropertiesRecord(f))!==Timelapse.stable(expected)){notice="FOLDER CHANGED OR LOCKED";return false;}
        if(!input||!validName(input.name)||!Number.isInteger(input.opacity)||input.opacity<0||input.opacity>100){notice="INVALID FOLDER PROPERTIES";return false;}
        const to=copy(expected);to.name=input.name.trim();if((to.opacity??100)!==input.opacity)to.opacity=input.opacity;
        if(Timelapse.stable(expected)===Timelapse.stable(to))return true;
        const entry={kind:"folder-properties",folderId:id,from:copy(expected),to:to};
        if(!editLayers(record=>replayFolderProperties(record,entry,false)))return false;pushArtworkHistory(b.id,entry);return true;
    }
    function canCreateArtworkLayer(){
        const b=selectedBoard;if(printMark(b))return !pendingPrint&&!pendingPrintStack&&!pendingStroke&&b.layers.length<8&&b.width*b.height*(b.layers.length+1)<=(printMark(b).cmyk.version===3?64000000:8388608)&&b.nextLayerId<1000000000;if(!b||pendingRaster||pendingStroke||pendingGradient||pendingBlend||transformDraft)return false;
        const folder=b.selectedFolderId||(selectedLayer(b)?.folderId??"");
        return !Folders.folderLocked(b,folder)&&layerList(b).length<128&&b.nextLayerId<1000000000;
    }
    function canCreateArtworkFolder(){
        const b=selectedBoard;if(printMark(b))return false;if(!b)return false;
        const parent=b.selectedFolderId||(selectedLayer(b)?.folderId??"");
        return folders(b).length<64&&(b.nextLayerFolderId??1)<1000000000&&folderDepth(b,parent)<8&&!Folders.folderLocked(b,parent);
    }
    function canToggleArtworkLock(board,layer,folder){
        return !!board&&!!(layer||folder)&&!Folders.folderLocked(board,folder?folder.parentId??"":layer.folderId??"");
    }
    function duplicateName(b,source){
        const names=new Set(layerList(b).map(l=>l.name.toLowerCase()));
        for(let i=1;i<=129;i++){
            const suffix=i===1?" copy":" copy "+i;
            const name=source.name.slice(0,48-suffix.length).replace(/[\uD800-\uDBFF]$/,"").trim()+suffix;
            if(!names.has(name.toLowerCase()))return name;
        }
        return "";
    }
    function duplicateLimits(b){
        const stats=inkStats(b),ls=layerList(b);
        return ls.length<=128&&stats.points<=maxDocumentPoints&&stats.strokes<=maxDocumentStrokes&&stats.layers<=maxStrokeLayers&&
            stats.runs<=32768&&stats.textChars<=32768&&ls.reduce((n,l)=>n+l.content.filter(m=>m.kind==="image").length,0)<=32&&
            JSON.stringify([ls,folders(b)]).length<=780000&&blendAllowed(b)&&vectorLayersValid(ls)&&ls.every(l=>Adjustment.validLayer(l));
    }
    function unchangedClipRelations(before,after){
        const next=layerList(after);
        return layerList(before).every(l=>!l.clipBaseId||!next.some(v=>v.id===l.id)||Folders.resolvedClip(before,l)===Folders.resolvedClip(after,next.find(v=>v.id===l.id)));
    }
    function duplicateDestination(b,destination){
        if(!destination||typeof destination.folderId!=="string"||typeof destination.anchorId!=="string"||typeof destination.after!=="boolean"||Folders.folderLocked(b,destination.folderId))return null;
        const ls=layerList(b),parent=destination.folderId,anchor=destination.anchorId,after=destination.after;
        let index=after?ls.length:0;
        if(anchor){const i=ls.findIndex(l=>l.id===anchor&&(l.folderId??"")===parent);if(i<0)return null;index=i+(after?1:0);}
        else if(parent){const members=ls.map((l,i)=>Folders.ancestors(b,l)?.some(f=>f.id===parent)?i:-1).filter(i=>i>=0);if(members.length)index=after?members[members.length-1]+1:members[0];}
        return {parent:parent,index:index};
    }
    function duplicateRowPlan(b=selectedBoard,id=null,destination=null){
        const target=id??(b?.selectedFolderId||b?.selectedLayerId);
        return folders(b).some(f=>f.id===target)?duplicateFolderPlan(b,target,destination):duplicateLayerPlan(b,target,destination);
    }
    function duplicateFolderPlan(b,id,destination=null){
        const refuse=reason=>({ok:false,reason:reason});
        if(!b||printMark(b)||maskEditing||pendingStroke||pendingRaster||pendingLasso||pendingGradient||pendingBlend||transformDraft)return refuse("FINISH ACTIVE ARTWORK EDIT");
        const p=folderDeletePlan(id,b);
        if(!p.ok)return p;
        const dest=destination?duplicateDestination(b,destination):null;
        if(destination&&!dest)return refuse("INVALID COPY DESTINATION");
        if(dest&&destination.anchorId&&!p.layerRows.length)return refuse("EMPTY FOLDER // DROP INTO FOLDER OR ADD");
        if(dest){const path=Folders.folderPath(b,dest.parent),sourcePath=Folders.folderPath(b,id);if(path.some(f=>f.id===id)||p.folderRows.some(q=>path.length+Folders.folderPath(b,q.record.id).length-sourcePath.length+1>8))return refuse("FOLDER COPY DEPTH / DESCENDANT DESTINATION");}
        const fs=folders(b),ls=layerList(b),f0=b.nextLayerFolderId??1,l0=b.nextLayerId,t0=b.nextTextId??1;
        if(fs.length+p.folderRows.length>64||ls.length+p.layerRows.length>128||f0+p.folderRows.length>1000000000||l0+p.layerRows.length>1000000000)return refuse("FOLDER OR LAYER LIMIT");
        if(p.layerRows.some(q=>PerspectiveLayer.isLayer(q.record)||Cels.isCel(b,q.record.id)))return refuse("3D SCENES / ANIMATION CELS REQUIRE A SEPARATE DUPLICATION WORKFLOW");
        const usedNames=new Set(fs.map(f=>f.name.toLowerCase()));let name="";
        for(let n=1;n<=65;n++){const suffix=n===1?" copy":" copy "+n;const candidate=p.root.name.slice(0,48-suffix.length).replace(/[\uD800-\uDBFF]$/,"").trim()+suffix;if(!usedNames.has(candidate.toLowerCase())){name=candidate;break;}}
        if(!name)return refuse("FOLDER NAME LIMIT");
        const ids={};p.folderRows.forEach((q,n)=>ids[q.record.id]="folder-"+(f0+n));p.layerRows.forEach((q,n)=>ids[q.record.id]="layer-"+(l0+n));
        const copiesF=p.folderRows.map(q=>{const f=copy(q.record);f.id=ids[q.record.id];f.parentId=q.record.id===id?(dest?dest.parent:p.root.parentId??""):ids[q.record.parentId];if(q.record.id===id)f.name=name;return f;});
        let textSerial=t0;
        const copiesL=[];
        for(const row of p.layerRows){
            const l=copy(row.record);l.id=ids[row.record.id];l.folderId=ids[row.record.folderId];
            delete l.linkGroupId; // independently editable copies
            if(l.clipBaseId){if(!ids[l.clipBaseId])return refuse("EXTERNAL CLIPPING DEPENDENCY");l.clipBaseId=ids[l.clipBaseId];}
            if(RulerFrame.isLayer(l))l.rulerFrame.snap=false;
            for(const m of l.content)if(m.kind==="text")m.id="text-"+textSerial++;
            copiesL.push(l);
        }
        if(textSerial>1000000000)return refuse("TEXT ID LIMIT");
        const fi=dest?fs.length:p.folderRows.find(q=>q.record.id===id).index+1,li=dest?dest.index:p.layerRows.length?p.layerRows[0].index+1:ls.length;
        const lf=ls.slice(),ff=fs.slice();lf.splice(li,0,...copiesL);ff.splice(fi,0,...copiesF);const trial=Object.assign({},b,{layers:lf,layerFolders:ff,nextLayerId:l0+copiesL.length,nextLayerFolderId:f0+copiesF.length,nextTextId:textSerial});
        if(!unchangedClipRelations(b,trial)||copiesL.some(l=>l.clipBaseId&&Folders.resolvedClip(trial,l)!==l.clipBaseId))return refuse("CLIP RELATION WOULD CHANGE");
        if(!duplicateLimits(trial)||!RgbaTile.boardValid(trial))return refuse("DUPLICATE DOCUMENT LIMIT");
        return {ok:true,folderId:ids[id],layers:copiesL,folders:copiesF,layerIndex:li,folderIndex:fi,
            parentId:dest?dest.parent:p.root.parentId??"",nextLayerId:l0+copiesL.length,nextFolderId:f0+copiesF.length,nextTextId:textSerial};
    }
    function duplicateRow(id=null,destination=null){
        const b=selectedBoard,p=duplicateRowPlan(b,id,destination);
        if(!p.ok){notice=p.reason;return false;}
        if(!p.folderId)return duplicateLayer(id,destination);
        const entry={kind:"folder-duplicate",folderId:p.folderId,parentId:p.parentId,layers:copy(p.layers),folders:copy(p.folders),layerIndex:p.layerIndex,folderIndex:p.folderIndex,
            beforeLayers:layerList(b).map(l=>l.id),beforeFolders:folders(b).map(f=>f.id),selectedBefore:b.selectedLayerId??"",folderBefore:b.selectedFolderId??"",setBefore:copy(rowSelectionIds)};
        entry.afterLayers=entry.beforeLayers.slice();entry.afterLayers.splice(p.layerIndex,0,...p.layers.map(l=>l.id));
        entry.afterFolders=entry.beforeFolders.slice();entry.afterFolders.splice(p.folderIndex,0,...p.folders.map(f=>f.id));
        if(!editLayers(record=>{record.nextLayerId=p.nextLayerId;record.nextLayerFolderId=p.nextFolderId;if(p.nextTextId!==(record.nextTextId??1))record.nextTextId=p.nextTextId;return replayFolderDuplicate(record,entry,false);}))return false;
        clearLayerMerge();pushArtworkHistory(b.id,entry);notice="FOLDER DUPLICATED // UNDO AVAILABLE";return true;
    }
    function replayFolderDuplicate(record,entry,reverse){
        const ls=layerList(record),fs=folders(record),same=(a,b)=>JSON.stringify(a)===JSON.stringify(b);
        if(!same(ls.map(l=>l.id),reverse?entry.afterLayers:entry.beforeLayers)||!same(fs.map(f=>f.id),reverse?entry.afterFolders:entry.beforeFolders)||Folders.folderLocked(record,entry.parentId))return false;
        const nextL=ls.slice(),nextF=fs.slice();
        if(reverse){
            for(const l of entry.layers){const q=ls.find(v=>v.id===l.id);if(!same(q,l)||Folders.locked(record,q))return false;}
            for(const f of entry.folders){const q=fs.find(v=>v.id===f.id);if(!same(q,f)||Folders.folderLocked(record,f.id))return false;}
            nextL.splice(entry.layerIndex,entry.layers.length);nextF.splice(entry.folderIndex,entry.folders.length);
        }else {nextL.splice(entry.layerIndex,0,...copy(entry.layers));nextF.splice(entry.folderIndex,0,...copy(entry.folders));}
        const trial=Object.assign({},record,{layers:nextL,layerFolders:nextF});
        if(!unchangedClipRelations(record,trial)||!reverse&&entry.layers.some(l=>l.clipBaseId&&Folders.resolvedClip(trial,l)!==l.clipBaseId)||!duplicateLimits(trial)||!RgbaTile.boardValid(trial))return false;
        record.layers=nextL;record.layerFolders=nextF;record.selectedLayerId=entry.selectedBefore;record.selectedFolderId=reverse?entry.folderBefore:entry.folderId;return true;
    }
    function duplicateLayerPlan(b=selectedBoard,id=null,destination=null){
        const l=id?layerList(b).find(v=>v.id===id):selectedLayer(b),ls=layerList(b),refuse=reason=>({ok:false,reason:reason});
        if(!b||!l||Folders.locked(b,l))return refuse("SELECT AN UNLOCKED ARTWORK LAYER");
        if(Cels.isCel(b,l.id))return refuse("ANIMATION CEL // DUPLICATE CEL WORKFLOW NOT YET CONNECTED");
        if(PerspectiveLayer.isLayer(l)&&l.perspective3d.role==="stage")return refuse("ADD A NEW 3D SCENE TO DUPLICATE THE STAGE");
        if(maskEditing||pendingStroke||pendingRaster||pendingLasso||pendingGradient||pendingBlend||transformDraft)return refuse("FINISH ACTIVE ARTWORK EDIT");
        if(ls.length>=128||b.nextLayerId>=1000000000)return refuse("LAYER LIMIT");
        const name=duplicateName(b,l);if(!name)return refuse("LAYER NAME LIMIT");
        const textCount=l.content.filter(m=>m.kind==="text").length;
        if((b.nextTextId??1)+textCount>1000000000)return refuse("TEXT ID LIMIT");
        let index=ls.findIndex(v=>v.id===l.id)+1;
        const clip=l.clipBaseId?Folders.resolvedClip(b,l):null;
        if(l.clipBaseId&&!clip)return refuse("UNRESOLVED CLIP BASE");
        // An inserted independent duplicate of a base must not split the
        // existing contiguous clip chain. Copy after its final descendant.
        if(!l.clipBaseId){
            const siblings=Folders.siblings(b,l.folderId??""),at=siblings.findIndex(v=>v.kind==="layer"&&v.data.id===l.id);
            for(let i=at+1;i<siblings.length;i++){
                const e=siblings[i];if(e.kind!=="layer"||Folders.resolvedClip(b,e.data)!==l.id)break;
                index=ls.findIndex(v=>v.id===e.data.id)+1;
            }
        }
        const dest=destination?duplicateDestination(b,destination):null;if(destination&&!dest)return refuse("INVALID COPY DESTINATION");if(dest)index=dest.index;
        const clone=Object.assign({},l,{id:"layer-"+b.nextLayerId,name:name});if(dest)clone.folderId=dest.parent;delete clone.linkGroupId;if(RulerFrame.isLayer(clone))clone.rulerFrame=Object.assign({},clone.rulerFrame,{snap:false});
        const candidates=ls.slice();candidates.splice(index,0,clone);
        const trial=Object.assign({},b,{layers:candidates});
        if(!unchangedClipRelations(b,trial)||clip&&Folders.resolvedClip(trial,clone)!==clip)return refuse("CLIP RELATION WOULD CHANGE");
        if(!duplicateLimits(trial))return refuse("DUPLICATE DOCUMENT LIMIT");
        return {ok:true,layer:l,index:index,name:name,clip:clip,destination:dest};
    }
    function duplicateLayer(id=null,destination=null){
        const b=selectedBoard,p=duplicateLayerPlan(b,id,destination);
        if(!p.ok){notice=p.reason;return false;}
        let textSerial=b.nextTextId??1;
        const layer=copy(p.layer);layer.id="layer-"+b.nextLayerId;layer.name=p.name;if(p.destination)layer.folderId=p.destination.parent;
        delete layer.linkGroupId;if(RulerFrame.isLayer(layer))layer.rulerFrame.snap=false; // independent copy, never joins source movement group
        for(const mark of layer.content)if(mark.kind==="text")mark.id="text-"+textSerial++;
        const entry={kind:"layer-duplicate",layer:copy(layer),index:p.index,clipBase:p.clip,selectedBefore:b.selectedLayerId,folderBefore:b.selectedFolderId??""};
        if(!editLayers(record=>{
            record.nextLayerId++;
            if(textSerial!==(record.nextTextId??1))record.nextTextId=textSerial;
            return replayDuplicateLayer(record,entry,false);
        }))return false;
        pushArtworkHistory(b.id,entry);notice="LAYER DUPLICATED // UNDO AVAILABLE";return true;
    }
    function replayDuplicateLayer(record,entry,reverse){
        // Validate against a shallow pre-edit layer list, never overwrite
        // another layer's clip relation or quietly admit duplicate text IDs.
        const before=Object.assign({},record,{layers:layerList(record).slice()});
        if(!replayPastedLayer(record,entry,reverse))return false;
        if(!unchangedClipRelations(before,record)||!reverse&&entry.clipBase&&Folders.resolvedClip(record,entry.layer)!==entry.clipBase){notice="CLIP RELATION WOULD CHANGE";return false;}
        const ids=[];for(const l of layerList(record))for(const m of l.content)if(m.kind==="text")ids.push(m.id);
        if(new Set(ids).size!==ids.length||!duplicateLimits(record)){notice="DUPLICATE DOCUMENT LIMIT";return false;}
        return true;
    }
    function addPerspectiveLayer(){
        const b=selectedBoard;if(!b||pendingStroke||pendingRaster||pendingGradient||pendingBlend||transformDraft||layerList(b).length>126||!Number.isInteger(b.nextLayerId)||b.nextLayerId>=999999999)return false;
        const folder=b.selectedFolderId||(selectedLayer(b)?.folderId??"");if(Folders.folderLocked(b,folder)||printMark(b))return false;
        const stage=newLayer(b.nextLayerId),box=newLayer(b.nextLayerId+1);stage.storageType=box.storageType="perspective3d";stage.perspective3d=PerspectiveLayer.stage();box.perspective3d=PerspectiveLayer.box(stage.id);stage.name="3D Stage";box.name="3D Box";if(folder)stage.folderId=box.folderId=folder;
        const index=!b.selectedFolderId&&selectedLayer(b)?layerList(b).findIndex(v=>v.id===b.selectedLayerId)+1:layerList(b).length;
        const entry={kind:"perspective-scene-add",layers:[copy(stage),copy(box)],index:index,selectedBefore:b.selectedLayerId,folderBefore:b.selectedFolderId??""};
        if(!editLayers(record=>{record.nextLayerId+=2;return replayPerspectiveScene(record,entry,false);}))return false;
        pushArtworkHistory(b.id,entry);notice="NEW 3D STAGE AND BOX // UNDO AVAILABLE";return true;
    }
    function replayPerspectiveScene(b,entry,reverse){const ids=entry.layers.map(l=>l.id);if(reverse){for(const l of entry.layers){const q=b.layers.find(v=>v.id===l.id);if(!q||Folders.locked(b,q)||Timelapse.stable(q)!==Timelapse.stable(l))return false;}b.layers=b.layers.filter(l=>!ids.includes(l.id));b.selectedLayerId=entry.selectedBefore;b.selectedFolderId=entry.folderBefore;return true;}
        if(entry.layers.some(l=>b.layers.some(v=>v.id===l.id)||Folders.folderLocked(b,l.folderId??"")))return false;b.layers.splice(entry.index,0,...copy(entry.layers));b.selectedLayerId=ids[1];b.selectedFolderId="";return true;}
    property string perspectiveEditBoardId:""
    readonly property bool perspectiveEditing:perspectiveEditBoardId!==""&&selectedId===perspectiveEditBoardId&&PerspectiveLayer.isLayer(selectedLayer(selectedBoard))
    function beginPerspectiveEdit(id){const b=selectedBoard,l=layerList(b).find(v=>v.id===id);if(!b||!PerspectiveLayer.isLayer(l)||pendingStroke||pendingRaster||pendingGradient||transformDraft||!selectLayer(id))return false;perspectiveEditBoardId=b.id;return true;}
    function endPerspectiveEdit(){if(!perspectiveEditBoardId)return false;perspectiveEditBoardId="";return true;}
    onSelectedIdChanged:{perspectiveEditBoardId="";maskOverlayId="";maskOverlayBoardId="";leaveLayerMask();}
    function pickPerspectiveLayer(b,point,tolerance,interior){
        const layers=layerList(b);if(!b)return null;
        // The real stack order is authoritative. Ignore hidden or fully
        // transparent reference geometry, including invisible ancestors.
        for(const l of layers.slice().reverse()){
            if(!PerspectiveLayer.isLayer(l)||!Folders.visible(b,l)||l.opacity<=0||Folders.ancestors(b,l).some(f=>f.opacity<=0))continue;
            const stage=PerspectiveLayer.stageFor(layers,l);if(!stage)continue;
            const g=PerspectiveLayer.geometry(l.perspective3d,stage.perspective3d,boardWidth(b),boardHeight(b));
            if(PerspectiveLayer.hitGeometry(g,point,tolerance,interior&&l.perspective3d.role!=="stage"))return l;
        }return null;
    }
    function groundPerspectiveObject(){
        const b=selectedBoard,l=selectedLayer(b),stage=perspectiveStage(b,l);
        if(!perspectiveEditing||!stage||!l||Folders.locked(b,l))return false;
        const n=PerspectiveLayer.ground(l.perspective3d);if(!n)return false;
        return commitPerspectiveLayer(b,l,l.perspective3d,n);
    }
    function perspectiveStage(b=selectedBoard,l=selectedLayer(b)){return PerspectiveLayer.stageFor(layerList(b),l);}
    function addPerspectivePrimitive(role){
        const b=selectedBoard,stage=perspectiveStage(b),l=selectedLayer(b);if(!perspectiveEditing||!stage||!l||!["box","plane"].includes(role)||Folders.locked(b,stage)||Folders.locked(b,l)||layerList(b).length>=128||b.nextLayerId>=1000000000)return false;
        const layer=newLayer(b.nextLayerId);layer.storageType="perspective3d";layer.perspective3d=role==="box"?PerspectiveLayer.box(stage.id):PerspectiveLayer.plane(stage.id);layer.name=role==="box"?"3D Box "+b.nextLayerId:"3D Plane "+b.nextLayerId;
        const related=layerList(b).filter(v=>v.perspective3d?.stageId===stage.id);layer.perspective3d.x=Math.min(500,related.length*50);if(stage.folderId)layer.folderId=stage.folderId;
        const index=layerList(b).findIndex(v=>v.id===l.id)+1,entry={kind:"layer-add",layer:copy(layer),index:index,selectedBefore:b.selectedLayerId,folderBefore:b.selectedFolderId??""};if(!editLayers(record=>{record.nextLayerId++;record.layers.splice(index,0,layer);record.selectedLayerId=layer.id;record.selectedFolderId="";return true;}))return false;pushArtworkHistory(b.id,entry);return true;
    }
    function setPerspectiveParameter(id,key,value){
        const b=selectedBoard,selected=selectedLayer(b),stage=perspectiveStage(b,selected),l=layerList(b).find(v=>v.id===id);if(!perspectiveEditing||!stage||!l||!(l.id===selected.id||l.id===stage.id)||Folders.locked(b,l)||!Number.isFinite(value))return false;
        const keys=l.perspective3d.role==="stage"?["width","depth","divX","divZ","yaw","pitch","roll","fov","distance"]:l.perspective3d.role==="plane"?["width","depth","divX","divZ","x","y","z","rotationX","rotationY","rotationZ"]:["width","height","depth","x","y","z","rotationX","rotationY","rotationZ"];
        if(!keys.includes(key))return false;const next=copy(l.perspective3d);if(key.startsWith("rotation"))for(const k of ["rotationX","rotationY","rotationZ"])next[k]=next[k]??0;next[key]=value;return commitPerspectiveLayer(b,l,l.perspective3d,next);
    }
    // Camera belongs to the selected scene's Stage, not the viewport and
    // never a hidden substitute. Box/plane selection exact-links that Stage.
    function editPerspectiveCameraView(action,id=0){
        const b=selectedBoard,l=selectedLayer(b),stage=perspectiveStage(b,l);
        if(!stage||!l||Folders.locked(b,l)||Folders.locked(b,stage)||pendingStroke||pendingRaster||pendingGradient||pendingBlend||transformDraft)return 0;
        const edit=PerspectiveLayer.cameraViewEdit(stage.perspective3d,action,id);
        return edit&&commitPerspectiveLayer(b,stage,stage.perspective3d,edit.value)?edit.id:0;
    }
    function defaultPerspectiveCameraPose(){return PerspectiveLayer.stage();}
    function setPerspectiveCamera(boardId,selectedId,stageId,expected,value){
        const b=selectedBoard,l=selectedLayer(b),stage=perspectiveStage(b,l);
        if(b?.id!==boardId||l?.id!==selectedId||stage?.id!==stageId||Folders.locked(b,l)||Folders.locked(b,stage)||!PerspectiveLayer.valid(value))return false;
        const allowed=["yaw","pitch","roll","fov","distance","panRight","panUp"];
        if(Object.keys(Object.assign({},expected,value)).some(k=>!allowed.includes(k)&&Timelapse.stable(expected[k])!==Timelapse.stable(value[k])))return false;
        return commitPerspectiveLayer(b,stage,expected,value);
    }
    function isFileObject(l){return FileObject.isLayer(l);}
    function fileObjectReceipt(mode){
        const b=selectedBoard,l=selectedLayer(b);
        if(!b||printMark(b)||pendingPrint||pendingPrintStack||pendingStroke||pendingRaster||pendingGradient||pendingBlend||pendingLasso||transformDraft||maskEditing||
            (mode==="new"?!canCreateArtworkLayer():mode!=="replace"||!FileObject.isLayer(l)||Folders.locked(b,l)))return null;
        return {mode:mode,boardId:b.id,selectedLayerId:b.selectedLayerId??"",selectedFolderId:b.selectedFolderId??"",signature:regionSignature(b),width:boardWidth(b),height:boardHeight(b)};
    }
    function acceptFileObject(receipt,record,source){
        if(!receipt||JSON.stringify(fileObjectReceipt(receipt.mode))!==JSON.stringify(receipt)||!FileObject.validImage(record)||record.object||typeof source!=="string"||!source.startsWith("file:")||!source.endsWith("/"+record.sha256+".png")){notice="FILE OBJECT TARGET CHANGED OR SOURCE INVALID";return false;}
        const b=selectedBoard,l=selectedLayer(b);
        if(receipt.mode==="replace"){
            const from=l.content[0],to=FileObject.replaceSource(record,from);if(!to)return false;
            if(to===from){notice="FILE OBJECT SOURCE UNCHANGED";return true;}
            const entry={kind:"layer-file-object",layerId:l.id,from:copy(from),to:copy(to)};
            if(!editLayers(r=>{r.assetSources=Object.assign({},r.assetSources??{}, {[record.sha256]:source});return replayFileObject(r,entry,false);}))return false;
            pushArtworkHistory(b.id,entry);notice="FILE OBJECT REFRESHED // REVISION "+to.object.revision;return true;
        }
        const mark=FileObject.initial(record,boardWidth(b),boardHeight(b));if(!mark)return false;
        if(layerList(b).reduce((n,v)=>n+v.content.filter(m=>m.kind==="image").length,0)>=32){notice="FILE OBJECT ASSET LIMIT";return false;}
        const layer=newLayer(b.nextLayerId,[mark]);layer.storageType="file-object";layer.name="File Object "+b.nextLayerId;
        const folder=b.selectedFolderId||(l?.folderId??"");if(folder)layer.folderId=folder;
        const index=layerInsertIndex(b,layer),entry={kind:"layer-add",layer:copy(layer),index:index,selectedBefore:b.selectedLayerId??"",folderBefore:b.selectedFolderId??""};
        if(!editLayers(r=>{if(!r.metadata){r.width=boardWidth(b);r.height=boardHeight(b);delete r.size;r.metadata={dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:null};}r.assetSources=Object.assign({},r.assetSources??{}, {[record.sha256]:source});r.nextLayerId++;r.layers.splice(entry.index,0,layer);r.selectedLayerId=layer.id;r.selectedFolderId="";return true;}))return false;
        pushArtworkHistory(b.id,entry);notice="FILE OBJECT EMBEDDED // SOURCE R1";return true;
    }
    function replayFileObject(r,entry,reverse){
        const l=r.layers.find(v=>v.id===entry.layerId),expected=reverse?entry.to:entry.from,to=reverse?entry.from:entry.to;
        if(!FileObject.isLayer(l)||Folders.locked(r,l)||JSON.stringify(l.content[0])!==JSON.stringify(expected)||!FileObject.validObject(to?.object)||!r.assetSources?.[to.sha256])return false;
        l.content=[copy(to)];return true;
    }
    function setFileObjectGeometry(boardId,id,from,value){
        const b=selectedBoard,l=layerList(b).find(v=>v.id===id);
        if(b?.id!==boardId||!FileObject.isLayer(l)||l.positionLocked||Folders.locked(b,l)||!FileObject.validObject(value)||value.revision!==from.object.revision||pendingStroke||pendingRaster||pendingGradient||pendingBlend||transformDraft)return false;
        const to=Object.assign({},from,{object:value});if(JSON.stringify(from)===JSON.stringify(to))return true;
        const entry={kind:"layer-file-object",layerId:id,from:copy(from),to:copy(to)};
        if(!editLayers(r=>replayFileObject(r,entry,false)))return false;pushArtworkHistory(b.id,entry);return true;
    }
    function isRulerFrame(l){return RulerFrame.isLayer(l);}
    function isGuideLayer(l){return PerspectiveLayer.isLayer(l)||RulerFrame.isLayer(l);}
    function rulerFrameTarget(b=selectedBoard){return layerList(b).find(l=>RulerFrame.isLayer(l)&&l.rulerFrame.snap&&Folders.visible(b,l)&&l.opacity>0&&(Folders.ancestors(b,l)??[]).every(f=>(f.opacity??100)>0))??null;}
    function addRulerFrame(kind){
        const b=selectedBoard;if(!b||printMark(b)||!canCreateArtworkLayer())return false;
        const recipe=RulerFrame.seed(kind,boardWidth(b),boardHeight(b));if(!recipe)return false;
        const l=newLayer(b.nextLayerId);l.storageType="ruler-frame";l.name=(kind==="frame"?"Frame ":"Ruler ")+b.nextLayerId;l.rulerFrame=recipe;
        const parent=b.selectedFolderId||(selectedLayer(b)?.folderId??"");if(parent)l.folderId=parent;
        const entry={kind:"layer-add",layer:copy(l),index:layerInsertIndex(b),selectedBefore:b.selectedLayerId,folderBefore:b.selectedFolderId??""};
        if(!editLayers(r=>{r.nextLayerId++;r.layers.splice(entry.index,0,l);r.selectedLayerId=l.id;r.selectedFolderId="";return true;}))return false;
        pushArtworkHistory(b.id,entry);notice="GUIDE CREATED // OPERATION TOOL EDITS POINTS";return true;
    }
    function replayGuide(record,entry,reverse){
        for(const row of entry.rows){const l=record.layers.find(v=>v.id===row.id),expected=reverse?row.to:row.from;
            if(!RulerFrame.isLayer(l)||JSON.stringify(l.rulerFrame)!==JSON.stringify(expected)||entry.geometry&&(l.positionLocked||Folders.locked(record,l)))return false;}
        for(const row of entry.rows)record.layers.find(v=>v.id===row.id).rulerFrame=copy(reverse?row.from:row.to);
        return true;
    }
    function setRulerFrame(boardId,id,from,to){
        const b=selectedBoard,l=layerList(b).find(v=>v.id===id);
        if(b?.id!==boardId||!RulerFrame.isLayer(l)||l.positionLocked||Folders.locked(b,l)||!RulerFrame.valid(to)||from.kind!==to.kind||from.snap!==to.snap||pendingStroke||pendingRaster||pendingGradient||pendingBlend||transformDraft)return false;
        if(JSON.stringify(from)===JSON.stringify(to))return true;
        const entry={kind:"layer-guide",geometry:true,rows:[{id:id,from:copy(from),to:copy(to)}]};
        if(!editLayers(r=>replayGuide(r,entry,false)))return false;pushArtworkHistory(b.id,entry);return true;
    }
    function toggleRulerFrameSnap(){
        const b=selectedBoard,l=selectedLayer(b);if(!RulerFrame.isLayer(l)||pendingStroke||pendingRaster||pendingGradient||pendingBlend||transformDraft)return false;
        const on=!l.rulerFrame.snap,rows=layerList(b).filter(v=>RulerFrame.isLayer(v)&&(v.id===l.id||on&&v.rulerFrame.snap)).map(v=>({id:v.id,from:copy(v.rulerFrame),to:Object.assign({},v.rulerFrame,{snap:v.id===l.id&&on})}));
        const entry={kind:"layer-guide",geometry:false,rows:rows};if(!editLayers(r=>replayGuide(r,entry,false)))return false;
        pushArtworkHistory(b.id,entry);notice=on?"GUIDE SNAP ON // OVERRIDES GLOBAL SNAP WHILE VISIBLE":"GUIDE SNAP OFF";return true;
    }
    function isPerspectiveLayer(l){return PerspectiveLayer.isLayer(l);}
    function perspectiveDeleteAvailable(b,l){return !PerspectiveLayer.isLayer(l)||l.perspective3d.role!=="stage"||!layerList(b).some(v=>v.perspective3d?.stageId===l.id);}
    function classicPerspectiveTargetChoices(b=selectedBoard){return layerList(b).filter(l=>PerspectiveLayer.isLayer(l));}
    function classicPerspectiveTarget(b=selectedBoard){
        const layers=layerList(b),available=l=>PerspectiveLayer.isLayer(l)&&Folders.visible(b,l)&&l.opacity>0;
        if(!b)return null;
        if(b.classicPerspectiveTargetId!==undefined)return layers.find(l=>l.id===b.classicPerspectiveTargetId&&available(l))??null;
        const selected=selectedLayer(b);return available(selected)?selected:layers.slice().reverse().find(available)??null;
    }
    function setClassicPerspectiveTarget(id){
        const b=selectedBoard;if(!b||pendingStroke||pendingRaster||pendingGradient||pendingBlend||transformDraft||typeof id!=="string")return false;
        if(id!==""&&id!=="auto"&&!classicPerspectiveTargetChoices(b).some(l=>l.id===id))return false;
        const next=copy(boards);if(id==="auto")delete next[b.id].classicPerspectiveTargetId;else next[b.id].classicPerspectiveTargetId=id;boards=next;return true;
    }
    function classicPerspectiveSpec(b=selectedBoard){const l=classicPerspectiveTarget(b),stage=PerspectiveLayer.stageFor(layerList(b),l);return stage?PerspectiveLayer.snapSpec(stage.perspective3d,l.perspective3d):null;}
    function replayPerspectiveLayer(b,entry,reverse){const l=b.layers.find(v=>v.id===entry.layerId),from=reverse?entry.to:entry.from,to=reverse?entry.from:entry.to;if(!PerspectiveLayer.isLayer(l)||Folders.locked(b,l)||Timelapse.stable(l.perspective3d)!==Timelapse.stable(from)||!PerspectiveLayer.valid(to))return false;l.perspective3d=copy(to);return true;}
    function setPerspectiveLayer(boardId,id,expected,value){const b=selectedBoard,l=selectedLayer(b);if(b?.id!==boardId||l?.id!==id||!Folders.visible(b,l))return false;return commitPerspectiveLayer(b,l,expected,value);}
    function commitPerspectiveLayer(b,l,expected,value){if(!PerspectiveLayer.isLayer(l)||Folders.locked(b,l)||!PerspectiveLayer.valid(value)||l.perspective3d.role!==value.role||l.perspective3d.stageId!==value.stageId||pendingStroke||pendingRaster||pendingGradient||transformDraft||Timelapse.stable(l.perspective3d)!==Timelapse.stable(expected))return false;if(Timelapse.stable(expected)===Timelapse.stable(value))return true;const entry={kind:"layer-perspective",layerId:l.id,from:copy(expected),to:copy(value)};if(!editLayers(record=>replayPerspectiveLayer(record,entry,false)))return false;pushArtworkHistory(b.id,entry);return true;}
    // Storage is bottom-to-top. New artwork enters immediately above its
    // selected sibling. Keep an existing contiguous clipping run intact:
    // inserting between its base and dependents would silently orphan them.
    function layerInsertIndex(b,inserted=null){
        const ls=layerList(b),folder=b.selectedFolderId??"";
        if(folder){
            let last=-1;
            for(let i=0;i<ls.length;i++)if(Folders.ancestors(b,ls[i])?.some(f=>f.id===folder))last=i;
            return last<0?ls.length:last+1;
        }
        const l=selectedLayer(b),i=ls.findIndex(v=>v.id===l?.id);
        if(i<0)return ls.length;
        const siblings=Folders.siblings(b,l.folderId??""),start=siblings.findIndex(v=>v.kind==="layer"&&v.data.id===l.id);
        const selectedBase=Folders.resolvedClip(b,l),base=selectedBase??(isGuideLayer(l)?Folders.clipTarget(b,l):l.id);
        // Inherit the exact contiguous clipping chain instead of splitting
        // it. Guides retain their own no-pigment/no-clipping admission.
        const nextSibling=siblings.slice(start+1).find(e=>e.kind!=="layer"||!isGuideLayer(e.data));
        if(base&&inserted&&!isGuideLayer(inserted)&&(inserted.folderId??"")===(l.folderId??"")
                &&(selectedBase||nextSibling?.kind==="layer"&&Folders.resolvedClip(b,nextSibling.data)===base)){
            inserted.clipBaseId=base;return i+1;
        }
        let index=i+1;
        for(let j=start+1;j<siblings.length;j++){
            const e=siblings[j];
            if(e.kind!=="layer"||Folders.resolvedClip(b,e.data)!==base)break;
            index=e.rank+1;
        }
        return index;
    }
    function isFillLayer(l){return FillPaint.isLayer(l);}
    function addFillLayer(kind,a,bInk){
        const b=selectedBoard,q=FillPaint.seed(kind,a,bInk);
        if(!q||!b||printMark(b)||!canCreateArtworkLayer()||maskEditing)return false;
        const n=b.nextLayerId,layer=newLayer(n,[{kind:"fill-layer",recipe:q}]);
        layer.storageType="fill-layer";layer.name=kind[0].toUpperCase()+kind.slice(1)+" Fill "+n;
        const folder=b.selectedFolderId||(selectedLayer(b)?.folderId??"");if(folder)layer.folderId=folder;
        const index=layerInsertIndex(b,layer),entry={kind:"layer-add",layer:copy(layer),index:index,selectedBefore:b.selectedLayerId,folderBefore:b.selectedFolderId??""};
        if(!editLayers(record=>{record.nextLayerId++;record.layers.splice(index,0,layer);record.selectedLayerId=layer.id;record.selectedFolderId="";return true;}))return false;
        pushArtworkHistory(b.id,entry);notice="EDITABLE FILL LAYER // GEAR TO CHANGE PAINT";return true;
    }
    function addAdjustmentLayer(){return addTypedLayer("adjustment");}
    function addRasterLayer(){return addTypedLayer("raster");}
    function addVectorLayer(){return addTypedLayer("vector");}
    function addCoverageLayer(bits){return addTypedLayer(bits===8?"coverage8":bits===1?"coverage1":"");}
    function addHalftoneLayer(){return addTypedLayer("halftone");}
    function addTypedLayer(type){
        if(!["raster","vector","coverage8","coverage1","halftone","adjustment"].includes(type))return false;
        const b=selectedBoard;if(!b||pendingRaster||pendingStroke||pendingGradient||pendingBlend||transformDraft)return false;
        const folder=b.selectedFolderId||(selectedLayer(b)?.folderId??"");if(Folders.folderLocked(b,folder)||layerList(b).length>=128||b.nextLayerId>=1000000000)return false;
        const layer=newLayer(b.nextLayerId);layer.storageType=type;if(type==="adjustment"){layer.adjustment=Adjustment.defaults();layer.name="Adjustment "+b.nextLayerId;}if(type==="vector")layer.name="Vector Layer "+b.nextLayerId;if(Coverage.active(type)){layer.coverageTint="#000000";layer.name=(type==="halftone"?"Halftone":type==="coverage8"?"8-bit":"1-bit")+" Layer "+b.nextLayerId;if(type==="halftone")layer.halftoneRecipe=Tone.defaults();}if(folder)layer.folderId=folder;
        const index=layerInsertIndex(b,layer);
        const entry={kind:"layer-add",layer:copy(layer),index:index,selectedBefore:b.selectedLayerId,folderBefore:b.selectedFolderId??""};
        if(!editLayers(record=>{record.nextLayerId++;record.layers.splice(index,0,layer);record.selectedLayerId=layer.id;record.selectedFolderId="";return true;}))return false;
        pushArtworkHistory(b.id,entry);notice="NEW "+layerType(layer).toUpperCase()+" LAYER";return true;
    }
    function addLayer(){
        if(printMark())return canCreateArtworkLayer()&&requestPrintStack("add","layer-"+selectedBoard.nextLayerId,null);
        const b=selectedBoard;if(!canCreateArtworkLayer()||!b)return false;
        const layer=newLayer(b.nextLayerId),folder=b.selectedFolderId||(selectedLayer(b)?.folderId??"");
        if(folder)layer.folderId=folder;
        const index=layerInsertIndex(b,layer),entry={kind:"layer-add",layer:copy(layer),index:index,selectedBefore:b.selectedLayerId,folderBefore:b.selectedFolderId??""};
        if(!editLayers(record=>{record.nextLayerId++;record.layers.splice(index,0,layer);record.selectedLayerId=layer.id;record.selectedFolderId="";return true;}))return false;
        pushArtworkHistory(b.id,entry);return true;
    }
    // A folder deletion is one sparse structural journal entry. The exact
    // descendant closure includes hidden and collapsed members and refuses any lock.
    function folderDeletePlan(id,b=selectedBoard){
        const fs=folders(b),ls=layerList(b),root=fs.find(f=>f.id===id);
        const refuse=reason=>({ok:false,reason:reason});
        if(!b||!root||Folders.folderLocked(b,id))return refuse("FOLDER LOCKED OR UNAVAILABLE");
        const folderRows=fs.map((f,index)=>({record:f,index:index})).filter(row=>Folders.folderPath(b,row.record.id)?.some(f=>f.id===id));
        const ids=folderRows.map(row=>row.record.id);
        const layerRows=ls.map((l,index)=>({record:l,index:index})).filter(row=>ids.includes(row.record.folderId??""));
        if(folderRows.some(row=>Folders.folderLocked(b,row.record.id))||layerRows.some(row=>Folders.locked(b,row.record)))return refuse("FOLDER CONTAINS LOCKED CONTENT");
        return {ok:true,root:root,folderRows:folderRows,layerRows:layerRows,nonempty:folderRows.length>1||layerRows.length>0};
    }
    function folderDeleteSignature(plan){
        return plan?.ok?JSON.stringify([plan.folderRows,plan.layerRows]):"";
    }
    function deleteFolder(id,confirmed=false,expected=""){
        const b=selectedBoard,p=folderDeletePlan(id,b);
        if(!p.ok){notice=p.reason;return false;}
        if(pendingStroke||pendingRaster||pendingLasso||pendingGradient||pendingBlend||transformDraft){notice="FINISH ACTIVE ARTWORK EDIT";return false;}
        if(p.nonempty&&(!confirmed||expected!==folderDeleteSignature(p))){notice="CONFIRM CURRENT FOLDER AND ALL CONTENT DELETION";return false;}
        const ls=layerList(b),fs=folders(b),removedL=p.layerRows.map(row=>row.record.id),removedF=p.folderRows.map(row=>row.record.id);
        const entry={kind:"folder-delete",folderId:id,folderRows:copy(p.folderRows),layerRows:copy(p.layerRows),
            parentId:p.root.parentId??"",selectedBefore:b.selectedLayerId??"",folderBefore:b.selectedFolderId??"",
            beforeLayers:ls.map(l=>l.id),beforeFolders:fs.map(f=>f.id),
            afterLayers:ls.filter(l=>!removedL.includes(l.id)).map(l=>l.id),afterFolders:fs.filter(f=>!removedF.includes(f.id)).map(f=>f.id)};
        const firstRemoved=p.layerRows[0]?.index??0;
        entry.selectedAfter=entry.afterLayers.includes(entry.selectedBefore)?entry.selectedBefore:entry.afterLayers[Math.min(firstRemoved,entry.afterLayers.length-1)]??"";
        entry.folderAfter=entry.parentId;
        if(!editLayers(record=>replayFolderDelete(record,entry,false)))return false;
        leaveLayerMask();cancelRegionScratch();pushArtworkHistory(b.id,entry);notice="FOLDER DELETED // UNDO AVAILABLE";return true;
    }
    function replayFolderDelete(record,entry,reverse){
        const ls=layerList(record),fs=folders(record);
        // Do not overwrite unrelated structural changes or protected content
        // made outside the reversible journal.
        const same=(a,b)=>JSON.stringify(a)===JSON.stringify(b);
        if(!same(ls.map(l=>l.id),reverse?entry.afterLayers:entry.beforeLayers)||!same(fs.map(f=>f.id),reverse?entry.afterFolders:entry.beforeFolders)){notice="FOLDER STRUCTURE CHANGED";return false;}
        if(entry.parentId&&Folders.folderLocked(record,entry.parentId)){notice="DESTINATION FOLDER LOCKED";return false;}
        if(reverse){
            const restoredLayers=ls.slice(),restoredFolders=fs.slice();
            for(const row of entry.layerRows)restoredLayers.splice(row.index,0,copy(row.record));
            for(const row of entry.folderRows)restoredFolders.splice(row.index,0,copy(row.record));
            record.layers=restoredLayers;record.layerFolders=restoredFolders;
            record.selectedLayerId=entry.selectedBefore;record.selectedFolderId=entry.folderBefore;return true;
        }
        const p=folderDeletePlan(entry.folderId,record);
        if(!p.ok||!same(p.layerRows,entry.layerRows)||!same(p.folderRows,entry.folderRows)){notice="FOLDER CONTENT OR LOCK CHANGED";return false;}
        record.layers=ls.filter(l=>entry.afterLayers.includes(l.id));record.layerFolders=fs.filter(f=>entry.afterFolders.includes(f.id));
        record.selectedLayerId=entry.selectedAfter;record.selectedFolderId=entry.folderAfter;return true;
    }
    function deleteEmptyLayer(id){const l=layerList(selectedBoard).find(v=>v.id===id);return !!l&&!l.content.length&&deleteLayer(id,false);}
    function deleteLayer(id,confirmed=false){
        const b=selectedBoard,l=layerList(b).find(v=>v.id===id);if(!b||!l||Folders.locked(b,l)){notice="LAYER LOCKED OR UNAVAILABLE";return false;}
        if(Cels.isCel(b,id)){notice="ANIMATION CEL // DELETE CEL WORKFLOW NOT YET CONNECTED";return false;}
        if(!perspectiveDeleteAvailable(b,l)){notice="DELETE LINKED 3D BOXES BEFORE STAGE";return false;}
        if(l.content.length&&!confirmed){notice="CONFIRM NONEMPTY LAYER DELETION";return false;}
        if(printMark(b))return b.layers.length>1&&requestPrintStack("delete",id,null);
        if(pendingStroke||pendingGradient){notice="FINISH ACTIVE STROKE";return false;}
        const index=layerList(b).findIndex(v=>v.id===id),entry={kind:"layer-delete",layer:copy(l),index:index,selectedBefore:b.selectedLayerId};
        if(!editLayers(record=>{record.layers=record.layers.filter(v=>v.id!==id);if(record.selectedLayerId===id)record.selectedLayerId=record.layers[Math.min(index,record.layers.length-1)]?.id??"";record.selectedFolderId="";return true;}))return false;
        const histories=copy(strokeHistories),h=histories[b.id]??{undo:[],redo:[]};entry.sequence=++editSequence;h.undo=h.undo.concat([entry]).slice(-64);h.redo=[];
        while(h.undo.length>1&&JSON.stringify(h.undo).length>2097152)h.undo.shift();histories[b.id]=h;strokeHistories=histories;clearRegionRedos(b.id);cancelRegionScratch();notice="LAYER DELETED // UNDO AVAILABLE";return true;
    }
    function clipboardCaptureFailure(action){
        if(maskEditing){return "RETURN TO ARTWORK BEFORE CLIPBOARD OR TRANSFORM";}
        const b=selectedBoard,l=selectedLayer(b),region=activeRegion;
        if(isGuideLayer(l))return "GUIDE LAYER HAS NO PIXELS";
        if(FillPaint.isLayer(l)&&action!=="copy")return "EDIT FILL IN LAYER PROPERTIES OR RASTERIZE FIRST";
        if(FileObject.isLayer(l)&&action!=="copy")return "FILE OBJECT SOURCE IS IMMUTABLE // USE OPERATION OR RASTERIZE";
        if(RgbaTile.mark(l)&&action!=="copy"){return "TILED RASTER // CUT AND TRANSFORM NOT YET SUPPORTED";}
        if(!["copy","cut","transform"].includes(action)||!b||!l||!region?.bounds||!region.runs.length){return "SELECT ARTWORK FIRST";}
        if(!Folders.visible(b,l)){return "SHOW ACTIVE LAYER FIRST";}
        if(action==="transform"&&l.positionLocked)return "LAYER POSITION LOCKED";
        if(action==="transform"&&layerLinked(b,l)){return "LINKED LAYERS // WHOLE-LAYER MOVE ONLY; UNLINK TO TRANSFORM REGION";}
        if(action!=="copy"&&l.protectAlpha){return "PROTECT ALPHA // CUT/TRANSFORM REFUSED";}
        if(action!=="copy"&&coverageLayer(l)){return "COVERAGE TRANSFORM/CUT NOT YET SUPPORTED";}
        if(action!=="copy"&&vectorLayer(l)){return "PIXEL CUT/TRANSFORM REQUIRES RASTER OR ARTWORK LAYER";}
        if(action!=="copy"&&Folders.locked(b,l)){return "LAYER OR FOLDER LOCKED";}
        const bounds=region.bounds;
        if(bounds.w>512||bounds.h>512||bounds.w*bounds.h>262144){return "CLIPBOARD PATCH LIMIT // 512×512 SELECTION BOUNDS";}
        return "";
    }
    function clipboardCaptureReceipt(action){
        const reason=clipboardCaptureFailure(action);if(reason){notice=reason;return null;}
        const b=selectedBoard,l=selectedLayer(b),region=activeRegion,bounds=region.bounds;
        return {action:action,boardId:b.id,layerId:l.id,signature:regionSignature(b),width:boardWidth(b),height:boardHeight(b),
            selectionSignature:JSON.stringify(region),bounds:copy(bounds),runs:copy(region.runs)};
    }
    function rasterMarkBounds(mark,b){
        let x0=boardWidth(b),y0=boardHeight(b),x1=0,y1=0,pad=0;
        function include(x,y){x0=Math.min(x0,x);y0=Math.min(y0,y);x1=Math.max(x1,x);y1=Math.max(y1,y);}
        if(mark.kind==="region-fill"){for(const r of mark.runs){include(r.x,r.y);include(r.x+r.w,r.y+1);}}
        else if(mark.kind==="stroke"){
            for(const p of mark.points)include(p[0],p[1]);pad=mark.width+2;
            if(mark.tool==="figure"&&["curve","bezier"].includes(mark.figure.mode)){
                const a=mark.points[0],c=mark.points[mark.points.length-1],dx=c[0]-a[0],dy=c[1]-a[1],f=mark.figure;
                if(f.mode==="curve")include((a[0]+c[0])/2-dy*f.bendA/100,(a[1]+c[1])/2+dx*f.bendA/100);
                else{include(a[0]+dx/3-dy*f.bendA/100,a[1]+dy/3+dx*f.bendA/100);include(a[0]+dx*2/3-dy*f.bendB/100,a[1]+dy*2/3+dx*f.bendB/100);}
            }
        }else return null;
        x0=Math.max(0,Math.floor(x0-pad));y0=Math.max(0,Math.floor(y0-pad));x1=Math.min(boardWidth(b),Math.ceil(x1+pad));y1=Math.min(boardHeight(b),Math.ceil(y1+pad));
        const w=x1-x0,h=y1-y0;if(w<1||h<1||w*h>16777216||Math.ceil(w/512)*Math.ceil(h/512)>128)return null;
        return {x:x0,y:y0,width:w,height:h};
    }
    function rasterSourceValid(r){
        const b=selectedBoard,l=selectedLayer(b);return !!r&&!!b&&!!l&&r.boardId===b.id&&r.layerId===l.id&&r.signature===regionSignature(b)&&r.selectionSignature===JSON.stringify(activeRegion)&&r.width===boardWidth(b)&&r.height===boardHeight(b)&&rasterLayer(l)&&Folders.visible(b,l)&&!Folders.locked(b,l);
    }
    function requestRasterMark(mark){
        const b=selectedBoard,l=selectedLayer(b);if(!b||!l||!rasterLayer(l)||pendingRaster||Folders.locked(b,l))return false;
        if(l.protectAlpha&&(mark.erase||mark.tool==="eraser"||mark.paint?.kind==="erase")){pendingStroke=null;notice="PROTECT ALPHA // CAN NOT ERASE COVERAGE";return false;}
        mark=copy(mark);if(l.protectAlpha)mark.protectAlpha=true;else delete mark.protectAlpha;
        const bounds=rasterMarkBounds(mark,b);if(!bounds){pendingStroke=null;notice="RASTER STROKE TILE LIMIT // NO CHANGE";return false;}
        const tiled=wantsRgbaTile(b,l);if(tiled&&!rgbaTileAdmissible(b,l)){pendingStroke=null;notice="TILED RASTER // 16M PAGE / 128M BOARD LIMIT";return false;}
        if(mark.gridEraser&&!RasterEraser.runs(mark.points,mark.width,bounds.x,bounds.y,bounds.x+bounds.width,bounds.y+bounds.height)){pendingStroke=null;notice="RASTER ERASER MASK LIMIT // NO CHANGE";return false;}
        const r={boardId:b.id,layerId:l.id,signature:regionSignature(b),selectionSignature:JSON.stringify(activeRegion),selectionRuns:copy(activeRegion?.runs??[]),width:boardWidth(b),height:boardHeight(b),bounds:bounds,mark:copy(mark)};if(tiled){r.rgbaSerial=++rgbaTileSerial;r.rgbaBasis=copy(RgbaTile.mark(l));}
        pendingRaster=r;pendingStroke={boardId:b.id,layerId:l.id,mark:copy(mark)};rasterMarkRequested(r);return true;
    }
    function cancelRasterMark(){pendingRaster=null;pendingStroke=null;return true;}
    function finishRgbaTileEdit(serial,result){
        const r=pendingRaster,b=selectedBoard,l=selectedLayer(b);
        if(!r||r.rgbaSerial!==serial)return false;
        if(!rasterSourceValid(r)||!RgbaTile.sources(result?.mark,result?.assetSources)||result.mark.width!==r.width||result.mark.height!==r.height){cancelRasterMark();notice="RGBA TILE SOURCE CHANGED OR INVALID";return false;}
        const from=RgbaTile.mark(l),to=copy(result.mark);
        if(JSON.stringify(from)!==JSON.stringify(r.rgbaBasis)){cancelRasterMark();return false;}
        if(JSON.stringify(from)===JSON.stringify(to)){cancelRasterMark();return true;}
        const entry={kind:"rgba-tile-edit",layerId:l.id,from:copy(from),to:to,paths:copy(result.assetSources),tool:r.mark.tool??r.mark.kind};
        if(!editLayers(record=>replayRgbaTileEdit(record,entry,false),false,true)){cancelRasterMark();return false;}
        cancelRasterMark();pushArtworkHistory(b.id,entry);notice="TILED RASTER PIXELS UPDATED // UNDO AVAILABLE";return true;
    }
    function replayRgbaTileEdit(record,entry,reverse){
        const l=record.layers.find(v=>v.id===entry.layerId),expected=reverse?entry.to:entry.from,value=reverse?entry.from:entry.to;
        if(!l||l.storageType!=="raster"||Folders.locked(record,l)||JSON.stringify(RgbaTile.mark(l))!==JSON.stringify(expected)||!expected&&l.content.length)return false;
        l.content=value?[copy(value)]:[];record.assetSources=Object.assign({},record.assetSources??{},entry.paths??{});
        return RgbaTile.boardValid(record)&&(!value||RgbaTile.sources(value,record.assetSources));
    }
    function finishRasterMark(r,marks){
        const b=selectedBoard,l=selectedLayer(b);if(!pendingRaster||r.rgbaSerial||!rasterSourceValid(r)||!Array.isArray(marks)){cancelRasterMark();notice="RASTER SOURCE CHANGED // NO CHANGE";return false;}
        if(!marks.length){cancelRasterMark();notice="NO PIXEL CHANGE";return true;}
        const stats=inkStats(b);if(stats.strokes+marks.length>maxDocumentStrokes||stats.runs+marks.reduce((n,m)=>n+m.runs.length,0)>32768||stats.layers>=maxStrokeLayers&&!Cels.isCel(b,l.id)&&!l.content.length){cancelRasterMark();notice="RASTER DOCUMENT LIMIT // NO CHANGE";return false;}
        const entry={kind:"raster-edit",layerId:l.id,marks:copy(marks),beforeCount:l.content.length,storageBefore:l.storageType??null,storageAfter:coverageLayer(l)?l.storageType:"raster"};
        // Keep the exact held preview until the replacement tile record is
        // admitted; never publish a cleared pending overlay before its owner.
        if(!editLayers(record=>{const t=record.layers.find(v=>v.id===l.id);if(!t||Folders.locked(record,t)||t.content.length!==entry.beforeCount)return false;t.content=t.content.concat(marks);t.storageType=entry.storageAfter;return JSON.stringify(record.layers).length<=780000;})){cancelRasterMark();return false;}
        cancelRasterMark();pushArtworkHistory(b.id,entry);notice="RASTER PIXELS UPDATED // UNDO AVAILABLE";return true;
    }
    function rasterPatchRecord(payload){
        const encoded=Selection.encodeRasterRuns(payload);if(!encoded.ok){notice=encoded.reason;return null;}
        if(!encoded.runs.length){notice="CLIPBOARD CONTAINS NO VISIBLE ARTWORK";return null;}
        const mark={kind:"raster-patch",x:encoded.x,y:encoded.y,width:encoded.width,height:encoded.height,runs:encoded.runs.map(r=>[r.x,r.y,r.w,r.r,r.g,r.b,r.a])};
        if(JSON.stringify(mark).length>450000){notice="RASTER PATCH BYTE LIMIT";return null;}
        return mark;
    }
    function pushArtworkHistory(boardId,entry){
        const histories=copy(strokeHistories),history=histories[boardId]??{undo:[],redo:[]};
        entry.sequence=++editSequence;history.undo=history.undo.concat([entry]).slice(-64);history.redo=[];
        while(history.undo.length>1&&JSON.stringify(history.undo).length>2097152)history.undo.shift();
        histories[boardId]=history;strokeHistories=histories;clearRegionRedos(boardId);wandWitness=null;
    }
    function acceptClipboardCapture(receipt,rgba,w,h){
        const b=selectedBoard,l=selectedLayer(b),region=activeRegion;
        if(!receipt||!b||!l||receipt.boardId!==b.id||receipt.layerId!==l.id||receipt.signature!==regionSignature(b)||receipt.width!==boardWidth(b)||receipt.height!==boardHeight(b)||receipt.selectionSignature!==JSON.stringify(region)||w!==receipt.bounds.w||h!==receipt.bounds.h||pendingStroke||pendingGradient){notice="CLIPBOARD SOURCE CHANGED";return false;}
        if(receipt.action!=="copy"&&Folders.locked(b,l)){notice="CUT SOURCE NOT AVAILABLE";return false;}
        const local=receipt.runs.map(r=>({x:r.x-receipt.bounds.x,y:r.y-receipt.bounds.y,w:r.w}));
        const cropped=Selection.crop(rgba,w,h,local);if(!cropped.ok){notice=cropped.reason;return false;}
        const payload=cropped.payload;payload.x+=receipt.bounds.x;payload.y+=receipt.bounds.y;
        if(!Selection.validPayload(payload)){notice="CLIPBOARD PATCH INVALID";return false;}
        const patch=rasterPatchRecord(payload);if(!patch)return false; // Never erase before exact Paste representation is admitted.
        if(receipt.action==="transform")return beginTransform(receipt,payload);
        if(receipt.action==="cut"){
            const stats=inkStats(b),mark={kind:"raster-cut",width:boardWidth(b),height:boardHeight(b),runs:copy(receipt.runs)};
            if(stats.strokes>=maxDocumentStrokes||stats.runs+mark.runs.length>32768||stats.layers>=maxStrokeLayers&&!Cels.isCel(b,l.id)&&!l.content.some(v=>v.kind!=="image")){notice="CUT DOCUMENT LIMIT";return false;}
            if(!editLayers(record=>{const target=record.layers.find(v=>v.id===l.id);if(!target||Folders.locked(record,target))return false;target.content=target.content.concat([mark]);if(JSON.stringify(record.layers).length>780000){notice="CUT DOCUMENT BYTE LIMIT";return false;}return true;}))return false;
            pushArtworkHistory(b.id,{layerId:l.id,mark:copy(mark)});
        }
        selectionClipboard=payload;notice=receipt.action==="cut"?"CUT // LOCAL CLIPBOARD":"COPIED // LOCAL CLIPBOARD";return true;
    }

    // A board-space lasso acts on all explicitly selected independent raster
    // rows. There is no composite capture: each source is sampled in isolation.
    function multiTransformPlan(){
        const b=selectedBoard,l=selectedLayer(b),r=activeRegion,ids=mergeSelectionIds;
        function refuse(reason){return {ok:false,reason:reason};}
        if(!b||!l||!r?.runs?.length||ids.length<2||!ids.includes(l.id)||rowSelectionIds.length!==ids.length||b.selectedFolderId)return refuse("SELECT RASTER LAYERS AND AN ACTIVE REGION");
        if(maskEditing||printMark(b)||b.animation||pendingStroke||pendingRaster||pendingLasso||pendingGradient||pendingBlend||pendingPrint||pendingPrintStack||tabletStrokePreviews.length)return refuse("FINISH ACTIVE ARTWORK EDIT");
        if(ids.length>8||!r.bounds||r.bounds.w>512||r.bounds.h>512||r.bounds.w*r.bounds.h*ids.length>262144)return refuse("MULTI-LAYER TRANSFORM SAMPLE LIMIT");
        const layers=ids.map(id=>layerList(b).find(v=>v.id===id));
        if(layers.some(v=>!multiTransformEligible(b,v)))return refuse("MULTI-TRANSFORM REQUIRES VISIBLE UNLOCKED INDEPENDENT RASTER LAYERS");
        if(layerList(b).some(v=>v.clipBaseId&&(ids.includes(v.id)||ids.includes(Folders.resolvedClip(b,v)))))return refuse("MULTI-TRANSFORM CLIPPING RELATION NOT SUPPORTED");
        return {ok:true,ids:ids.slice()};
    }
    function multiTransformEligible(b,l,allowTiled=false){
        return !!l&&l.storageType==="raster"&&(allowTiled||!RgbaTile.mark(l))&&!l.positionLocked&&!l.protectAlpha&&!l.mask&&!l.linkGroupId&&!l.clipBaseId&&!Style.active(l.layerStyle)&&!isGuideLayer(l)&&!Folders.locked(b,l)&&Folders.visible(b,l);
    }
    function multiTransformReceipt(mode){
        const p=multiTransformPlan();if(!p.ok){notice=p.reason;return null;}
        if(!["move","scale","free"].includes(mode)){notice="MULTI-LAYER MESH NOT SUPPORTED";return null;}
        const b=selectedBoard,r=activeRegion;
        return {kind:"multi-transform",mode:mode,boardId:b.id,layerId:b.selectedLayerId,ids:p.ids,signature:regionSignature(b),selectionSignature:JSON.stringify(r),width:boardWidth(b),height:boardHeight(b),bounds:copy(r.bounds),runs:copy(r.runs)};
    }
    function multiTransformValid(r){
        const b=selectedBoard,p=multiTransformPlan();
        return !!r&&p.ok&&r.boardId===b.id&&r.layerId===b.selectedLayerId&&r.signature===regionSignature(b)&&r.selectionSignature===JSON.stringify(activeRegion)&&r.width===boardWidth(b)&&r.height===boardHeight(b)&&JSON.stringify(r.ids)===JSON.stringify(p.ids);
    }
    function multiTransformSample(r,id,rgba,w,h){
        if(!multiTransformValid(r)||!r.ids.includes(id)||w!==r.bounds.w||h!==r.bounds.h)return null;
        const local=r.runs.map(v=>({x:v.x-r.bounds.x,y:v.y-r.bounds.y,w:v.w}));
        const result=Selection.crop(rgba,w,h,local);if(!result.ok)return null;
        result.payload.x+=r.bounds.x;result.payload.y+=r.bounds.y;
        return Selection.validPayload(result.payload)?{id:id,payload:result.payload}:null;
    }
    function beginMultiTransform(r,sources){
        if(!multiTransformValid(r)||!Array.isArray(sources)||JSON.stringify(sources.map(v=>v.id))!==JSON.stringify(r.ids)||sources.some(v=>!Selection.validPayload(v.payload)))return false;
        if(!sources.some(v=>v.payload.rgba.some((n,i)=>i%4===3&&n!==0))){notice="NO SELECTED ARTWORK ON ANY LAYER";return false;}
        transformDraft={receipt:r,mode:r.mode,multi:true,sources:sources,dx:0,dy:0,sx:100,sy:100,angle:0,shear:0,selection:copy(activeRegion),marks:[]};
        notice="MULTI-LAYER TRANSFORM // APPLY OR CANCEL";return true;
    }
    function updateMultiTransform(changes){
        const d=transformDraft;if(!d?.multi||!multiTransformValid(d.receipt)){cancelTransform();notice="MULTI-LAYER SOURCE CHANGED";return false;}
        const q=Object.assign({},d,changes),r=d.receipt,p=r.bounds,cx=p.x+p.w/2,cy=p.y+p.h/2,t=q.angle*Math.PI/180;
        if(![q.dx,q.dy,q.sx,q.sy,q.angle,q.shear].every(Number.isFinite)||q.sx<10||q.sx>400||q.sy<10||q.sy>400||Math.abs(q.shear)>150)return false;
        const a=Math.cos(t)*q.sx/100,b=Math.sin(t)*q.sx/100,c=Math.cos(t)*q.shear/100-Math.sin(t)*q.sy/100,f=Math.sin(t)*q.shear/100+Math.cos(t)*q.sy/100,tx=cx+q.dx-a*cx-c*cy,ty=cy+q.dy-b*cx-f*cy;
        if([[p.x,p.y],[p.x+p.w,p.y],[p.x+p.w,p.y+p.h],[p.x,p.y+p.h]].some(v=>a*v[0]+c*v[1]+tx<-.00001||b*v[0]+f*v[1]+ty<-.00001||a*v[0]+c*v[1]+tx>r.width+.00001||b*v[0]+f*v[1]+ty>r.height+.00001)){notice="TRANSFORM OUTSIDE PAGE";return false;}
        const records=[];let mask=null,total=0;
        for(const source of d.sources){
            const result=Selection.transform(source.payload,{a:a,b:b,c:c,d:f,tx:tx,ty:ty},r.width,r.height);
            if(!result.ok){notice=result.reason;return false;}
            total+=result.payload.width*result.payload.height;
            if(total>262144){notice="MULTI-LAYER TRANSFORM OUTPUT LIMIT";return false;}
            if(!mask){const runs=Selection.boardRuns(result.payload);if(!runs.ok)return false;mask=Sparse.combine(r.width,r.height,[],runs.runs,"replace");if(!mask.ok)return false;}
            // Empty source selection contributes no destructive cut or patch.
            if(!source.payload.rgba.some((n,i)=>i%4===3&&n!==0))continue;
            const patch=rasterPatchRecord(result.payload);if(!patch)return false;
            records.push({id:source.id,marks:[{kind:"raster-cut",width:r.width,height:r.height,runs:copy(r.runs)},patch]});
        }
        if(!records.length)return false;
        q.selection={boardId:r.boardId,layerId:r.layerId,width:r.width,height:r.height,runs:mask.runs,pixels:mask.pixels,bounds:mask.bounds};
        q.marks=records;transformDraft=q;notice="MULTI-LAYER TRANSFORM PREVIEW // APPLY OR CANCEL";return true;
    }
    function applyMultiTransform(){
        const d=transformDraft,b=selectedBoard;
        if(!d?.multi||!multiTransformValid(d.receipt)||!d.marks.length){notice="NO VALID MULTI-LAYER PREVIEW";return false;}
        if(d.dx===0&&d.dy===0&&d.sx===100&&d.sy===100&&d.angle===0&&d.shear===0)return cancelTransform();
        const key=regionKey(b,selectedLayer(b)),h=selectionHistory(),next=Object.assign({},regionHistories);
        next[key]=Object.assign({},h,{current:copy(d.selection),redo:[]});
        const entry={kind:"selection-transform",multi:true,layerId:d.receipt.layerId,beforeSelection:copy(activeRegion),afterSelection:copy(d.selection),records:d.marks.map(v=>({id:v.id,before:copy(layerList(b).find(l=>l.id===v.id).content),marks:copy(v.marks)}))};
        if(JSON.stringify(next).length>maxRegionHistoryBytes||JSON.stringify(entry).length>2097152){notice="MULTI-LAYER TRANSFORM HISTORY LIMIT";return false;}
        if(!editLayers(record=>mutateMultiTransform(record,entry,false))){notice="MULTI-LAYER TRANSFORM LIMIT OR SOURCE CHANGED // NO CHANGE";return false;}
        regionHistories=next;transformDraft=null;pushArtworkHistory(b.id,entry);notice="LAYERS TRANSFORMED // UNDO AVAILABLE";return true;
    }
    function mutateMultiTransform(record,entry,reverse){
        const ids=entry.records.map(v=>v.id);
        if(record.layers.some(v=>v.clipBaseId&&(ids.includes(v.id)||ids.includes(Folders.resolvedClip(record,v)))))return false;
        for(const item of entry.records){
            const l=record.layers.find(v=>v.id===item.id);
            if(!multiTransformEligible(record,l)||JSON.stringify(l.content)!==JSON.stringify(reverse?item.before.concat(item.marks):item.before))return false;
        }
        for(const item of entry.records){const l=record.layers.find(v=>v.id===item.id);l.content=copy(reverse?item.before:item.before.concat(item.marks));}
        const stats=inkStats(record);
        return stats.strokes<=maxDocumentStrokes&&stats.runs<=32768&&stats.layers<=maxStrokeLayers&&JSON.stringify(record.layers).length<=780000;
    }
    function replayMultiTransform(entry,reverse){
        const b=selectedBoard,l=layerList(b).find(v=>v.id===entry.layerId),key=regionKey(b,l),h=regionHistories[key];
        if(!l||!h||JSON.stringify(h.current)!==JSON.stringify(reverse?entry.afterSelection:entry.beforeSelection))return false;
        if(!editLayers(record=>mutateMultiTransform(record,entry,reverse)))return false;
        const next=Object.assign({},regionHistories);next[key]=Object.assign({},h,{current:copy(reverse?entry.beforeSelection:entry.afterSelection)});regionHistories=next;
        if(selectedLayer(selectedBoard)?.id!==entry.layerId)selectLayer(entry.layerId);return true;
    }
    function wantsTiledTransform(){
        const b=selectedBoard,ids=rowSelectionIds.length>1?mergeSelectionIds:[b?.selectedLayerId];
        return layerList(b).some(l=>ids.includes(l.id)&&RgbaTile.mark(l));
    }
    function tiledTransformPlan(){
        const b=selectedBoard,r=activeRegion,l=selectedLayer(b),ids=rowSelectionIds.length>1?mergeSelectionIds:[l?.id];
        function refuse(reason){return {ok:false,reason:reason};}
        if(!b||!l||!r?.runs?.length||!ids.includes(l.id)||rowSelectionIds.length>1&&rowSelectionIds.length!==ids.length||b.selectedFolderId)return refuse("SELECT TILED RASTER LAYERS AND A REGION");
        if(!rgbaTileEnabled||maskEditing||printMark(b)||b.animation||pendingStroke||pendingRaster||pendingLasso||pendingGradient||pendingBlend||pendingPrint||pendingPrintStack||tabletStrokePreviews.length)return refuse("TILED TRANSFORM NOT AVAILABLE DURING CURRENT EDIT");
        if(ids.length>8||!r.bounds||!Sparse.validRuns(boardWidth(b),boardHeight(b),r.runs))return refuse("TILED TRANSFORM SELECTION LIMIT");
        const layers=ids.map(id=>layerList(b).find(v=>v.id===id));
        if(layers.some(v=>!multiTransformEligible(b,v,true)||!RgbaTile.sources(RgbaTile.mark(v),b.assetSources)))return refuse("TILED TRANSFORM REQUIRES VISIBLE UNLOCKED INDEPENDENT TILED RASTER LAYERS");
        if(layerList(b).some(v=>v.clipBaseId&&(ids.includes(v.id)||ids.includes(Folders.resolvedClip(b,v)))))return refuse("TILED TRANSFORM CLIPPING RELATION NOT SUPPORTED");
        return {ok:true,ids:ids.slice(),layers:layers.map(v=>({id:v.id,basis:copy(RgbaTile.mark(v))}))};
    }
    function tiledTransformValid(r){
        const b=selectedBoard,p=tiledTransformPlan();
        return !!r&&p.ok&&r.boardId===b.id&&r.layerId===b.selectedLayerId&&r.signature===regionSignature(b)&&r.selectionSignature===JSON.stringify(activeRegion)&&r.width===boardWidth(b)&&r.height===boardHeight(b)&&JSON.stringify(r.layers)===JSON.stringify(p.layers);
    }
    function beginTiledTransform(mode){
        const p=tiledTransformPlan();if(!p.ok){notice=p.reason;return false;}
        if(!["move","scale","free"].includes(mode)){notice="TILED MESH NOT SUPPORTED";return false;}
        const b=selectedBoard,r=activeRegion,receipt={kind:"tiled-transform",mode:mode,boardId:b.id,layerId:b.selectedLayerId,ids:p.ids,layers:p.layers,signature:regionSignature(b),selectionSignature:JSON.stringify(r),width:boardWidth(b),height:boardHeight(b),bounds:copy(r.bounds),runs:copy(r.runs)};
        transformDraft={receipt:receipt,mode:mode,tiled:true,state:TiledAffine.initial(receipt,++rgbaTileSerial),dx:0,dy:0,sx:100,sy:100,angle:0,shear:0,selection:copy(r),marks:[]};
        notice="TILED TRANSFORM // DRAG, WAIT FOR PREVIEW, THEN APPLY";return true;
    }
    function updateTiledTransform(changes){
        const d=transformDraft;if(!d?.tiled||!tiledTransformValid(d.receipt)){cancelTransform();notice="TILED TRANSFORM SOURCE CHANGED";return false;}
        const state=TiledAffine.update(d.state,changes);
        if(!state){notice="TILED TRANSFORM OUTSIDE PAGE OR PREVIEW LIMIT // CANCEL TO RESTART";return false;}
        if(state===d.state)return true;
        transformDraft=Object.assign({},d,state.values,{state:state,marks:[],selection:copy(activeRegion)});notice=state.matrix?"TILED PREVIEW PENDING // APPLY DISABLED":"TILED TRANSFORM // NO CHANGE";return true;
    }
    function tiledStageRequest(){
        const d=transformDraft;if(!d?.tiled||!tiledTransformValid(d.receipt))return null;
        const state=TiledAffine.stage(d.state);if(!state)return null;
        transformDraft=Object.assign({},d,{state:state});
        const r=d.receipt;return {serial:state.serial,revision:state.revision,receipt:r,request:{operation:"stage-rgba-affine",width:r.width,height:r.height,layers:r.layers,runs:r.runs,matrix:state.matrix}};
    }
    function tiledStageMatches(packet){
        const d=transformDraft;return !!d?.tiled&&tiledTransformValid(d.receipt)&&packet.serial===d.state.serial&&packet.revision===d.state.pending?.revision&&JSON.stringify(packet.receipt)===JSON.stringify(d.receipt)&&JSON.stringify(packet.request)===JSON.stringify({operation:"stage-rgba-affine",width:d.receipt.width,height:d.receipt.height,layers:d.receipt.layers,runs:d.receipt.runs,matrix:d.state.matrix});
    }
    function acceptTiledStage(serial,revision,result){
        const d=transformDraft;if(!d?.tiled||!tiledTransformValid(d.receipt)||d.state.serial!==serial||d.state.pending?.revision!==revision)return false;
        const r=d.receipt,exact=result?.ok===true&&Array.isArray(result.layers)&&result.layers.length===r.layers.length&&result.layers.every((v,i)=>v.id===r.layers[i].id&&v.basis===r.layers[i].basis.sha256&&RgbaTile.sources(v.mark,result.assetSources)&&v.mark.width===r.width&&v.mark.height===r.height);
        const mask=exact?Sparse.combine(r.width,r.height,[],result.selectionRuns,"replace"):null;
        const state=TiledAffine.accept(d.state,serial,revision,result,!!mask?.ok);
        if(!state)return false;
        const ready=TiledAffine.mayApply(state),selection=ready?{boardId:r.boardId,layerId:r.layerId,width:r.width,height:r.height,runs:mask.runs,pixels:mask.pixels,bounds:mask.bounds}:copy(activeRegion);
        transformDraft=Object.assign({},d,{state:state,selection:selection,marks:ready?result.layers:[]});
        notice=ready?"TILED TRANSFORM PREVIEW // APPLY OR CANCEL":state.failedRevision===state.revision?"TILED PREVIEW REFUSED // CHANGE POSE OR CANCEL":"TILED PREVIEW PENDING";
        return ready;
    }
    function transformBoard(board){
        const d=transformDraft;
        return d?.tiled&&transformActive&&board.id===d.receipt.boardId&&TiledAffine.mayApply(d.state)?Object.assign({},board,{assetSources:Object.assign({},board.assetSources??{},d.state.ready.assetSources)}):board;
    }
    function applyTiledTransform(){
        const d=transformDraft,b=selectedBoard;if(!d?.tiled||!tiledTransformValid(d.receipt)||!TiledAffine.mayApply(d.state)){notice="WAIT FOR EXACT TILED PREVIEW // NO CHANGE";return false;}
        const key=regionKey(b,selectedLayer(b)),h=selectionHistory(),next=Object.assign({},regionHistories);
        next[key]=Object.assign({},h,{current:copy(d.selection),redo:[]});
        const entry={kind:"selection-transform",tiled:true,layerId:d.receipt.layerId,beforeSelection:copy(activeRegion),afterSelection:copy(d.selection),records:d.marks.map((v,i)=>({id:v.id,before:copy(d.receipt.layers[i].basis),after:copy(v.mark)})),paths:copy(d.state.ready.assetSources)};
        if(JSON.stringify(next).length>maxRegionHistoryBytes||JSON.stringify(entry).length>2097152){notice="TILED TRANSFORM HISTORY LIMIT";return false;}
        if(!editLayers(record=>mutateTiledTransform(record,entry,false),false,true)){notice="TILED TRANSFORM SOURCE CHANGED // NO CHANGE";return false;}
        regionHistories=next;transformDraft=null;pushArtworkHistory(b.id,entry);notice="TILED LAYERS TRANSFORMED // UNDO AVAILABLE";return true;
    }
    function mutateTiledTransform(record,entry,reverse){
        const ids=entry.records.map(v=>v.id);if(record.layers.some(v=>v.clipBaseId&&(ids.includes(v.id)||ids.includes(Folders.resolvedClip(record,v)))))return false;
        for(const item of entry.records){const l=record.layers.find(v=>v.id===item.id);if(!multiTransformEligible(record,l,true)||JSON.stringify(RgbaTile.mark(l))!==JSON.stringify(reverse?item.after:item.before))return false;}
        record.assetSources=Object.assign({},record.assetSources??{},entry.paths);
        for(const item of entry.records){const mark=reverse?item.before:item.after;if(!RgbaTile.sources(mark,record.assetSources))return false;record.layers.find(v=>v.id===item.id).content=[copy(mark)];}
        return RgbaTile.boardValid(record);
    }
    function replayTiledTransform(entry,reverse){
        const b=selectedBoard,l=layerList(b).find(v=>v.id===entry.layerId),key=regionKey(b,l),h=regionHistories[key];
        if(!l||!h||JSON.stringify(h.current)!==JSON.stringify(reverse?entry.afterSelection:entry.beforeSelection))return false;
        if(!editLayers(record=>mutateTiledTransform(record,entry,reverse),false,true))return false;
        const next=Object.assign({},regionHistories);next[key]=Object.assign({},h,{current:copy(reverse?entry.beforeSelection:entry.afterSelection)});regionHistories=next;
        if(selectedLayer(selectedBoard)?.id!==entry.layerId)selectLayer(entry.layerId);return true;
    }
    function transformSourceValid(r){
        if(r?.kind==="tiled-transform")return tiledTransformValid(r);
        if(r?.kind==="multi-transform")return multiTransformValid(r);
        if(r?.kind==="linked-move")return linkedMoveSourceValid(r);
        const b=selectedBoard,l=selectedLayer(b);return !!r&&!!b&&!!l&&!l.positionLocked&&r.boardId===b.id&&r.layerId===l.id&&r.signature===regionSignature(b)&&r.selectionSignature===JSON.stringify(activeRegion)&&r.width===boardWidth(b)&&r.height===boardHeight(b)&&Folders.visible(b,l)&&!Folders.locked(b,l)&&!pendingStroke&&!pendingGradient;
    }
    function beginTransform(receipt,payload){
        if(!transformSourceValid(receipt)||!["move","scale","free","mesh"].includes(receipt.mode))return false;
        const mesh=receipt.mode==="mesh"?Mesh.planFor(payload):null;
        if(mesh&&!mesh.ok){notice=mesh.reason;return false;}
        transformDraft={receipt:receipt,payload:payload,mode:receipt.mode,mesh:mesh,nodes:mesh?copy(mesh.points):null,dx:0,dy:0,sx:100,sy:100,angle:0,shear:0,selection:copy(activeRegion),marks:[]};
        notice=receipt.mode==="mesh"?(mesh.kind==="contour"?"DRAG CONTOUR MESH // APPLY OR CANCEL":"DRAG MESH HANDLES // APPLY OR CANCEL"):"DRAG SELECTION // APPLY OR CANCEL";return true;
    }
    function updateTransform(changes){
        if(transformDraft?.linked)return updateLinkedMove(changes);
        if(transformDraft?.multi)return updateMultiTransform(changes);
        if(transformDraft?.tiled)return updateTiledTransform(changes);
        const d=transformDraft;if(d?.mode==="mesh")return false;if(!transformSourceValid(d?.receipt)){cancelTransform();notice="TRANSFORM SOURCE CHANGED";return false;}
        const q=Object.assign({},d,changes);if(![q.dx,q.dy,q.sx,q.sy,q.angle,q.shear].every(Number.isFinite)||q.sx<10||q.sx>400||q.sy<10||q.sy>400||Math.abs(q.shear)>150)return false;
        const p=d.payload,cx=p.x+p.width/2,cy=p.y+p.height/2,t=q.angle*Math.PI/180;
        const a=Math.cos(t)*q.sx/100,b=Math.sin(t)*q.sx/100,c=Math.cos(t)*q.shear/100-Math.sin(t)*q.sy/100,f=Math.sin(t)*q.shear/100+Math.cos(t)*q.sy/100;
        const result=Selection.transform(p,{a:a,b:b,c:c,d:f,tx:cx+q.dx-a*cx-c*cy,ty:cy+q.dy-b*cx-f*cy},d.receipt.width,d.receipt.height);
        if(!result.ok){notice=result.reason;return false;}
        // Refuse partial clipping: the engine permits clipping, but an edit
        // should never silently discard artwork beyond the page on Apply.
        const corners=[[p.x,p.y],[p.x+p.width,p.y],[p.x+p.width,p.y+p.height],[p.x,p.y+p.height]];
        const tx=cx+q.dx-a*cx-c*cy,ty=cy+q.dy-b*cx-f*cy;
        if(corners.some(v=>a*v[0]+c*v[1]+tx<-.00001||b*v[0]+f*v[1]+ty<-.00001||a*v[0]+c*v[1]+tx>d.receipt.width+.00001||b*v[0]+f*v[1]+ty>d.receipt.height+.00001)){notice="TRANSFORM OUTSIDE PAGE";return false;}
        const patch=rasterPatchRecord(result.payload),runs=Selection.boardRuns(result.payload);if(!patch||!runs.ok)return false;
        const mask=Sparse.combine(d.receipt.width,d.receipt.height,[],runs.runs,"replace");if(!mask.ok)return false;
        q.selection={boardId:d.receipt.boardId,layerId:d.receipt.layerId,width:d.receipt.width,height:d.receipt.height,runs:mask.runs,pixels:mask.pixels,bounds:mask.bounds};
        q.marks=[{kind:"raster-cut",width:d.receipt.width,height:d.receipt.height,runs:copy(d.receipt.runs)},patch];transformDraft=q;notice="TRANSFORM PREVIEW // APPLY OR CANCEL";return true;
    }
    function updateMeshNode(index,x,y){
        const d=transformDraft;if(!transformSourceValid(d?.receipt)||d.mode!=="mesh"||!Number.isInteger(index)||index<0||index>=d.nodes.length||!Number.isFinite(x)||!Number.isFinite(y)){notice="MESH SOURCE CHANGED";return false;}
        const nodes=copy(d.nodes);nodes[index]=[Math.round(x*10)/10,Math.round(y*10)/10];
        if(nodes.some(v=>v[0]<0||v[1]<0||v[0]>d.receipt.width||v[1]>d.receipt.height)){notice="MESH OUTSIDE PAGE";return false;}
        const result=Mesh.transform(d.payload,nodes,d.receipt.width,d.receipt.height,d.mesh);if(!result.ok){notice=result.reason;return false;}
        const patch=rasterPatchRecord(result.payload),runs=Selection.boardRuns(result.payload);if(!patch||!runs.ok)return false;
        const mask=Sparse.combine(d.receipt.width,d.receipt.height,[],runs.runs,"replace");if(!mask.ok)return false;
        const selection={boardId:d.receipt.boardId,layerId:d.receipt.layerId,width:d.receipt.width,height:d.receipt.height,runs:mask.runs,pixels:mask.pixels,bounds:mask.bounds};
        const marks=[{kind:"raster-cut",width:d.receipt.width,height:d.receipt.height,runs:copy(d.receipt.runs)},patch];
        transformDraft=Object.assign({},d,{nodes:nodes,selection:selection,marks:marks});notice="MESH PREVIEW // APPLY OR CANCEL";return true;
    }
    function resetMesh(){
        const d=transformDraft;if(!transformActive||d.mode!=="mesh")return false;
        transformDraft=Object.assign({},d,{nodes:copy(d.mesh.points),selection:copy(activeRegion),marks:[]});notice="MESH RESET";return true;
    }
    function transformLayers(board){
        const ls=layerList(board),d=transformDraft;if(!transformActive||board.id!==d.receipt.boardId||!d.marks.length)return ls;
        if(d.tiled)return ls.map(l=>{const r=d.marks.find(v=>v.id===l.id);return r?Object.assign({},l,{content:[r.mark]}):l;});
        if(d.multi)return ls.map(l=>{const r=d.marks.find(v=>v.id===l.id);return r?Object.assign({},l,{content:l.content.concat(r.marks)}):l;});
        if(d.linked)return ls.map(l=>{const r=d.marks.find(v=>v.id===l.id);return r?Links.apply(l,r):l;});
        return ls.map(l=>l.id===d.receipt.layerId?Object.assign({},l,{content:l.content.concat(d.marks)}):l);
    }
    function cancelTransform(){transformDraft=null;notice="";return true;}
    function applyTransform(){
        if(transformDraft?.linked)return applyLinkedMove();
        if(transformDraft?.multi)return applyMultiTransform();
        if(transformDraft?.tiled)return applyTiledTransform();
        const d=transformDraft,b=selectedBoard,l=selectedLayer(b);if(!transformActive||!d.marks.length){notice="NO VALID TRANSFORM PREVIEW";return false;}
        if(d.mode==="mesh"?JSON.stringify(d.nodes)===JSON.stringify(d.mesh.points):d.dx===0&&d.dy===0&&d.sx===100&&d.sy===100&&d.angle===0&&d.shear===0)return cancelTransform();
        const stats=inkStats(b);if(stats.strokes+2>maxDocumentStrokes||stats.runs+d.marks[0].runs.length+d.marks[1].runs.length>32768||stats.layers>=maxStrokeLayers&&!Cels.isCel(b,l.id)&&!l.content.some(v=>v.kind!=="image")){notice="TRANSFORM DOCUMENT LIMIT";return false;}
        const key=regionKey(b,l),h=selectionHistory(),next=Object.assign({},regionHistories);
        next[key]=Object.assign({},h,{current:d.selection,redo:[]});if(JSON.stringify(next).length>maxRegionHistoryBytes){notice="TRANSFORM SELECTION LIMIT";return false;}
        const entry={kind:"selection-transform",layerId:l.id,marks:copy(d.marks),beforeCount:l.content.length,beforeSelection:copy(activeRegion),afterSelection:copy(d.selection)};
        if(!editLayers(record=>{const t=record.layers.find(v=>v.id===l.id);if(!t||t.positionLocked||Folders.locked(record,t)||t.content.length!==entry.beforeCount)return false;t.content=t.content.concat(entry.marks);return JSON.stringify(record.layers).length<=780000;}))return false;
        regionHistories=next;transformDraft=null;pushArtworkHistory(b.id,entry);notice="TRANSFORM APPLIED // UNDO AVAILABLE";return true;
    }
    function replayTransform(entry,reverse){
        if(entry.multi)return replayMultiTransform(entry,reverse);
        if(entry.tiled)return replayTiledTransform(entry,reverse);
        const b=selectedBoard,l=layerList(b).find(v=>v.id===entry.layerId),key=regionKey(b,l),h=regionHistories[key];
        if(!l||!h||JSON.stringify(h.current)!==JSON.stringify(reverse?entry.afterSelection:entry.beforeSelection))return false;
        if(!editLayers(record=>{const t=record.layers.find(v=>v.id===entry.layerId);if(!t||t.positionLocked||Folders.locked(record,t))return false;
            if(reverse){if(t.content.length!==entry.beforeCount+2||JSON.stringify(t.content.slice(-2))!==JSON.stringify(entry.marks))return false;t.content=t.content.slice(0,-2);}
            else{if(t.content.length!==entry.beforeCount)return false;t.content=t.content.concat(copy(entry.marks));}return true;}))return false;
        const next=Object.assign({},regionHistories);next[key]=Object.assign({},h,{current:copy(reverse?entry.beforeSelection:entry.afterSelection)});regionHistories=next;if(selectedLayer(selectedBoard)?.id!==entry.layerId)selectLayer(entry.layerId);return true;
    }
    function blendSourceValid(r){
        const b=selectedBoard,l=selectedLayer(b);return !!r&&!!b&&!!l&&r.boardId===b.id&&r.layerId===l.id&&r.signature===regionSignature(b)&&r.selectionSignature===JSON.stringify(activeRegion)&&r.width===boardWidth(b)&&r.height===boardHeight(b)&&Folders.visible(b,l)&&!Folders.locked(b,l)&&!pendingStroke&&!pendingGradient&&!transformDraft;
    }
    function beginBlend(x,y,width,opacity){
        if(maskEditing){notice="RETURN TO ARTWORK BEFORE BLEND";return false;}
        const b=selectedBoard,l=selectedLayer(b);if(isGuideLayer(l)||FileObject.isLayer(l)||FillPaint.isLayer(l)){notice="SELECT EDITABLE ARTWORK // RASTERIZE FILE OBJECT TO PAINT";return false;}if(l?.protectAlpha){notice="PROTECT ALPHA // BLEND BRUSH REFUSED";return false;}if(coverageLayer(l)){notice="COVERAGE BLEND BRUSH NOT YET SUPPORTED";return false;}if(vectorLayer(l)){notice="PIXEL BLEND REQUIRES RASTER OR ARTWORK LAYER";return false;}if(!b||!l||!l.content.length||!Folders.visible(b,l)||Folders.locked(b,l)||pendingBlend||pendingStroke||pendingGradient||transformDraft||!Number.isInteger(width)||width<1||width>200||!Number.isInteger(opacity)||opacity<1||opacity>100){notice="BLEND REQUIRES VISIBLE UNLOCKED ARTWORK";return false;}
        const point=strokePoint(x,y,b);if(!point)return false;
        pendingBlend={boardId:b.id,layerId:l.id,signature:regionSignature(b),selectionSignature:JSON.stringify(activeRegion),width:boardWidth(b),height:boardHeight(b),radius:width/2,opacity:opacity,points:[point]};
        notice="BLEND ON RELEASE";return true;
    }
    function appendBlend(x,y){
        const r=pendingBlend,b=selectedBoard;if(!blendSourceValid(r))return false;const p=strokePoint(x,y,b),last=r.points[r.points.length-1];if(!p||Math.hypot(p[0]-last[0],p[1]-last[1])<.25)return false;
        if(r.points.length>=4096){notice="BLEND PATH LIMIT // NO PARTIAL EDIT";pendingBlend=null;return false;}
        pendingBlend=Object.assign({},r,{points:r.points.concat([p])});return true;
    }
    function finishBlend(){
        const r=pendingBlend;pendingBlend=null;if(!blendSourceValid(r)||r.points.length<2){notice="DRAG TO BLEND PIGMENT";return null;}
        let x0=r.width,y0=r.height,x1=0,y1=0;for(const p of r.points){x0=Math.min(x0,p[0]-r.radius);y0=Math.min(y0,p[1]-r.radius);x1=Math.max(x1,p[0]+r.radius);y1=Math.max(y1,p[1]+r.radius);}
        x0=Math.max(0,Math.floor(x0));y0=Math.max(0,Math.floor(y0));x1=Math.min(r.width,Math.ceil(x1));y1=Math.min(r.height,Math.ceil(y1));
        const tile={x:x0,y:y0,width:x1-x0,height:y1-y0};if(tile.width<1||tile.height<1||tile.width>512||tile.height>512){notice="BLEND STROKE TILE LIMIT // NO PARTIAL EDIT";return null;}return Object.assign({},r,{tile:tile});
    }
    function acceptBlendSample(r,rgba,w,h){
        if(!blendSourceValid(r)||w!==r.tile.width||h!==r.tile.height){notice="BLEND SOURCE CHANGED";return false;}
        const b=selectedBoard,l=selectedLayer(b),tile=r.tile,points=r.points.map(p=>[p[0]-tile.x,p[1]-tile.y]),result=Smudge.smudge(rgba,w,h,points,r.radius,r.opacity);
        if(!result.ok){notice=result.reason;return false;}if(!result.changedRuns.length){notice="NO PIGMENT CHANGE";return true;}
        let runs=result.changedRuns.map(q=>({x:q.x+tile.x,y:q.y+tile.y,w:q.w}));
        if(activeRegion){const clipped=Sparse.combine(r.width,r.height,runs,activeRegion.runs,"intersect");if(!clipped.ok)return false;runs=clipped.runs;}
        if(!runs.length){notice="NO PIGMENT CHANGE IN SELECTION";return true;}
        const local=runs.map(q=>({x:q.x-tile.x,y:q.y-tile.y,w:q.w})),crop=Selection.crop(result.rgba,w,h,local);if(!crop.ok){notice=crop.reason;return false;}
        const payload=crop.payload;payload.x+=tile.x;payload.y+=tile.y;
        const encoded=Selection.encodeRasterRuns(payload);if(!encoded.ok){notice=encoded.reason;return false;}
        const marks=[{kind:"raster-cut",width:r.width,height:r.height,runs:runs}];
        if(encoded.runs.length){const patch=rasterPatchRecord(payload);if(!patch)return false;marks.push(patch);}
        const stats=inkStats(b);if(stats.strokes+marks.length>maxDocumentStrokes||stats.runs+marks.reduce((n,m)=>n+m.runs.length,0)>32768||stats.layers>=maxStrokeLayers&&!Cels.isCel(b,l.id)&&!l.content.some(v=>v.kind!=="image")){notice="BLEND DOCUMENT LIMIT";return false;}
        const entry={kind:"raster-edit",layerId:l.id,marks:copy(marks),beforeCount:l.content.length};
        if(!editLayers(record=>{const t=record.layers.find(v=>v.id===l.id);if(!t||Folders.locked(record,t)||t.content.length!==entry.beforeCount)return false;t.content=t.content.concat(marks);return JSON.stringify(record.layers).length<=780000;}))return false;
        pushArtworkHistory(b.id,entry);notice="BLEND APPLIED // UNDO AVAILABLE";return true;
    }
    function replayRasterEdit(record,entry,reverse){
        const l=record.layers.find(v=>v.id===entry.layerId);if(!l||Folders.locked(record,l))return false;
        if(reverse){if(l.content.length!==entry.beforeCount+entry.marks.length||JSON.stringify(l.content.slice(entry.beforeCount))!==JSON.stringify(entry.marks))return false;l.content=l.content.slice(0,entry.beforeCount);if(entry.storageAfter){if(entry.storageBefore===null)delete l.storageType;else l.storageType=entry.storageBefore;}}
        else{if(l.content.length!==entry.beforeCount)return false;l.content=l.content.concat(copy(entry.marks));if(entry.storageAfter)l.storageType=entry.storageAfter;}return true;
    }
    // Delete acts on pigment, never on layer identity. The selection
    // is an exact sparse run mask, not a copy/cut (clipboard is untouched).
    function clearLayerPixels(){
        const b=selectedBoard,l=selectedLayer(b),r=activeRegion;
        if(!b||!l||!Folders.visible(b,l)||Folders.locked(b,l)||maskEditing||pendingStroke||pendingRaster||pendingLasso||pendingGradient||pendingBlend||pendingPrint||pendingPrintStack||transformDraft){notice="SELECT VISIBLE UNLOCKED ARTWORK AND FINISH ACTIVE EDIT";return false;}
        if(printMark(b)||isGuideLayer(l)||FillPaint.isLayer(l)||FileObject.isLayer(l)||Adjustment.isLayer(l)){notice="THIS LAYER HAS NO INDEPENDENT EDITABLE PIXELS";return false;}
        if(l.protectAlpha){notice="PROTECT ALPHA // DELETE PIXELS REFUSED";return false;}
        if(!l.content.length){notice="LAYER ALREADY EMPTY";return true;}
        if(r?.runs?.length){
            if(vectorLayer(l)){notice="PARTIAL PIXEL CLEAR REQUIRES RASTER OR ARTWORK LAYER";return false;}
            const ok=commitRegion(r.runs,{kind:"erase",opacity:100});
            if(ok&&!pendingRaster)notice="SELECTED PIXELS CLEARED // LAYER RETAINED";
            return ok;
        }
        // Whole-layer clear need not allocate a page or rasterize authored
        // content. Keep every original mark/asset receipt for exact Undo.
        const entry={kind:"layer-clear",layerId:l.id,from:copy(l.content),to:[]};
        if(!editLayers(record=>replayClearLayerPixels(record,entry,false),false,true))return false;
        pushArtworkHistory(b.id,entry);notice="LAYER PIXELS CLEARED // LAYER RETAINED";return true;
    }
    function replayClearLayerPixels(record,entry,reverse){
        const l=record.layers.find(v=>v.id===entry.layerId),expected=reverse?entry.to:entry.from,value=reverse?entry.from:entry.to;
        if(!l||Folders.locked(record,l)||l.protectAlpha||JSON.stringify(l.content)!==JSON.stringify(expected))return false;
        l.content=copy(value);return true;
    }
    function deleteOutsideSelection(){
        if(maskEditing){notice="RETURN TO ARTWORK BEFORE DELETE OUTSIDE";return false;}
        const b=selectedBoard,l=selectedLayer(b),r=activeRegion;if(l?.protectAlpha){notice="PROTECT ALPHA // DELETE OUTSIDE REFUSED";return false;}if(vectorLayer(l)){notice="PIXEL DELETE OUTSIDE REQUIRES RASTER OR ARTWORK LAYER";return false;}if(!b||!l||!r?.runs.length||!l.content.length||!Folders.visible(b,l)||Folders.locked(b,l)||pendingStroke||pendingGradient||transformDraft){notice="SELECT VISIBLE UNLOCKED ARTWORK FIRST";return false;}
        const stats=inkStats(b);if(stats.strokes>=maxDocumentStrokes||stats.runs+r.runs.length>32768||stats.layers>=maxStrokeLayers&&!Cels.isCel(b,l.id)&&!l.content.some(v=>v.kind!=="image")||!Sparse.validRuns(boardWidth(b),boardHeight(b),r.runs)){notice="DELETE OUTSIDE SELECTION LIMIT";return false;}
        const mark={kind:"raster-keep",width:boardWidth(b),height:boardHeight(b),runs:copy(r.runs)};
        if(!editLayers(record=>{const t=record.layers.find(v=>v.id===l.id);if(!t||Folders.locked(record,t))return false;t.content=t.content.concat([mark]);return JSON.stringify(record.layers).length<=780000;}))return false;
        pushArtworkHistory(b.id,{layerId:l.id,mark:copy(mark)});notice="OUTSIDE SELECTION DELETED // UNDO AVAILABLE";return true;
    }
    function pasteSelection(){
        if(maskEditing){notice="RETURN TO ARTWORK BEFORE PASTE";return false;}
        const b=selectedBoard,p=selectionClipboard;if(!b||!Selection.validPayload(p)||pendingStroke||pendingGradient){notice="NO LOCAL ARTWORK CLIPBOARD";return false;}
        const w=boardWidth(b),h=boardHeight(b);
        if(p.width>w||p.height>h){notice="PASTE PATCH DOES NOT FIT PAGE";return false;}
        const x=Math.min(p.x,w-p.width),y=Math.min(p.y,h-p.height),placed=Object.assign({},p,{x:x,y:y}),mark=rasterPatchRecord(placed);
        if(!mark)return false;
        const stats=inkStats(b),layers=layerList(b),serial=b.nextLayerId??2;if(layers.length>=128||serial>=1000000000||stats.strokes>=maxDocumentStrokes||stats.layers>=maxStrokeLayers||stats.runs+mark.runs.length>32768){notice="PASTE DOCUMENT LIMIT";return false;}
        const folder=b.selectedFolderId||(selectedLayer(b)?.folderId??"");if(Folders.folderLocked(b,folder)){notice="DESTINATION FOLDER LOCKED";return false;}
        const layer=newLayer(serial,[mark]);layer.storageType="raster";if(folder)layer.folderId=folder;
        const index=layerInsertIndex(b,layer),entry={kind:"layer-add",layer:copy(layer),index:index,selectedBefore:b.selectedLayerId??"layer-1",folderBefore:b.selectedFolderId??""};
        if(!editLayers(record=>{record.nextLayerId++;record.layers.splice(entry.index,0,layer);if(JSON.stringify(record.layers).length>780000){notice="PASTE DOCUMENT BYTE LIMIT";return false;}record.selectedLayerId=layer.id;record.selectedFolderId="";return true;}))return false;
        pushArtworkHistory(b.id,entry);notice="PASTED AS RASTER LAYER";return true;
    }
    function replayPastedLayer(record,entry,reverse){
        if(reverse){
            const i=record.layers.findIndex(l=>l.id===entry.layer.id&&!Folders.locked(record,l)&&JSON.stringify(l)===JSON.stringify(entry.layer));
            if(i<0)return false;record.layers.splice(i,1);
            record.selectedLayerId=record.layers.some(l=>l.id===entry.selectedBefore)?entry.selectedBefore:record.layers[Math.min(i,record.layers.length-1)]?.id??"";
            record.selectedFolderId=folders(record).some(f=>f.id===entry.folderBefore)?entry.folderBefore:"";return true;
        }
        if(record.layers.some(l=>l.id===entry.layer.id)||Folders.folderLocked(record,entry.layer.folderId??""))return false;
        record.layers.splice(Math.min(entry.index,record.layers.length),0,copy(entry.layer));
        if(entry.layer.clipBaseId&&Folders.resolvedClip(record,entry.layer)!==entry.layer.clipBaseId){notice="CLIPPING BASE CHANGED // REDO REFUSED";return false;}
        record.selectedLayerId=entry.layer.id;record.selectedFolderId="";return true;
    }
    function textHit(x,y,kind){
        const b=selectedBoard,l=selectedLayer(b);if(!b||!l||Folders.locked(b,l)||!Folders.visible(b,l))return null;
        return l.content.slice().reverse().find(m=>m.tool===kind&&TextPolicy.hit(m,x,y))??null;
    }
    function textRecord(id,x,y,recipe){
        const mark={kind:"text",id:id,tool:recipe.tool,x:x,y:y,width:recipe.width,height:recipe.height,text:recipe.text,size:recipe.size,align:recipe.align,ink:{hex:recipe.ink.hex.toLowerCase(),alpha:recipe.ink.alpha},fill:recipe.fill?{hex:recipe.fill.hex.toLowerCase(),alpha:recipe.fill.alpha}:null,opacity:recipe.opacity};if(recipe.typography)mark.typography=copy(recipe.typography);return mark;
    }
    function placeText(x,y,recipe){
        if(maskEditing){notice="RETURN TO ARTWORK BEFORE TEXT";return false;}
        if(isGuideLayer(selectedLayer(selectedBoard))||FileObject.isLayer(selectedLayer(selectedBoard))||FillPaint.isLayer(selectedLayer(selectedBoard))||rasterLayer(selectedLayer(selectedBoard))){notice="SELECT ARTWORK LAYER FOR EDITABLE TEXT";return false;}
        const b=selectedBoard,l=selectedLayer(b),stats=inkStats(b);
        if(!b||!l||Folders.locked(b,l)||!Folders.visible(b,l)||!TextPolicy.validRecipe(recipe)||pendingStroke||pendingGradient){notice="TEXT REQUIRES VISIBLE UNLOCKED LAYER AND VALID CONTENT";return false;}
        const p=strokePoint(x,y,b),serial=b.nextTextId??1;
        if(!p||serial>=1000000000||stats.strokes>=maxDocumentStrokes||stats.textChars+recipe.text.length>32768||stats.layers>=maxStrokeLayers&&!Cels.isCel(b,l.id)&&!l.content.some(v=>v.kind!=="image")){notice="TEXT DOCUMENT LIMIT";return false;}
        const mark=textRecord("text-"+serial,p[0],p[1],recipe);
        if(!editLayers(record=>{const target=record.layers.find(v=>v.id===l.id);if(!target||Folders.locked(record,target)||!Folders.visible(record,target))return false;target.content=target.content.concat([mark]);record.nextTextId=serial+1;return true;}))return false;
        const histories=copy(strokeHistories),history=histories[b.id]??{undo:[],redo:[]};
        history.undo=history.undo.concat([{layerId:l.id,mark:copy(mark),sequence:++editSequence}]).slice(-64);history.redo=[];histories[b.id]=history;strokeHistories=histories;clearRegionRedos(b.id);wandWitness=null;return true;
    }
    // Direct text creates one ordinary editable text record in its own
    // layer, under the existing stable layer/text identities and history.
    function editableTextHit(x,y,kind){
        const b=selectedBoard;if(!b)return null;
        for(const l of layerList(b).slice().reverse()){
            if(!Folders.visible(b,l)||Folders.locked(b,l))continue;
            const mark=l.content.slice().reverse().find(m=>m.tool===kind&&TextPolicy.hit(m,x,y));
            if(mark)return {layerId:l.id,mark:copy(mark)};
        }
        return null;
    }
    function placeTextLayer(boardId,destinationId,x,y,recipe){
        const b=selectedBoard,l=selectedLayer(b),stats=inkStats(b);
        if(!b||b.id!==boardId||l?.id!==destinationId||maskEditing||printMark(b)||!canCreateArtworkLayer()||!TextPolicy.validRecipe(recipe)||recipe.tool!=="text"){notice="TEXT LAYER DESTINATION UNAVAILABLE OR EMPTY";return false;}
        const p=strokePoint(x,y,b),serial=b.nextTextId??1,layerSerial=b.nextLayerId??2;
        if(!p||serial>=1000000000||stats.strokes>=maxDocumentStrokes||stats.textChars+recipe.text.length>32768||stats.layers>=maxStrokeLayers){notice="TEXT DOCUMENT LIMIT";return false;}
        const folder=b.selectedFolderId||(l?.folderId??""),mark=textRecord("text-"+serial,p[0],p[1],recipe);
        const layer=newLayer(layerSerial,[mark]);layer.name="Text "+serial;if(folder)layer.folderId=folder;
        const index=layerInsertIndex(b,layer),entry={kind:"layer-add",layer:copy(layer),index:index,selectedBefore:b.selectedLayerId??"layer-1",folderBefore:b.selectedFolderId??""};
        if(!editLayers(record=>{if(Folders.folderLocked(record,folder)||record.nextLayerId!==layerSerial||(record.nextTextId??1)!==serial)return false;record.nextTextId=serial+1;record.nextLayerId++;record.layers.splice(entry.index,0,layer);record.selectedLayerId=layer.id;record.selectedFolderId="";return true;}))return false;
        pushArtworkHistory(b.id,entry);notice="EDITABLE TEXT LAYER CREATED";return true;
    }
    function updateText(context,recipe){if(maskEditing){notice="RETURN TO ARTWORK BEFORE TEXT";return false;}
        const b=selectedBoard,l=selectedLayer(b);
        if(!b||!l||!context||context.boardId!==b.id||context.layerId!==l.id||Folders.locked(b,l)||!Folders.visible(b,l)||!TextPolicy.validRecipe(recipe)||pendingStroke||pendingGradient){notice="TEXT EDIT TARGET UNAVAILABLE";return false;}
        const index=l.content.findIndex(m=>m.kind==="text"&&m.id===context.id),old=l.content[index];
        if(index<0||JSON.stringify(old)!==JSON.stringify(context.expected)||old.tool!==recipe.tool){notice="TEXT EDIT SOURCE CHANGED";return false;}
        if(inkStats(b).textChars-old.text.length+recipe.text.length>32768){notice="TEXT DOCUMENT LIMIT";return false;}
        const mark=textRecord(old.id,old.x,old.y,recipe);if(JSON.stringify(mark)===JSON.stringify(textRecord(old.id,old.x,old.y,old)))return true;
        const entry={kind:"text-edit",layerId:l.id,index:index,old:copy(old),mark:copy(mark)};
        if(!editLayers(record=>replayTextEdit(record,entry,false)))return false;
        const histories=copy(strokeHistories),history=histories[b.id]??{undo:[],redo:[]};
        entry.sequence=++editSequence;history.undo=history.undo.concat([entry]).slice(-64);history.redo=[];histories[b.id]=history;strokeHistories=histories;clearRegionRedos(b.id);wandWitness=null;return true;
    }
    function replayTextEdit(record,entry,reverse){
        const l=record.layers.find(v=>v.id===entry.layerId);if(!l||Folders.locked(record,l))return false;
        const expected=reverse?entry.mark:entry.old,next=reverse?entry.old:entry.mark;
        if(JSON.stringify(l.content[entry.index])!==JSON.stringify(expected))return false;
        l.content[entry.index]=copy(next);return true;
    }
    function inkStats(board){
        let points=0,strokes=0,layers=0,runs=0,textChars=0;
        for(const layer of layerList(board).concat(folders(board))){let has=false;if(layer.mask?.region){runs+=layer.mask.region.runs.length;has=true;}for(const mark of (layer.content??[]).concat(layer.mask?.content??[]))if(mark.kind==="stroke"){points+=mark.points.length;runs+=mark.clip?.runs?.length??0;strokes++;has=true;}else if(mark.kind==="region-fill"){runs+=mark.runs.length;strokes++;has=true;}else if(mark.kind==="text"){textChars+=mark.text.length;strokes++;has=true;}else if(mark.kind==="raster-patch"||mark.kind==="raster-cut"||mark.kind==="raster-keep"){runs+=mark.runs.length;strokes++;has=true;}if(has&&!Cels.isCel(board,layer.id))layers++;}
        return {points:points,strokes:strokes,layers:layers,runs:runs,textChars:textChars};
    }
    function maskStatsAllowed(b){const v=inkStats(b);return v.points<=maxDocumentPoints&&v.strokes<=maxDocumentStrokes&&v.layers<=maxStrokeLayers&&v.runs<=32768;}
    function strokePoint(x,y,board){
        if(!Number.isFinite(x)||!Number.isFinite(y))return null;
        return [Math.round(Math.max(0,Math.min(boardWidth(board),x))*100)/100,Math.round(Math.max(0,Math.min(boardHeight(board),y))*100)/100];
    }
    function validStrokeWidth(tool,width){return Number.isFinite(width)&&width>=1&&(tool==="pixel"?Number.isInteger(width)&&width<=3:["line","figure"].includes(tool)?Number.isInteger(width)&&width<=200:Number.isInteger(width*2)&&width<=1000);}
    function beginStroke(x,y,color,width,opacity,tool="pencil",figure=null,stamp=null,erase=false,brush=null,straight=false,antialias=true,stabilizer=0,softEdge=null,printInk=null,pressure=null,defer=false){
        if((!defer&&(pendingRaster||tabletStrokePreviews.length))||pendingPrint||typeof antialias!=="boolean"||!Stabilizer.valid(stabilizer)||softEdge!==null&&typeof softEdge!=="boolean")return false;
        const b=selectedBoard,l=maskEditing?maskTarget(b):selectedLayer(b),printSource=printMark(b);
        if(b?.selectedFolderId&&!maskEditing){notice="SELECT AN ARTWORK LAYER OR EDIT FOLDER MASK";return false;}
        const printErase=!!printSource&&(erase||tool==="eraser");
        if(printSource&&(!printEditable(b)||!(printErase?printSource.cmyk.version>=2&&["pen","pencil","brush","line","eraser"].includes(tool):PrintDoc.inkValid(printInk)&&["pen","pencil","brush","line"].includes(tool)))){notice="PROFILED CMYK // PEN, PENCIL, BRUSH, LINE; ERASE REQUIRES ALPHA";return false;}
        if(printSource)color="#ffffff";
        if(l&&maskTargetLocked(b,l)){notice="LAYER OR FOLDER LOCKED";return false;}if(isGuideLayer(l)||(FileObject.isLayer(l)||FillPaint.isLayer(l)||Adjustment.isLayer(l))&&!maskEditing){notice="SELECT A PAINTABLE LAYER OR EDIT MASK";return false;}if((pendingStroke&&!defer)||!b||!l||!maskTargetVisible(b,l)||!/^#[0-9a-fA-F]{6}$/.test(color)||!validStrokeWidth(tool,width)||!Number.isInteger(opacity)||opacity<1||opacity>100)return false;
        if(defer&&(!rasterLayer(l)||maskEditing||deferredStroke||deferredStrokes.length>=8)){notice="TABLET CONTACT QUEUE FULL OR TARGET CHANGED";return false;}
        if(!["pen","pencil","brush","eraser","spray","line","figure","stamp","pixel"].includes(tool)||tool==="pixel"&&width>3)return false;
        if(!maskEditing&&vectorLayer(l)&&(tool==="pixel"||(erase||tool==="eraser")&&activeRegion)){notice="PIXEL BRUSH OR RASTER SELECTION MASK REQUIRES RASTER OR ARTWORK LAYER";return false;}
        if(!maskEditing&&l.protectAlpha&&(erase||tool==="eraser")){notice="PROTECT ALPHA // CAN NOT ERASE COVERAGE";return false;}
        if(!maskEditing&&coverageLayer(l)&&tool==="figure"){notice="COVERAGE FIGURE NOT YET SUPPORTED";return false;}
        if(tool==="figure"&&!validFigure(figure))return false;
        if(tool==="brush"&&brush!==null){if(!Brush.valid(brush)||brush.density===0){notice="BRUSH DENSITY ZERO // NO PIGMENT";return false;}if(Brush.legacy(brush))brush=null;}
        if(erase&&tool!=="eraser"&&!maskEditing&&!l.content.length&&!(tool==="figure"&&figure.fill&&figure.fillAlpha>0)){notice="NO PIGMENT ON SELECTED LAYER";return false;}
        if(tool==="stamp"){stamp=Object.assign({},stamp,{seed:newSkySeed(),inkAlpha:erase?255:stamp?.inkAlpha});if(!Stamp.valid(stamp))return false;}
        
        const stats=inkStats(b),point=tool==="pixel"?Pixel.snap(x,y,boardWidth(b),boardHeight(b)):strokePoint(x,y,b);
        const rgbaStroke=!maskEditing&&rgbaTileAdmissible(b,l);
        if(!point||!rgbaStroke&&(stats.points>=maxDocumentPoints||stats.strokes>=maxDocumentStrokes||stats.layers>=maxStrokeLayers&&!Cels.isCel(b,l.id)&&!(l.content??[]).concat(l.mask?.content??[]).some(v=>v.kind!=="image"))){notice="DRAWING LIMIT REACHED";return false;}
        const targetMask=maskEditing;if(targetMask&&figure?.fillRecipe){notice="USE SOLID FIGURE FILL WHILE EDITING A MASK";return false;}if(targetMask&&l.mask.content.length>=128){notice="MASK STROKE LIMIT";return false;}
        if(targetMask){color=tool==="eraser"||erase?"#000000":maskColor(color);if(figure){figure=copy(figure);if(erase)figure.strokeAlpha=255;figure.fillHex=maskColor(figure.fillHex);}erase=false;}
        const mark={kind:"stroke",tool:tool,color:color.toLowerCase(),width:width,opacity:opacity,points:[point]};if(!targetMask&&l.protectAlpha)mark.protectAlpha=true;if(tool==="figure")mark.figure=copy(figure);if(tool==="stamp")mark.stamp=copy(stamp);
        if(tool==="brush"&&brush)mark.brush=copy(brush);
        if(tool==="brush"&&softEdge===false&&l.storageType!=="coverage1"){if(!Brush.admit(mark.points,width)){notice="BRUSH DAB LIMIT";return false;}mark.softEdge=false;}
        if(stabilizer>0&&Stabilizer.supported(tool)&&straight!==true)mark.stabilizer=stabilizer;
        if(tool==="eraser"&&!targetMask&&rasterLayer(l))mark.gridEraser=true;
        if(softEdge===true&&["pen","pencil","eraser","pixel"].includes(tool)&&l.storageType!=="coverage1"){
            if(mark.gridEraser&&!Logical.admit(mark.points,width,"round")){notice="SOFT ERASER WORK LIMIT";return false;}
            mark.softEdge=true;
        }
        if(antialias===false&&["pen","pencil","brush","eraser","spray","stamp","line"].includes(tool)&&!mark.gridEraser&&l.storageType!=="coverage1"){
            if(!["spray","stamp"].includes(tool)&&!Logical.admit(mark.points,width,tool==="pen"?"square":"round")){notice="HARD STROKE WORK LIMIT";return false;}
            mark.antialias=false;
        }
        if(erase&&tool!=="eraser")mark.erase=true;
        if(pressure!==null){if(!Pressure.supported(tool)||l.storageType==="coverage1"||printSource||!Pressure.validSample(pressure)||!Pressure.admit(mark.points,width,[pressure])){notice="PRESSURE STROKE UNSUPPORTED OR LIMIT";return false;}mark.pressure=[pressure.slice()];}
        if((mark.erase||tool==="pixel"||tool==="eraser"||targetMask||rasterLayer(l)||!!printSource)&&activeRegion&&activeRegion.layerId===l.id){const runs=activeRegion.runs;if(!Sparse.validRuns(boardWidth(b),boardHeight(b),runs)||!rgbaStroke&&stats.runs+runs.length>32768){notice="INK SELECTION LIMIT";return false;}mark.clip={width:boardWidth(b),height:boardHeight(b),runs:copy(runs)};}
        const next={boardId:b.id,layerId:l.id,mark:mark,maskTarget:targetMask,straight:straight===true&&["pen","pencil","brush","eraser","spray","stamp","pixel"].includes(tool),remaining:rgbaStroke?maxStrokePoints:Math.min(maxStrokePoints,maxDocumentPoints-stats.points)};if(printSource){next.printTarget=true;next.printInk=printErase?null:copy(printInk);next.printBasis=copy(printSource);}if(defer){next.deferred=true;next.selectionSignature=JSON.stringify(activeRegion);deferredStroke=next;}else pendingStroke=next;notice="";return true;
    }
    function validFigure(v){return !!v&&["curve","polyline","continuous-curve","bezier","rectangle","ellipse","polygon","star"].includes(v.mode)&&Number.isInteger(v.sides)&&v.sides>=3&&v.sides<=64&&Number.isInteger(v.starPoints)&&v.starPoints>=3&&v.starPoints<=32&&Number.isInteger(v.inner)&&v.inner>=10&&v.inner<=95&&[v.bendA,v.bendB].every(z=>Number.isInteger(z)&&z>=-100&&z<=100)&&[v.strokeAlpha,v.fillAlpha].every(z=>Number.isInteger(z)&&z>=0&&z<=255)&&typeof v.fill==="boolean"&&/^#[0-9a-fA-F]{6}$/.test(v.fillHex)&&(!v.fill||["rectangle","ellipse","polygon","star"].includes(v.mode))&&(!("fillRecipe" in v)||["rectangle","ellipse","polygon","star"].includes(v.mode)&&FillPaint.valid(v.fillRecipe));}
    function appendStroke(x,y,pressure=null,defer=false){
        const waiting=defer&&!!deferredStroke,p=waiting?deferredStroke:pendingStroke,b=selectedBoard;if(!p||!b||p.boardId!==b.id||p.layerId!==(p.maskTarget?maskTarget(b):selectedLayer(b))?.id)return false;
        const point=p.mark.tool==="pixel"?Pixel.snap(x,y,boardWidth(b),boardHeight(b)):strokePoint(x,y,b);if(!point)return false;
        const old=p.mark.points[p.mark.points.length-1],samePoint=point[0]===old[0]&&point[1]===old[1];
        const prior=p.mark.pressure?.[p.mark.pressure.length-1]??null,force=prior?(Pressure.validSample(pressure)?pressure:prior):null;
        if(samePoint&&(!prior||force[0]===prior[0]&&force[1]===prior[1]))return true;
        const endpoints=p.straight||p.mark.tool==="line"||p.mark.tool==="figure"&&!["polyline","continuous-curve"].includes(p.mark.figure.mode);if(waiting&&tabletStrokePreviews.reduce((n,v)=>n+v.mark.points.length,0)>=4096){notice="TABLET CONTACT QUEUE LIMIT";return false;}if(p.mark.points.length>=p.remaining&&(!endpoints||p.mark.points.length<2)){notice="STROKE POINT LIMIT";return false;}
        const next=copy(p);if(endpoints){if(next.mark.points.length===1)next.mark.points.push(point);else next.mark.points[1]=point;}else if(next.mark.stabilizer&&!samePoint){const filtered=Stabilizer.advance(next.mark.points,point,next.mark.stabilizer,next.mark.width);if(!filtered)return false;next.mark.points=filtered;}else next.mark.points.push(point);if(prior){if(endpoints){if(next.mark.pressure.length===1)next.mark.pressure.push(force.slice());else next.mark.pressure[1]=force.slice();}else next.mark.pressure.push(force.slice());if(!Pressure.admit(next.mark.points,next.mark.width,next.mark.pressure)){notice="PRESSURE STROKE LIMIT // RELEASE AND START ANOTHER";return false;}}if(next.mark.tool==="stamp"&&!Stamp.admit(next.mark.points,next.mark.width,next.mark.stamp)){notice="STAMP COUNT LIMIT // RELEASE AND START ANOTHER STROKE";return false;}if((next.mark.brush||next.mark.softEdge===false)&&!Brush.admit(next.mark.points,next.mark.width)){notice="BRUSH DAB LIMIT // RELEASE AND START ANOTHER";return false;}if(next.mark.gridEraser&&!RasterEraser.admit(next.mark.points,next.mark.width)){notice="RASTER ERASER STROKE LIMIT // RELEASE AND START ANOTHER";return false;}if(next.mark.gridEraser&&next.mark.softEdge===true&&!Logical.admit(next.mark.points,next.mark.width,"round")){notice="SOFT ERASER WORK LIMIT // RELEASE AND START ANOTHER";return false;}if(next.mark.antialias===false&&!["spray","stamp"].includes(next.mark.tool)&&!Logical.admit(next.mark.points,next.mark.width,next.mark.tool==="pen"?"square":"round")){notice="HARD STROKE WORK LIMIT // RELEASE AND START ANOTHER";return false;}if(next.mark.tool==="pixel"&&Pixel.count(next.mark.points)>(next.mark.softEdge===true?Pixel.MAX_SOFT_CELLS:Pixel.MAX_CELLS)){notice="PIXEL STROKE LIMIT // RELEASE AND START ANOTHER";return false;}if(waiting)deferredStroke=next;else pendingStroke=next;return true;
    }
    function deferredTargetValid(p){const b=selectedBoard,l=selectedLayer(b);return !!p&&b?.id===p.boardId&&l?.id===p.layerId&&rasterLayer(l)&&!Folders.locked(b,l)&&Folders.visible(b,l)&&p.selectionSignature===JSON.stringify(activeRegion);}
    function finishDeferredStroke(cancelled){
        if(deferredStroke){const p=deferredStroke;if(!cancelled)deferredStrokes=deferredStrokes.concat([p]);deferredStroke=null;drainTabletStrokes();return true;}
        if(pendingStroke?.deferred&&!pendingRaster){if(cancelled){cancelStroke();return true;}return commitStroke();}return false;
    }
    function drainTabletStrokes(){
        if(pendingRaster||pendingStroke||pendingPrint)return false;
        const finished=deferredStrokes.length>0,p=finished?deferredStrokes[0]:deferredStroke;if(!p)return false;
        if(!deferredTargetValid(p)){deferredStrokes=[];deferredStroke=null;notice="QUEUED TABLET TARGET CHANGED // NO CHANGE";return false;}
        // Promote atomically, then remove the duplicated preview before next paint.
        pendingStroke=p;if(finished)deferredStrokes=deferredStrokes.slice(1);else deferredStroke=null;
        if(finished){const ok=commitStroke();if(!ok){pendingStroke=null;Qt.callLater(drainTabletStrokes);}return ok;}return true;
    }
    function cancelStroke(){const had=!!pendingStroke;pendingStroke=null;if(had&&timelapseState()==="recording"){const b=selectedBoard,next=copy(boards);recordTimelapseCheckpoint(next[b.id]);boards=next;}}
    function commitStroke(){
        const p=pendingStroke;if(pendingRaster||pendingPrint)return false;
        if(p?.printTarget){
            pendingStroke=null;const b=selectedBoard,l=selectedLayer(b);
            if(!b||p.boardId!==b.id||p.layerId!==l?.id||!printEditable(b)||JSON.stringify(p.printBasis)!==JSON.stringify(printMark(b))){notice="PRINT STROKE SOURCE CHANGED";return false;}
            const box=rasterMarkBounds(p.mark,b);
            if(!box||box.width>512||box.height>512){notice="CMYK STROKE LIMIT // 512 × 512 COVERAGE; SHORTER STROKE";return false;}
            pendingPrint={boardId:b.id,layerId:l.id,image:p.printBasis,bounds:box,mark:p.mark,ink:p.printInk,serial:++printSerial};
            notice="RASTERIZING CMYK BRUSH COVERAGE";printStrokeRequested(pendingPrint);return true;
        }
        if(p?.maskTarget){pendingStroke=null;const b=selectedBoard,l=maskTarget(b);if(!b||!l||p.boardId!==b.id||p.layerId!==l.id||!maskEditing||maskTargetLocked(b,l)||p.mark.tool==="figure"&&p.mark.points.length<2)return false;const next=copy(l.mask);next.content.push(copy(p.mark));return changeLayerMask(b,l,next);}
        if(p&&rasterLayer(selectedLayer(selectedBoard))&&selectedId===p.boardId&&selectedLayer(selectedBoard)?.id===p.layerId){if(p.mark.tool==="figure"&&p.mark.points.length<2){pendingStroke=null;return false;}return requestRasterMark(p.mark);}
        pendingStroke=null;
        if(!p||selectedId!==p.boardId||selectedLayer(selectedBoard)?.id!==p.layerId||p.mark.tool==="figure"&&p.mark.points.length<2)return false;
        if(!editLayers(b=>{const l=b.layers.find(v=>v.id===p.layerId);if(!l||!Folders.visible(b,l)||Folders.locked(b,l))return false;l.content=l.content.concat([p.mark]);return true;}))return false;
        const histories=copy(strokeHistories),history=histories[p.boardId]??{undo:[],redo:[]};
        history.undo=history.undo.concat([{layerId:p.layerId,mark:copy(p.mark),sequence:++editSequence}]).slice(-64);history.redo=[];histories[p.boardId]=history;strokeHistories=histories;clearRegionRedos(p.boardId);return true;
    }
    function undoStroke(){
        if(pendingStroke||pendingRaster||pendingPrint||pendingPrintStack)return false;const b=selectedBoard,history=strokeHistories[b?.id];if(!history?.undo.length)return false;
        const entry=history.undo[history.undo.length-1];
        if(entry.kind==="layer-delete"){if(!editLayers(record=>{if(record.layers.some(l=>l.id===entry.layer.id))return false;if(Folders.folderLocked(record,entry.layer.folderId??"")||entry.layer.folderId&&!folders(record).some(f=>f.id===entry.layer.folderId))return false;record.layers.splice(Math.min(entry.index,record.layers.length),0,copy(entry.layer));record.selectedLayerId=entry.layer.id;record.selectedFolderId="";return true;}))return false;}
        else if(entry.kind==="layer-clear"){if(!editLayers(record=>replayClearLayerPixels(record,entry,true),false,true))return false;}
        else if(entry.kind==="folder-delete"){if(!editLayers(record=>replayFolderDelete(record,entry,true)))return false;}
        else if(entry.kind==="folder-group"){if(!editLayers(record=>Folders.replayGroup(record,entry,true)))return false;const sets=Object.assign({},mergeSelections);sets[b.id]=copy(entry.setBefore);mergeSelections=sets;}
        else if(entry.kind==="folder-ungroup"){if(!editLayers(record=>Folders.replayUngroup(record,entry,true)))return false;const sets=Object.assign({},mergeSelections);sets[b.id]=copy(entry.setBefore);mergeSelections=sets;}
        else if(entry.kind==="layer-properties"){if(!editLayers(record=>replayLayerProperties(record,entry,true)))return false;}
        else if(entry.kind==="folder-properties"){if(!editLayers(record=>replayFolderProperties(record,entry,true)))return false;}
        else if(entry.kind==="folder-blend"){if(!editLayers(record=>replayFolderBlend(record,entry,true)))return false;}
        else if(entry.kind==="layer-duplicate"){if(!editLayers(record=>replayDuplicateLayer(record,entry,true)))return false;}
        else if(entry.kind==="folder-duplicate"){if(!editLayers(record=>replayFolderDuplicate(record,entry,true)))return false;const sets=Object.assign({},mergeSelections);sets[b.id]=copy(entry.setBefore);mergeSelections=sets;}
        else if(entry.kind==="layer-add"){if(!editLayers(record=>replayPastedLayer(record,entry,true)))return false;}
        else if(entry.kind==="layer-move"){if(!editLayers(record=>replayLayerMove(record,entry,true)))return false;}
        else if(entry.kind==="layer-clip"){if(!editLayers(record=>replayLayerClip(record,entry,true)))return false;}
        else if(entry.kind==="layer-mask"){if(!editLayers(record=>replayLayerMask(record,entry,true)))return false;}
        else if(entry.kind==="layer-solo"){if(!editLayers(record=>replaySolo(record,entry,true)))return false;}
        else if(entry.kind==="paper-color"){if(!editLayers(record=>replayPaper(record,entry,true)))return false;}
        else if(entry.kind==="layer-coverage-tint"){if(!editLayers(record=>replayCoverageTint(record,entry,true)))return false;}
        else if(entry.kind==="layer-reference"){if(!editLayers(record=>replayReferenceLayer(record,entry,true)))return false;}
        else if(entry.kind==="halftone-recipe"){if(!editLayers(record=>replayHalftoneRecipe(record,entry,true)))return false;}
        else if(entry.kind==="print-stack"){if(!editLayers(record=>replayPrintStack(record,entry,true),true))return false;}
        else if(entry.kind==="print-cmyk-edit"){if(!editLayers(record=>replayPrintEdit(record,entry,true),true))return false;}
        else if(entry.kind==="perspective-scene-add"){if(!editLayers(record=>replayPerspectiveScene(record,entry,true)))return false;}
        else if(entry.kind==="layer-perspective"){if(!editLayers(record=>replayPerspectiveLayer(record,entry,true)))return false;}
        else if(entry.kind==="layer-adjustment"){if(!editLayers(record=>replayAdjustment(record,entry,true)))return false;}
        else if(entry.kind==="layer-style"){if(!editLayers(record=>replayLayerStyle(record,entry,true)))return false;}
        else if(entry.kind==="protect-alpha"){if(!editLayers(record=>replayProtectAlpha(record,entry,true)))return false;}
        else if(entry.kind==="layer-link"){if(!editLayers(record=>replayLayerLinks(record,entry,true)))return false;}
        else if(entry.kind==="linked-move"){if(!editLayers(record=>replayLinkedMove(record,entry,true)))return false;}
        else if(entry.kind==="text-edit"){if(!editLayers(record=>replayTextEdit(record,entry,true)))return false;}
        else if(entry.kind==="selection-transform"){if(!replayTransform(entry,true))return false;}
        else if(entry.kind==="rgba-tile-edit"){if(!editLayers(record=>replayRgbaTileEdit(record,entry,true),false,true))return false;}
        else if(entry.kind==="raster-edit"){if(!editLayers(record=>replayRasterEdit(record,entry,true)))return false;}
        else if(entry.kind==="layer-merge"){if(!editLayers(record=>replayMerge(record,entry,true)))return false;const sets=Object.assign({},mergeSelections);sets[b.id]=copy(entry.setBefore);mergeSelections=sets;}
        else if(entry.kind==="layer-flatten"){if(!editLayers(record=>replayFlatten(record,entry,true)))return false;const sets=Object.assign({},mergeSelections);sets[b.id]=copy(entry.setBefore);mergeSelections=sets;}
        else if(entry.kind==="layer-guide"){if(!editLayers(record=>replayGuide(record,entry,true)))return false;}
        else if(entry.kind==="layer-file-object"){if(!editLayers(record=>replayFileObject(record,entry,true)))return false;}
        else if(!editLayers(record=>{const l=record.layers.find(v=>v.id===entry.layerId);if(!l||Folders.locked(record,l)||JSON.stringify(l.content[l.content.length-1])!==JSON.stringify(entry.mark))return false;l.content=l.content.slice(0,-1);return true;}))return false;
        const next=copy(strokeHistories),h=next[b.id];h.undo.pop();h.redo.push(Object.assign({},entry,{undoOrder:++editSequence}));strokeHistories=next;return true;
    }
    function redoStroke(){
        if(pendingStroke||pendingRaster||pendingPrint||pendingPrintStack)return false;const b=selectedBoard,history=strokeHistories[b?.id];if(!history?.redo.length)return false;
        const entry=history.redo[history.redo.length-1];
        if(entry.kind==="layer-delete"){if(!editLayers(record=>{const i=record.layers.findIndex(l=>l.id===entry.layer.id&&!Folders.locked(record,l)&&JSON.stringify(l)===JSON.stringify(entry.layer));if(i<0)return false;record.layers.splice(i,1);if(record.selectedLayerId===entry.layer.id)record.selectedLayerId=record.layers[Math.min(i,record.layers.length-1)]?.id??"";record.selectedFolderId="";return true;}))return false;}
        else if(entry.kind==="layer-clear"){if(!editLayers(record=>replayClearLayerPixels(record,entry,false),false,true))return false;}
        else if(entry.kind==="folder-delete"){if(!editLayers(record=>replayFolderDelete(record,entry,false)))return false;}
        else if(entry.kind==="folder-group"){if(!editLayers(record=>Folders.replayGroup(record,entry,false)))return false;clearLayerMerge();}
        else if(entry.kind==="folder-ungroup"){if(!editLayers(record=>Folders.replayUngroup(record,entry,false)))return false;clearLayerMerge();}
        else if(entry.kind==="layer-properties"){if(!editLayers(record=>replayLayerProperties(record,entry,false)))return false;}
        else if(entry.kind==="folder-properties"){if(!editLayers(record=>replayFolderProperties(record,entry,false)))return false;}
        else if(entry.kind==="folder-blend"){if(!editLayers(record=>replayFolderBlend(record,entry,false)))return false;}
        else if(entry.kind==="layer-duplicate"){if(!editLayers(record=>replayDuplicateLayer(record,entry,false)))return false;}
        else if(entry.kind==="folder-duplicate"){if(!editLayers(record=>replayFolderDuplicate(record,entry,false)))return false;clearLayerMerge();}
        else if(entry.kind==="layer-add"){if(!editLayers(record=>replayPastedLayer(record,entry,false)))return false;}
        else if(entry.kind==="layer-move"){if(!editLayers(record=>replayLayerMove(record,entry,false)))return false;}
        else if(entry.kind==="layer-clip"){if(!editLayers(record=>replayLayerClip(record,entry,false)))return false;}
        else if(entry.kind==="layer-mask"){if(!editLayers(record=>replayLayerMask(record,entry,false)))return false;}
        else if(entry.kind==="layer-solo"){if(!editLayers(record=>replaySolo(record,entry,false)))return false;}
        else if(entry.kind==="paper-color"){if(!editLayers(record=>replayPaper(record,entry,false)))return false;}
        else if(entry.kind==="layer-coverage-tint"){if(!editLayers(record=>replayCoverageTint(record,entry,false)))return false;}
        else if(entry.kind==="layer-reference"){if(!editLayers(record=>replayReferenceLayer(record,entry,false)))return false;}
        else if(entry.kind==="halftone-recipe"){if(!editLayers(record=>replayHalftoneRecipe(record,entry,false)))return false;}
        else if(entry.kind==="print-stack"){if(!editLayers(record=>replayPrintStack(record,entry,false),true))return false;}
        else if(entry.kind==="print-cmyk-edit"){if(!editLayers(record=>replayPrintEdit(record,entry,false),true))return false;}
        else if(entry.kind==="perspective-scene-add"){if(!editLayers(record=>replayPerspectiveScene(record,entry,false)))return false;}
        else if(entry.kind==="layer-perspective"){if(!editLayers(record=>replayPerspectiveLayer(record,entry,false)))return false;}
        else if(entry.kind==="layer-adjustment"){if(!editLayers(record=>replayAdjustment(record,entry,false)))return false;}
        else if(entry.kind==="layer-style"){if(!editLayers(record=>replayLayerStyle(record,entry,false)))return false;}
        else if(entry.kind==="protect-alpha"){if(!editLayers(record=>replayProtectAlpha(record,entry,false)))return false;}
        else if(entry.kind==="layer-link"){if(!editLayers(record=>replayLayerLinks(record,entry,false)))return false;}
        else if(entry.kind==="linked-move"){if(!editLayers(record=>replayLinkedMove(record,entry,false)))return false;}
        else if(entry.kind==="text-edit"){if(!editLayers(record=>replayTextEdit(record,entry,false)))return false;}
        else if(entry.kind==="selection-transform"){if(!replayTransform(entry,false))return false;}
        else if(entry.kind==="rgba-tile-edit"){if(!editLayers(record=>replayRgbaTileEdit(record,entry,false),false,true))return false;}
        else if(entry.kind==="raster-edit"){if(!editLayers(record=>replayRasterEdit(record,entry,false)))return false;}
        else if(entry.kind==="layer-merge"){if(!editLayers(record=>replayMerge(record,entry,false)))return false;clearLayerMerge();}
        else if(entry.kind==="layer-flatten"){if(!editLayers(record=>replayFlatten(record,entry,false)))return false;clearLayerMerge();}
        else if(entry.kind==="layer-guide"){if(!editLayers(record=>replayGuide(record,entry,false)))return false;}
        else if(entry.kind==="layer-file-object"){if(!editLayers(record=>replayFileObject(record,entry,false)))return false;}
        else if(!editLayers(record=>{const l=record.layers.find(v=>v.id===entry.layerId);if(!l||Folders.locked(record,l))return false;l.content=l.content.concat([entry.mark]);return true;}))return false;
        const next=copy(strokeHistories),h=next[b.id];h.redo.pop();h.undo.push(entry);strokeHistories=next;return true;
    }
    function copy(value){return JSON.parse(JSON.stringify(value));}
    function board(id){return boards[id]??null;}
    function boardWidth(b){return b?.width??b?.size??0;}
    function boardHeight(b){return b?.height??b?.size??0;}
    // Paper is a page backing, not brushable artwork or a compositing layer.
    // Its hidden swatch is retained independently of the rendered paper color.
    function paperEditable(b=selectedBoard){return !!b&&!printMark(b)&&!pendingStroke&&!pendingRaster&&!pendingPrint&&!pendingPrintStack&&!pendingLasso&&!pendingGradient&&!pendingBlend&&!transformDraft&&!maskEditing;}
    function paperState(b){return {metadata:copy(b?.metadata??null),size:b?.size??null,width:b?.width??null,height:b?.height??null};}
    function replayPaper(record,entry,reverse){
        const from=reverse?entry.after:entry.before,to=reverse?entry.before:entry.after;
        if(JSON.stringify(paperState(record))!==JSON.stringify(from)||printMark(record))return false;
        for(const key of ["metadata","size","width","height"]){if(to[key]===null)delete record[key];else record[key]=copy(to[key]);}return true;
    }
    function setPaperColor(value,expected=null,boardId=null){
        const b=selectedBoard;if(!paperEditable(b)||boardId!==null&&boardId!==b.id||value!==null&&(typeof value!=="string"||!/^#[0-9a-fA-F]{6}$/.test(value)))return false;
        if(value!==null)value=value.toLowerCase();
        const before=paperState(b);if(expected!==null&&JSON.stringify(expected)!==JSON.stringify(before)){notice="PAPER SOURCE CHANGED // NO CHANGE";return false;}
        if((before.metadata?.paperColor??null)===value)return true;
        const metadata=copy(before.metadata??{dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:null});
        metadata.paperColor=value===null?null:value.toLowerCase();metadata.paperColorMemory=value===null?before.metadata?.paperColor??before.metadata?.paperColorMemory??"#ffffff":metadata.paperColor;
        const entry={kind:"paper-color",before:before,after:{metadata:metadata,size:null,width:boardWidth(b),height:boardHeight(b)}};
        if(!editLayers(record=>replayPaper(record,entry,false)))return false;pushArtworkHistory(b.id,entry);notice="PAPER UPDATED // UNDO AVAILABLE";return true;
    }
    function togglePaper(){const b=selectedBoard,m=b?.metadata;return setPaperColor(m?.paperColor?null:m?.paperColorMemory??"#ffffff");}
    function validMetadata(m){return !!m&&Number.isInteger(m.dpi)&&m.dpi>=1&&m.dpi<=2400&&["RGB","CMYK","Grayscale"].includes(m.colorExpression)&&["px","in","cm"].includes(m.unit)&&Number.isInteger(m.project)&&m.project>=1&&m.project<=6&&(m.paperColor===null||typeof m.paperColor==="string"&&/^#[0-9a-fA-F]{6}$/.test(m.paperColor))&&(m.paperColorMemory===undefined||typeof m.paperColorMemory==="string"&&/^#[0-9a-fA-F]{6}$/.test(m.paperColorMemory));}
    function validProofTone(t){return !!t&&typeof t==="object"&&!Array.isArray(t)&&Object.keys(t).length>0&&Object.keys(t).every(k=>["C","M","Y","K"].includes(k)&&["levels","curves"].includes(t[k]?.kind)&&Adjustment.valid(t[k]));}
    function validProofProfile(q){return !!q&&Object.keys(q).filter(k=>k!=="tone").sort().join(",")==="digest,intent,name,space,version"&&(!("tone" in q)||q.space==="CMYK"&&validProofTone(q.tone))&&q.version===1&&typeof q.digest==="string"&&/^[0-9a-f]{64}$/.test(q.digest)&&typeof q.name==="string"&&q.name.length>0&&q.name.length<=96&&!/[\u0000-\u001f\u007f-\u009f\u2028\u2029]/.test(q.name)&&["RGB","CMYK"].includes(q.space)&&["perceptual","saturation","relative","absolute"].includes(q.intent);}
    function validWorkingProfile(q){return !!q&&Object.keys(q).sort().join(",")==="digest,name,space,version"&&q.version===1&&q.space==="RGB"&&typeof q.digest==="string"&&/^[0-9a-f]{64}$/.test(q.digest)&&typeof q.name==="string"&&q.name.length>0&&q.name.length<=96&&!/[\u0000-\u001f\u007f-\u009f\u2028\u2029]/.test(q.name);}
    function setWorkingProfile(id,expected,profile,source){
        const b=board(id);if(!b||selectedId!==id||printMark(b)||b.metadata&&b.metadata.colorExpression!=="RGB"||!paperEditable(b)||
            JSON.stringify(b.workingProfile??null)!==JSON.stringify(expected??null)||
            profile!==null&&(!validWorkingProfile(profile)||typeof source!=="string"||!source.startsWith("file:")))return false;
        const next=copy(boards),updated=next[id];
        if(profile===null)delete updated.workingProfile;
        else{updated.workingProfile=copy(profile);updated.assetSources=Object.assign({},updated.assetSources??{},{[profile.digest]:source});}
        boards=next;notice="WORKING RGB ASSIGNED // NUMERICAL INK UNCHANGED";return true;
    }
    function setProofProfile(id,expected,profile,source){
        const b=board(id);if(!b||selectedId!==id||printMark(b)||pendingStroke||pendingRaster||pendingPrint||pendingPrintStack||pendingGradient||transformDraft||
            JSON.stringify(b.proofProfile??null)!==JSON.stringify(expected??null)||
            profile!==null&&(!validProofProfile(profile)||typeof source!=="string"||!source.startsWith("file:")))return false;
        const next=copy(boards),updated=next[id];
        if(b.metadata?.colorExpression==="CMYK")return false;
        if(profile===null)delete updated.proofProfile;
        else{updated.proofProfile=copy(profile);updated.assetSources=Object.assign({},updated.assetSources??{},{[profile.digest]:source});}
        boards=next;notice=profile===null?"SAVED PROOF REMOVED":"PROFILE SAVED ON CANVAS // ARTWORK UNCHANGED";return true;
    }
    function label(id){const b=board(id);return b?.name??("Canvas "+(b?.defaultCanvasNumber??id.slice(7)));}
    function unusedCanvasNumber(start){
        const used=new Set(boardIds.map(id=>label(id).toLowerCase()));
        let n=Math.max(1,Math.floor(start)||1);
        while(used.has(("Canvas "+n).toLowerCase()))n++;
        return n;
    }
    function resetCanvasNumber(){
        nextCanvasNumber=unusedCanvasNumber(1);
        notice="NEXT DEFAULT NAME // "+nextCanvasLabel;
        return true;
    }
    function assignCanvasName(record,name){
        if(typeof name==="string"&&name.trim())record.name=name.trim();
        else{
            const number=unusedCanvasNumber(nextCanvasNumber);
            record.defaultCanvasNumber=number;
            nextCanvasNumber=number+1;
        }
    }
    function validName(value){return typeof value==="string"&&value.trim().length>0&&value.trim().length<=48&&!/[\u0000-\u001f\u007f-\u009f\u2028\u2029]/.test(value);}
    function rename(id,value){if(!board(id)||!validName(value)){notice="INVALID ARTBOARD NAME";return false;}const next=copy(boards);next[id].name=value.trim();boards=next;notice="";return true;}
    function validSize(value){return Number.isInteger(value)&&value>=8&&value<=maxWorld;}
    function validExtent(value){return Number.isInteger(value)&&value>=64&&value<=maxWorld;}
    function cameraKey(id){return id||"__empty";}
    function cameraSnapshot(){
        const value={zoom:zoom,x:cameraX,y:cameraY};
        if(cameraRotation!==0)value.rotation=cameraRotation;
        if(cameraMirrorY)value.mirrorY=true;
        if(cameraMirrorX)value.mirrorX=true;
        return value;
    }
    function saveCamera(id){
        if(!cameraReady)return;
        const next=copy(cameras);next[cameraKey(id)]=cameraSnapshot();cameras=next;
    }
    function select(id){
        if(id!==selectedId){leaveLayerMask();cancelPrintStroke();}
        if(id!==""&&(!board(id)||closedIds.includes(id)))return false;
        if(id===selectedId)return true;
        cancelStroke();switchingCamera=true;saveCamera(selectedId);
        selectedId=id;
        const camera=cameras[cameraKey(id)];
        zoom=camera?.zoom??1;cameraX=camera?.x??0;cameraY=camera?.y??0;cameraRotation=camera?.rotation??0;cameraMirrorY=camera?.mirrorY===true;cameraMirrorX=camera?.mirrorX===true;cameraReady=!!camera;
        cameraRevision++;switchingCamera=false;return true;
    }
    function closeTab(id){
        if(!openBoardIds.includes(id))return false;
        const open=openBoardIds,index=open.indexOf(id);
        if(selectedId===id)select(open[index+1]??open[index-1]??"");
        closedIds=closedIds.concat([id]);notice="ARTBOARD CLOSED // REOPEN AVAILABLE";return true;
    }
    function reopenTab(id){
        if(!board(id)||!closedIds.includes(id))return false;
        closedIds=closedIds.filter(v=>v!==id);select(id);notice="";return true;
    }
    function exportSnapshot(id){
        const b=board(id);if(!b||timelapsePending(b))return null;
        const cam=id===selectedId?cameraSnapshot():cameras[cameraKey(id)]??{x:0,y:0,zoom:1};
        const body={version:b.metadata?2:1,name:label(id),x:b.x,y:b.y,worldWidth:documentWidth,worldHeight:documentHeight,camera:{x:cam.x,y:cam.y,zoom:cam.zoom},content:[]};
        if(cam.rotation)body.camera.rotation=cam.rotation;
        if(cam.mirrorY)body.camera.mirrorY=true;
        if(cam.mirrorX)body.camera.mirrorX=true;
        body.layers=copy(layerList(b));body.selectedLayerId=b.selectedLayerId??"layer-1";body.nextLayerId=b.nextLayerId??2;if(b.layerFolders){body.layerFolders=copy(b.layerFolders);body.nextLayerFolderId=b.nextLayerFolderId??1;body.selectedFolderId=b.selectedFolderId??"";}if(b.layerTags){body.layerTags=copy(b.layerTags);body.nextLayerTagId=b.nextLayerTagId??1;}
        if(b.classicPerspectiveTargetId!==undefined)body.classicPerspectiveTargetId=b.classicPerspectiveTargetId;
        if(Number.isInteger(b.skySeed))body.skySeed=b.skySeed;
        if(b.skyGuide)body.skyGuide=copy(b.skyGuide);
        if(b.skyIss===true)body.skyIss=true;
        if(Number.isInteger(b.guideOpacity))body.guideOpacity=b.guideOpacity;
        if(Number.isInteger(b.nextTextId))body.nextTextId=b.nextTextId;
        if(Number.isInteger(b.nextLinkGroupId))body.nextLinkGroupId=b.nextLinkGroupId;
        if(b.timelapse&&(b.timelapse.version!==2||b.timelapse.sessionId))body.timelapse=copy(b.timelapse);
        if(b.printComposite)body.printComposite=copy(b.printComposite);
        if(b.animation)body.animation=copy(b.animation);
        if(b.proofProfile)body.proofProfile=copy(b.proofProfile);
        if(b.workingProfile)body.workingProfile=copy(b.workingProfile);
        if(b.soloVisibility)body.soloVisibility=copy(b.soloVisibility);
        if(b.metadata){body.width=boardWidth(b);body.height=boardHeight(b);body.metadata=copy(b.metadata);}else body.size=b.size;
        return body;
    }
    function acceptArchived(id,ref){
        if(!board(id)||!ref||typeof ref.id!=="string")return false;
        const next=copy(boards);next[id].archiveRef=copy(ref);boards=next;return true;
    }
    function openArchived(entry,assetSources={}){
        if(!entry?.ref||!entry?.document)return false;
        const b=entry.document;
        if(b.workingProfile&&(!validWorkingProfile(b.workingProfile)||b.metadata&&b.metadata.colorExpression!=="RGB"||assetSources[b.workingProfile.digest]!==undefined&&(typeof assetSources[b.workingProfile.digest]!=="string"||!assetSources[b.workingProfile.digest].startsWith("file:"))))return false;
        if(b.proofProfile&&(!validProofProfile(b.proofProfile)||b.metadata?.colorExpression==="CMYK"||assetSources[b.proofProfile.digest]!==undefined&&(typeof assetSources[b.proofProfile.digest]!=="string"||!assetSources[b.proofProfile.digest].startsWith("file:"))))return false;
        if(b.classicPerspectiveTargetId!==undefined&&(typeof b.classicPerspectiveTargetId!=="string"||b.classicPerspectiveTargetId!==""&&!classicPerspectiveTargetChoices(b).some(l=>l.id===b.classicPerspectiveTargetId)))return false;
        if(!folders(b).every(f=>maskRecordValid(f.mask))||!soloValid(b)||!Cels.validBoard(b)||!RgbaTile.boardValid(b)||!PrintDoc.valid(b)||!vectorLayersValid(b.layers)||b.layers&&(!Links.validBoard(b.layers,b.nextLinkGroupId)||!PerspectiveLayer.validBoard(b.layers)||!RulerFrame.validBoard(b.layers)||!FileObject.validBoard(b.layers)||!b.layers.every(l=>FillPaint.validLayer(l))||!b.layers.every(l=>Style.validLayer(l)&&Adjustment.validLayer(l)&&maskRecordValid(l.mask)&&(!("positionLocked" in l)||typeof l.positionLocked==="boolean"&&positionLockEligible(b,l))&&(!("draftLayer" in l)||typeof l.draftLayer==="boolean"))))return false;
        const existing=boardIds.find(id=>board(id)?.archiveRef?.id===entry.ref.id);
        if(existing){if(closedIds.includes(existing))reopenTab(existing);else select(existing);notice="ALREADY OPEN // LOCAL EDITS RETAINED";return true;}
        const width=boardWidth(b),height=boardHeight(b);
        if(boardIds.length>=maxBoards||!validSize(width)||!validSize(height)||!validExtent(b.worldWidth)||!validExtent(b.worldHeight)||!validName(b.name)||b.version===2&&!validMetadata(b.metadata))return false;
        if(!growFor(b.x,b.y,width,height))return false;
        documentWidth=Math.max(documentWidth,b.worldWidth);documentHeight=Math.max(documentHeight,b.worldHeight);
        const id="square-"+nextId++,next=copy(boards);
        next[id]={id:id,x:b.x,y:b.y,name:b.name,archiveRef:copy(entry.ref)};
        if(b.classicPerspectiveTargetId!==undefined)next[id].classicPerspectiveTargetId=b.classicPerspectiveTargetId;
        if(Number.isInteger(b.skySeed))next[id].skySeed=b.skySeed;
        if(b.skyGuide)next[id].skyGuide=copy(b.skyGuide);
        if(b.skyIss===true)next[id].skyIss=true;
        if(Number.isInteger(b.guideOpacity))next[id].guideOpacity=b.guideOpacity;
        if(Number.isInteger(b.nextTextId))next[id].nextTextId=b.nextTextId;
        if(Number.isInteger(b.nextLinkGroupId))next[id].nextLinkGroupId=b.nextLinkGroupId;
        if(b.timelapse)next[id].timelapse=copy(b.timelapse);
        if(b.printComposite)next[id].printComposite=copy(b.printComposite);
        if(b.animation)next[id].animation=copy(b.animation);
        if(b.proofProfile)next[id].proofProfile=copy(b.proofProfile);
        if(b.workingProfile)next[id].workingProfile=copy(b.workingProfile);
        if(b.soloVisibility)next[id].soloVisibility=copy(b.soloVisibility);
        if(b.version===2)Object.assign(next[id],{width:width,height:height,metadata:copy(b.metadata)});else next[id].size=b.size;
        next[id].layers=copy(b.layers??[newLayer(1,b.content??[])]);
        next[id].selectedLayerId=b.selectedLayerId??"layer-1";next[id].nextLayerId=b.nextLayerId??2;if(b.layerFolders){next[id].layerFolders=copy(b.layerFolders);next[id].nextLayerFolderId=b.nextLayerFolderId??1;next[id].selectedFolderId=b.selectedFolderId??"";}if(b.layerTags){next[id].layerTags=copy(b.layerTags);next[id].nextLayerTagId=b.nextLayerTagId??1;}
        if(Object.keys(assetSources).length)next[id].assetSources=copy(assetSources);
        const nextCameras=copy(cameras);nextCameras[cameraKey(id)]=copy(b.camera);cameras=nextCameras;
        boards=next;boardIds=boardIds.concat([id]);select(id);notice=b.workingProfile&&!assetSources[b.workingProfile.digest]?"OPENED RAW CANVAS // WORKING ICC UNAVAILABLE":b.proofProfile&&!assetSources[b.proofProfile.digest]?"OPENED CANVAS // SAVED ICC PROOF UNAVAILABLE":"OPENED LOCAL CANVAS";return true;
    }
    function setDocumentExtent(axis,value){
        if(!["width","height"].includes(axis)||!validExtent(value)){notice="INVALID DOCUMENT EXTENT";return false;}
        if(boardIds.some(id=>{const b=board(id);return (axis==="width"?b.x+boardWidth(b):b.y+boardHeight(b))>value;})){
            notice="EXTENT WOULD CLIP AN ARTBOARD";return false;
        }
        if(axis==="width")documentWidth=value;else documentHeight=value;notice="";return true;
    }
    function growFor(x,y,width,height=width){
        if(x<0||y<0||x+width>maxWorld||y+height>maxWorld)return false;
        documentWidth=Math.max(documentWidth,x+width);documentHeight=Math.max(documentHeight,y+height);return true;
    }
    function spawn(cx,cy,size,name){
        if(name!==undefined&&name!==null&&String(name).trim()!==""&&!validName(name)){notice="INVALID ARTBOARD NAME";return false;}
        if(boardIds.length>=maxBoards||!validSize(size)||!Number.isFinite(cx)||!Number.isFinite(cy)){notice="ARTBOARD CREATE REFUSED";return false;}
        const x=Math.min(maxWorld-size,Math.max(0,Math.round(cx-size/2))),y=Math.min(maxWorld-size,Math.max(0,Math.round(cy-size/2)));
        if(!growFor(x,y,size))return false;
        const id="square-"+nextId++,next=copy(boards);next[id]={id:id,x:x,y:y,size:size,skySeed:newSkySeed(),layers:[newLayer(1)],selectedLayerId:"layer-1",nextLayerId:2};assignCanvasName(next[id],name);
        boards=next;boardIds=boardIds.concat([id]);select(id);notice="";return true;
    }
    function spawnCanvas(cx,cy,width,height,metadata,name,skyGuide=null,guideOpacity=null,recordTimelapse=false,skySeed=null,animationCels=0,working=null){
        if(working&&(!validWorkingProfile(working.profile)||metadata?.colorExpression!=="RGB"||typeof working.source!=="string"||!working.source.startsWith("file:"))){notice="INVALID WORKING RGB ICC";return false;}
        if(animationCels!==0&&(!Cels.validCount(animationCels)||metadata?.colorExpression==="CMYK")){
            notice="ANIMATION CEL COUNT OR COLOR MODEL INVALID";return false;
        }
        if(guideOpacity!==null&&(!Number.isInteger(guideOpacity)||guideOpacity<0||guideOpacity>100)||typeof recordTimelapse!=="boolean"||skySeed!==null&&(!Number.isInteger(skySeed)||skySeed<1||skySeed>2147483647)){notice="INVALID CANVAS SETTINGS";return false;}
        if(skyGuide&&!validSkyGuide(skyGuide)){notice="INVALID SKY GUIDE";return false;}
        if(boardIds.length>=maxBoards||!validSize(width)||!validSize(height)||!validMetadata(metadata)||!Number.isFinite(cx)||!Number.isFinite(cy)||name&&name.trim()&&!validName(name)){notice="INVALID CANVAS";return false;}
        const x=Math.min(maxWorld-width,Math.max(0,Math.round(cx-width/2))),y=Math.min(maxWorld-height,Math.max(0,Math.round(cy-height/2)));
        if(!growFor(x,y,width,height))return false;
        const id="square-"+nextId++,next=copy(boards);next[id]={id:id,x:x,y:y,width:width,height:height,metadata:copy(metadata),skySeed:skySeed??newSkySeed(),layers:[newLayer(1)],selectedLayerId:"layer-1",nextLayerId:2};
        if(working){next[id].workingProfile=copy(working.profile);next[id].assetSources={[working.profile.digest]:working.source};}
        if(animationCels){
            const a=Cels.initial(animationCels);next[id].animation=a;
            next[id].layers=a.celIds.map((celId,i)=>Object.assign(newLayer(i+1),{name:"Cel "+(i+1),visible:i===0}));
            next[id].selectedLayerId=a.activeCelId;next[id].nextLayerId=animationCels+1;
        }
        if(skyGuide)next[id].skyGuide=copy(skyGuide);
        if(guideOpacity!==null)next[id].guideOpacity=guideOpacity;
        if(recordTimelapse){next[id].timelapse=newTimelapse();recordTimelapseCheckpoint(next[id]);}
        assignCanvasName(next[id],name);boards=next;boardIds=boardIds.concat([id]);select(id);notice="";return true;
    }
    function createPrintCanvas(record,source,cx,cy,metadata,name){
        if(!PrintDoc.proofSources(record,source)||metadata?.colorExpression!=="CMYK"||metadata?.dpi!==record.cmyk.dpi||metadata?.paperColor!==null)return false;
        if(!spawnCanvas(cx,cy,record.width,record.height,metadata,name))return false;
        const id=selectedId,next=copy(boards);next[id].layers=[newLayer(1,[record])];delete next[id].classicPerspectiveTargetId;next[id].layers[0].name="CMYK separations";next[id].assetSources=record.cmyk.version===3?copy(source):({[record.sha256]:source});boards=next;notice=record.cmyk.version===3?"ICC CMYK // TILED NORMAL LAYERS":record.cmyk.version===2?"ICC PRINT CANVAS // STRAIGHT CMYK + ALPHA":"ICC PRINT CANVAS // OPAQUE SEPARATIONS";return true;
    }
    function printStackSnapshot(b){return {layers:copy(b.layers),selectedLayerId:b.selectedLayerId,nextLayerId:b.nextLayerId,composite:copy(b.printComposite??null),assetSources:copy(b.assetSources??{})};}
    function printStackSignature(b){return JSON.stringify([PrintDoc.rows(b),b?.printComposite??null]);}
    function requestPrintStack(action,id,value,stroke=null){
        const b=selectedBoard,l=b?.layers?.find(v=>v.id===id);
        if(!printMark(b)||pendingPrintStack||pendingStroke||pendingRaster||pendingGradient||pendingBlend||transformDraft||pendingPrint&&!stroke)return false;
        if(action!=="add"&&(!l||Folders.locked(b,l)))return false;
        if(action==="opacity"&&l.opacity===value||action==="visible"&&l.visible===value)return true;
        if(action==="add"&&!canCreateArtworkLayer())return false;
        const q={boardId:b.id,id:id,action:action,value:copy(value),rows:copy(PrintDoc.rows(b)),previous:copy(b.printComposite??null),signature:printStackSignature(b),selectedId:b.selectedLayerId,serial:++printSerial,strokeSerial:stroke?.serial??0};
        if(stroke&&!printStrokeValid(stroke))return false;
        pendingPrintStack=q;notice="COMPOSING CMYK LAYERS";printStackRequested(q);return true;
    }
    function cancelPrintStack(serial,reason="PRINT STACK CANCELLED // NO EDIT"){if(pendingPrintStack?.serial!==serial)return false;const stroke=pendingPrintStack.strokeSerial;pendingPrintStack=null;if(stroke&&pendingPrint?.serial===stroke)cancelPrintStroke();printStackResolved(serial,false,reason);return true;}
    function finishPrintStack(serial,result){
        const q=pendingPrintStack,b=selectedBoard;
        if(!q||q.serial!==serial)return false;
        if(!b||b.id!==q.boardId||q.signature!==printStackSignature(b)||q.selectedId!==b.selectedLayerId||q.strokeSerial&&(!pendingPrint||pendingPrint.serial!==q.strokeSerial)){notice="PRINT STACK SOURCE CHANGED";cancelPrintStack(serial,notice);return false;}
        const from=printStackSnapshot(b),target=copy(b),rows=result?.layers;
        if(!Array.isArray(rows)||!PrintDoc.receipt(result.composite)||!result.assetSources){notice="PRINT STACK INVALID RECEIPT";cancelPrintStack(serial,notice);return false;}
        const ids=q.action==="add"?q.rows.map(l=>l.id).concat([q.id]):q.rows.filter(l=>q.action!=="delete"||l.id!==q.id).map(l=>l.id);
        if(JSON.stringify(ids)!==JSON.stringify(rows.map(l=>l.id))||rows.some(l=>{const prior=q.rows.find(v=>v.id===l.id);if(!prior)return l.id!==q.id||l.image?.cmyk?.version!==(q.rows[0].image.cmyk.version===3?3:2)||!l.visible||l.opacity!==100;const target=l.id===q.id,mutation=target&&["patch","stroke"].includes(q.action);return !PrintDoc.sameProfile(prior.image,l.image)||l.visible!==(target&&q.action==="visible"?q.value:prior.visible)||l.opacity!==(target&&q.action==="opacity"?q.value:prior.opacity)||!mutation&&prior.image.cmyk.sourceSha256!==l.image.cmyk.sourceSha256;})){notice="PRINT STACK RESULT SCOPE CHANGED";cancelPrintStack(serial,notice);return false;}
        target.layers=rows.map(row=>{
            const old=b.layers.find(l=>l.id===row.id),layer=old?copy(old):newLayer(b.nextLayerId,[row.image]);layer.content=[copy(row.image)];layer.visible=row.visible;layer.opacity=row.opacity;if(!old)layer.name="CMYK Layer "+b.nextLayerId;return layer;
        });
        if(q.action==="add"){target.nextLayerId++;target.selectedLayerId=q.id;}
        if(q.action==="delete"&&target.selectedLayerId===q.id)target.selectedLayerId=target.layers[Math.min(b.layers.findIndex(l=>l.id===q.id),target.layers.length-1)].id;
        target.printComposite=copy(result.composite);target.assetSources=copy(result.assetSources);
        if(!PrintDoc.valid(target)||!target.layers.every(l=>PrintDoc.proofSources(l.content[0],l.content[0].cmyk.version===3?target.assetSources:target.assetSources[l.content[0].sha256]))||!PrintDoc.proofSources(target.printComposite,target.printComposite.cmyk.version===3?target.assetSources:target.assetSources[target.printComposite.sha256])){notice="PRINT STACK INVALID SOURCE";cancelPrintStack(serial,notice);return false;}
        const to=printStackSnapshot(target),entry={kind:"print-stack",action:q.action,from:from,to:to};
        pendingPrintStack=null;if(q.strokeSerial)pendingPrint=null;
        if(!editLayers(record=>replayPrintStack(record,entry,false),true)){printStackResolved(serial,false,"PRINT STACK CHANGED // NO EDIT");return false;}
        pushArtworkHistory(b.id,entry);notice="CMYK LAYERS UPDATED";printStackResolved(serial,true,notice);return true;
    }
    function replayPrintStack(record,entry,reverse){
        const expected=reverse?entry.to:entry.from,value=reverse?entry.from:entry.to;
        if(JSON.stringify(PrintDoc.rows(record))!==JSON.stringify(expected.layers.map(l=>({id:l.id,image:l.content[0],visible:l.visible,opacity:l.opacity})))||JSON.stringify(record.printComposite??null)!==JSON.stringify(expected.composite)||record.layers.some(l=>{const to=value.layers.find(t=>t.id===l.id);return Folders.locked(record,l)&&(!to||JSON.stringify([l.content,l.visible,l.opacity])!==JSON.stringify([to.content,to.visible,to.opacity]));}))return false;
        record.layers=value.layers.map(l=>{const current=record.layers.find(t=>t.id===l.id);return current?Object.assign({},current,{content:copy(l.content),visible:l.visible,opacity:l.opacity}):copy(l);});record.selectedLayerId=value.selectedLayerId;record.nextLayerId=Math.max(record.nextLayerId,value.nextLayerId);record.assetSources=copy(value.assetSources);
        if(value.composite)record.printComposite=copy(value.composite);else delete record.printComposite;
        return PrintDoc.valid(record);
    }
    function replayPrintEdit(record,entry,reverse){
        const expected=reverse?entry.to:entry.from,value=reverse?entry.from:entry.to,source=reverse?entry.fromSource:entry.toSource;
        if(record.printComposite||!PrintDoc.compatible(expected,value)||!PrintDoc.valid(record)||JSON.stringify(printMark(record))!==JSON.stringify(expected)||Folders.locked(record,record.layers[0])||!PrintDoc.proofSources(value,source))return false;
        record.layers[0].content=[copy(value)];
        record.assetSources=value.cmyk.version===3?copy(source):({[value.sha256]:source});return true;
    }
    function applyPrintEdit(boardId,expected,value,source,tool=""){
        const b=selectedBoard;if(b?.id!==boardId||b.printComposite||!printEditable(b)||JSON.stringify(printMark(b))!==JSON.stringify(expected)||!PrintDoc.compatible(expected,value)||!PrintDoc.proofSources(value,source)){notice="PRINT SOURCE CHANGED OR LOCKED";return false;}
        if(JSON.stringify(expected)===JSON.stringify(value))return true;
        const entry={kind:"print-cmyk-edit",layerId:b.layers[0].id,from:copy(expected),to:copy(value),fromSource:expected.cmyk.version===3?copy(b.assetSources):b.assetSources[expected.sha256],toSource:copy(source)};if(tool)entry.tool=tool;
        if(!editLayers(record=>replayPrintEdit(record,entry,false),true))return false;pushArtworkHistory(b.id,entry);notice="CMYK SEPARATIONS UPDATED";return true;
    }
    property int printSerial:0
    function printStrokeValid(r){
        const b=selectedBoard,l=selectedLayer(b);return !!r&&!!pendingPrint&&r.serial===pendingPrint.serial&&r.boardId===b?.id&&r.layerId===l?.id&&!Folders.locked(b,l)&&JSON.stringify(printMark(b))===JSON.stringify(r.image);
    }
    function cancelPrintStroke(){if(!pendingPrint)return false;if(pendingPrintStack?.strokeSerial===pendingPrint.serial)pendingPrintStack=null;pendingPrint=null;notice="CMYK STROKE CANCELLED // NO CHANGE";return true;}
    function finishPrintStroke(serial,boardId,expected,value,source){
        if(!pendingPrint||pendingPrint.serial!==serial||pendingPrint.boardId!==boardId||JSON.stringify(pendingPrint.image)!==JSON.stringify(expected))return false;
        if(!printStrokeValid(pendingPrint)){cancelPrintStroke();notice="PRINT STROKE SOURCE CHANGED";return false;}
        const tool=pendingPrint.mark.tool;pendingPrint=null;return applyPrintEdit(boardId,expected,value,source,tool);
    }
    function importImage(record,source,cx,cy,labelPrefix,working=null){
        if(record?.kind!=="image"||record.cmyk||typeof source!=="string"||!source.startsWith("file:")||!/^[a-f0-9]{64}$/.test(record.sha256)||!Number.isInteger(record.width)||!Number.isInteger(record.height)||record.width<1||record.height<1)return false;
        const metadata={dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:null};
        if(!spawnCanvas(cx,cy,Math.max(8,record.width),Math.max(8,record.height),metadata,labelPrefix+" "+nextId,null,null,false,null,0,working))return false;
        const id=selectedId,next=copy(boards);next[id].layers=[newLayer(1,[record])];delete next[id].classicPerspectiveTargetId;next[id].selectedLayerId="layer-1";next[id].nextLayerId=2;next[id].assetSources=Object.assign({},next[id].assetSources??{},{[record.sha256]:source});boards=next;notice="IMAGE IMPORTED";return true;
    }
    function resizeSelectedDimensions(width,height){
        const b=selectedBoard;if(!b||printMark(b)||layerList(b).some(l=>RgbaTile.mark(l))||!validSize(width)||!validSize(height))return false;
        const x=Math.min(maxWorld-width,Math.max(0,Math.round(b.x+(boardWidth(b)-width)/2))),y=Math.min(maxWorld-height,Math.max(0,Math.round(b.y+(boardHeight(b)-height)/2)));
        if(!growFor(x,y,width,height))return false;
        const next=copy(boards);next[b.id]=Object.assign({},b,{x:x,y:y,width:width,height:height});
        if(b.metadata){delete next[b.id].size;}else if(width===height){next[b.id].size=width;delete next[b.id].width;delete next[b.id].height;}
        else {delete next[b.id].size;next[b.id].metadata={dpi:96,colorExpression:"RGB",unit:"px",project:1,paperColor:null};}
        recordTimelapseCheckpoint(next[b.id]);boards=next;notice="";return true;
    }
    function resizeSelected(size){
        return resizeSelectedDimensions(size,size);
    }
    function move(id,x,y){
        const b=board(id);if(!b||!Number.isFinite(x)||!Number.isFinite(y))return false;
        x=Math.round(Math.max(0,Math.min(documentWidth-boardWidth(b),x)));y=Math.round(Math.max(0,Math.min(documentHeight-boardHeight(b),y)));
        if(x===b.x&&y===b.y)return true;
        const next=copy(boards);next[id]=Object.assign({},b,{x:x,y:y});boards=next;return true;
    }
    function deleteSelected(){
        const b=selectedBoard;if(!b)return false;
        const index=boardIds.indexOf(b.id);
        select("");deleted={board:copy(b),index:index,camera:cameras[cameraKey(b.id)]??null};
        const next=copy(boards),nextCameras=copy(cameras);delete next[b.id];delete nextCameras[cameraKey(b.id)];
        boardIds=boardIds.filter(id=>id!==b.id);closedIds=closedIds.filter(id=>id!==b.id);boards=next;cameras=nextCameras;notice="CANVAS DELETED // RESTORE AVAILABLE";return true;
    }
    function restoreDeleted(){
        const receipt=deleted,b=receipt?.board;
        if(!b||board(b.id)||boardIds.length>=maxBoards||!growFor(b.x,b.y,boardWidth(b),boardHeight(b)))return false;
        const next=copy(boards),ids=boardIds.slice();next[b.id]=copy(b);ids.splice(Math.min(receipt.index,ids.length),0,b.id);
        boards=next;boardIds=ids;if(receipt.camera){const nextCameras=copy(cameras);nextCameras[cameraKey(b.id)]=receipt.camera;cameras=nextCameras;}select(b.id);deleted=null;notice="";return true;
    }
}

