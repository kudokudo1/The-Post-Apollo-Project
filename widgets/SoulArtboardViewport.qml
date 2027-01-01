import "SoulFolderPolicy.js" as Folders
import "SoulProtectAlphaPolicy.js" as Alpha
import "SoulCoverageLayerPolicy.js" as Coverage
import QtQuick
import "../components"
import "SoulTransparencyPaint.js" as Guide
import "SoulViewGeometry.js" as ViewGeometry
import "SoulSnapGeometry.js" as Snap
import "SoulRulerFramePolicy.js" as RulerFrame
import "CreationStationPickerIcons.js" as PickerIcons
import "SoulShortcutPolicy.js" as Shortcuts
import "SoulArtworkSamplePolicy.js" as Sample
import "SoulSparseRegionPolicy.js" as Sparse
import "SoulLayerSelectionPolicy.js" as LayerSelection
import "SoulMergeTilePolicy.js" as MergeTile
import "SoulRasterMarkPolicy.js" as RasterMark
import "SoulPrintDocumentPolicy.js" as PrintDoc
import "SoulPressureStroke.js" as Pressure
import "SoulRgbaTilePolicy.js" as RgbaTile

// Virtual document math only. Flickable owns the actual scroll ranges. The
// paint layer contains only viewport-sized intersections and a bounded grid,
// never a document-sized texture, even for a million logical units.
Flickable{
    id:view
    objectName:"soulWorkspaceViewport"
    required property var doc
    property var drawingTools:null
    property var printArchive:null
    readonly property alias workingProfile:workingProfile
    SoulWorkingProfileSession{id:workingProfile;document:view.doc;rendererAvailable:view.GraphicsInfo.api!==GraphicsInfo.Software}
    readonly property alias paletteProof:paletteProof
    SoulPaletteProof{
        id:paletteProof;parent:view
        lutUri:view.colorProof.active?view.colorProof.result.lut:view.workingProfile.active?view.workingProfile.result.lut:""
        texture:view.colorProof.active?view.colorProof.proofTexture:view.workingProfile.active?view.workingProfile.displayTexture:null
    }
    readonly property alias colorProof:colorProof
    SoulColorProofSession {
        id:colorProof
        boardId:view.doc.selectedId??""
        document:view.doc
        workingUri:workingProfile.uri
        workingDigest:workingProfile.profile?.digest??""
        supported:view.GraphicsInfo.api!==GraphicsInfo.Software&&!!view.doc.selectedBoard&&!view.doc.printMark(view.doc.selectedBoard)&&(!workingProfile.profile||workingProfile.ready)
    }
    // Private native brush coverage is captured from the exact stabilized mark.
    signal printStrokeCoverage(var receipt,string coverage)
    signal rgbaRasterPixels(var receipt,string rgba,string mask)
    signal rgbaAffineRequested(var packet)
    function startPrintStroke(r){
        if(!doc.printStrokeValid(r)||sampler.busy||sampleBinding){doc.cancelPrintStroke();doc.notice="PRINT COVERAGE SAMPLER BUSY";return false;}
        const t=r.bounds,b=doc.selectedBoard,token=++sampleSequence,mark=doc.copy(r.mark);
        // Render erasure geometry as positive coverage in the isolated sample.
        if(r.ink===null){delete mark.erase;if(mark.tool==="eraser")mark.tool="pencil";delete mark.gridEraser;}
        const coverageLayer={id:"print-stroke-coverage",visible:true,opacity:100,blendMode:"normal",content:[mark]};
        sampleBinding={action:"print-coverage",token:token,receipt:r};
        if(!sampler.start(token,b,[coverageLayer],t.width,t.height,false,t.x,t.y)){sampleBinding=null;doc.cancelPrintStroke();doc.notice="PRINT COVERAGE REFUSED";return false;}return true;
    }
    function acceptPrintCoverage(r,rgba,w,h){
        if(!doc.printStrokeValid(r)||w!==r.bounds.width||h!==r.bounds.height){doc.cancelPrintStroke();doc.notice="PRINT STROKE SOURCE CHANGED";return false;}
        const encoded=PrintDoc.encodeCoverage(rgba,w,h);if(!encoded||!encoded.hasInk){doc.cancelPrintStroke();doc.notice="NO CMYK COVERAGE";return false;}
        if(printArchive){if(!printArchive.strokePrint(r,encoded.coverage)){doc.cancelPrintStroke();doc.notice="PRINT STROKE OWNER BUSY";return false;}}
        else printStrokeCoverage(r,encoded.coverage);
        return true;
    }
    function cancelPrintCapture(){if(sampleBinding?.action==="print-coverage"){sampleBinding=null;sampler.retire();}if(doc.pendingPrintStack)return doc.cancelPrintStack(doc.pendingPrintStack.serial);return doc.cancelPrintStroke();}
    Timer{interval:600;repeat:true;running:view.visible&&view.doc.timelapseState()==="recording"&&!!(view.doc.pendingStroke||view.doc.pendingGradient)&&!view.doc.pendingRaster;onTriggered:view.doc.recordTimelapsePreview()}
    property bool penTestActive:false
    property bool penDiagnosticsActive:false
    enabled:!penTestActive
    readonly property var penProfile:drawingTools?.penProfile??null
    function penAction(point,button){if(penTestActive||!penProfile||doc.pendingStroke||doc.pendingLasso||doc.pendingGradient)return false;penProfile.recordDevice(point?.device,button);const action=penProfile.actionFor(point?.device,button);switch(action){case "undo":return undoEdit();case "redo":return redoEdit();case "swap":drawingTools.colorDraft.swapSlots();return true;case "hand":if(!handActive)drawingTools.togglePaneButton(3,6);return true;case "pencil":if(drawingTool!=="pencil")drawingTools.togglePaneButton(1,1);return true;}return false;}
    PointHandler{acceptedDevices:PointerDevice.Stylus|PointerDevice.Airbrush;acceptedButtons:Qt.AllButtons;enabled:!view.penTestActive&&!!view.penProfile;onPointChanged:if(active)view.penProfile.observe(point)}
    TapHandler{acceptedDevices:PointerDevice.Stylus|PointerDevice.Airbrush;acceptedButtons:Qt.AllButtons & ~Qt.LeftButton;enabled:!view.penTestActive&&!!view.penProfile;gesturePolicy:TapHandler.WithinBounds;onTapped:(point,button)=>view.penAction(point,button)}
    // Optional workspace-owned shortcut routing; standalone callers retain native keys.
    property var toolShortcutHandler:null
    readonly property string drawingTool:drawingTools?.paneOneActiveButton==="3:1"?(drawingTools.figureMode==="line"?"line":"figure"):({"pixel":"pixel","1:0":"pen","1:1":"pencil","1:2":"brush","1:3":"eraser","1:4":"spray","1:5":"stamp","3:1":"line"})[drawingTools?.paneOneActiveButton]??""
    readonly property bool brushActive:drawingTool!==""
    property bool brushSizingActive:false
    // The native tablet contact owns the drawing gesture, not the synthesized
    // mouse companion. Inhibit pan even when a Raster contact is deferred.
    property var tabletInkOwner:null
    readonly property bool tabletInkContact:tabletInkOwner!==null
    readonly property bool selectActive:drawingTools?.paneOneActiveButton==="3:0"
    readonly property bool cameraToolActive:drawingTools?.paneOneActiveButton==="3:8"
    readonly property bool lassoActive:drawingTools?.paneOneActiveButton==="2:0"
    readonly property bool shapeSelectorActive:drawingTools?.paneOneActiveButton==="2:4"
    readonly property bool wandActive:drawingTools?.paneOneActiveButton==="2:1"
    readonly property bool bucketActive:drawingTools?.paneOneActiveButton==="2:2"
    readonly property bool gradientActive:drawingTools?.paneOneActiveButton==="2:3"
    readonly property bool regionActive:lassoActive||shapeSelectorActive||wandActive||bucketActive||gradientActive
    readonly property bool eyedropperActive:drawingTools?.paneOneActiveButton==="3:7"
    readonly property bool protractorActive:drawingTools?.paneOneActiveButton==="3:4"
    readonly property bool angleActive:drawingTools?.paneOneActiveButton==="3:5"
    readonly property bool measurementActive:protractorActive||angleActive
    readonly property string textTool:({"3:2":"text","3:3":"bubble"})[drawingTools?.paneOneActiveButton]??""
    readonly property bool textActive:textTool!==""
    property var inlineText:null
    property bool inlineTextCommitting:false
    function placeOrEditText(host,p){
        const q=strokeAt(host,p),tool=textTool,b=doc.selectedBoard,l=doc.selectedLayer(b);
        if(!tool||!b||!l)return false;
        if(tool!=="text"){cancelFlick();forceActiveFocus();const draft=drawingTools.textDraft,hit=doc.textHit(q.x,q.y,tool);if(hit){drawingTools.setStroke(drawingTools.paneOneActiveButton,"opacity",hit.opacity);return draft.beginEdit(b.id,l.id,hit);}if(draft.context(tool)){doc.notice="UPDATE CURRENT TEXT OR CHOOSE NEW";return false;}return doc.placeText(q.x,q.y,draft.recipe(tool,drawingTools.colorDraft.gradientColors(),drawingTools.activeStroke.opacity));}
        if(inlineText||doc.maskEditing||doc.printMark(b)){doc.notice="FINISH CURRENT EDIT OR SELECT AN AVAILABLE TEXT DESTINATION";return false;}
        cancelFlick();const draft=drawingTools.textDraft,previous={values:draft.clone(draft.values),editing:draft.clone(draft.editing),recolors:draft.clone(draft.recolors),opacity:drawingTools.strokeFor("3:2").opacity};
        const hit=doc.editableTextHit(q.x,q.y,"text");
        if(hit){
            if(!doc.selectLayer(hit.layerId))return false;
            drawingTools.setStroke(drawingTools.paneOneActiveButton,"opacity",hit.mark.opacity);
            if(!draft.beginEdit(b.id,hit.layerId,hit.mark))return false;
            inlineText={boardId:b.id,layerId:hit.layerId,x:hit.mark.x,y:hit.mark.y,edit:true,previous:previous};
        }else{
            if(!doc.canCreateArtworkLayer()){doc.notice="TEXT LAYER DESTINATION UNAVAILABLE";return false;}
            draft.clearEdit("text");
            const point=doc.strokePoint(q.x,q.y,b);if(!point)return false;
            inlineText={boardId:b.id,layerId:l.id,x:point[0],y:point[1],edit:false,previous:previous};
        }
        draft.inlineActive=true;doc.notice="TYPE ON CANVAS · CTRL+ENTER TO APPLY · ESC TO CANCEL";return true;
    }
    function cancelInlineText(){
        const current=inlineText;if(!current)return false;inlineText=null;
        const draft=drawingTools.textDraft;draft.values=current.previous.values;draft.editing=current.previous.editing;draft.recolors=current.previous.recolors;draft.inlineActive=false;drawingTools.setStroke("3:2","opacity",current.previous.opacity);
        doc.notice="TEXT CANCELLED // NO CHANGE";return true;
    }
    function commitInlineText(){
        const current=inlineText,draft=drawingTools.textDraft,b=doc.selectedBoard,l=doc.selectedLayer(b);
        if(!current||current.boardId!==b?.id||current.layerId!==l?.id){cancelInlineText();return false;}
        const recipe=draft.recipe("text",drawingTools.colorDraft.gradientColors(),drawingTools.activeStroke.opacity);
        if(!recipe){doc.notice=draft.recipeNotice||"ENTER TEXT BEFORE APPLYING";return false;}
        inlineTextCommitting=true;const ok=current.edit?doc.updateText(draft.context("text"),recipe):doc.placeTextLayer(current.boardId,current.layerId,current.x,current.y,recipe);inlineTextCommitting=false;
        if(!ok)return false;
        inlineText=null;draft.inlineActive=false;draft.clearEdit("text");draft.setField("text","text","");forceActiveFocus();return true;
    }
    property int sampleSequence:0
    property var sampleBinding:null
    property var regionJob:null
    property var hitJob:null
    property var mergeJob:null
    property var rasterJob:null
    function cancelRaster(clearNotice=true){if(!rasterJob&&!doc.pendingRaster)return false;rasterJob=null;if(sampleBinding?.action==="raster-tile"){sampleBinding=null;if(sampler.busy)sampler.retire();}doc.cancelRasterMark();if(clearNotice)doc.notice="RASTER EDIT CANCELLED // NO CHANGE";return true;}
    function startRaster(r){if(sampler.busy||r.rgbaSerial&&printArchive?.busy||!doc.rasterSourceValid(r)){doc.cancelRasterMark();doc.notice="RASTER SOURCE OR SAMPLER UNAVAILABLE";return false;}const b=doc.selectedBoard,l=doc.selectedLayer(b),raw=Object.assign({},l,{visible:true,opacity:100,blendMode:"normal",folderId:""});rasterJob={receipt:r,board:b,raw:raw,modified:Object.assign({},raw,{content:raw.content.concat([r.mark])}),x:r.bounds.x,y:r.bounds.y,marks:[],runs:0,rgbaBasis:r.rgbaBasis??null,rgbaResult:null,rgbaStep:0,rgbaWaiting:null};return requestRasterTile(false);}
    function requestRasterTile(after){const j=rasterJob;if(!j||!doc.rasterSourceValid(j.receipt)){cancelRaster(false);doc.notice="RASTER SOURCE CHANGED";return false;}
        const r=j.receipt,b=r.bounds;if(j.y>=b.y+b.height){rasterJob=null;if(r.rgbaSerial){if(j.rgbaResult)return doc.finishRgbaTileEdit(r.rgbaSerial,j.rgbaResult);doc.cancelRasterMark();doc.notice="NO PIXEL CHANGE";return true;}return doc.finishRasterMark(r,j.marks);}
        const t={x:j.x,y:j.y,width:Math.min(512,b.x+b.width-j.x),height:Math.min(512,b.y+b.height-j.y)},token=++sampleSequence;
        sampleBinding={action:"raster-tile",token:token,tile:t,after:after};doc.notice="RASTERIZING ACTUAL PIXELS";if(!sampler.start(token,j.board,[after?j.modified:j.raw],t.width,t.height,false,t.x,t.y,j.raw.storageType==="halftone")){cancelRaster(false);doc.notice="RASTER SAMPLE REFUSED";return false;}return true;
    }
    function acceptRasterTile(receipt,rgba,w,h){const j=rasterJob,t=receipt.tile;if(!j||!doc.rasterSourceValid(j.receipt)||w!==t.width||h!==t.height){cancelRaster(false);doc.notice="RASTER SOURCE CHANGED";return false;}
        if(!receipt.after){j.before=rgba;return requestRasterTile(true);}
        const r=j.receipt;
        if(r.rgbaSerial){
            const exact=r.mark.protectAlpha?Alpha.exactAlpha(j.before,rgba):rgba;
            let out=[],mask=[],changed=false;
            for(let y=0;y<h;y++)for(let x=0;x<w;x++){
                const i=(y*w+x)*4,selected=!r.selectionRuns.length||Sparse.contains(r.selectionRuns,t.x+x,t.y+y),use=selected?exact:j.before;
                // Do not replace hidden transparent samples with unrelated
                // renderer readback. Current raster semantics treat zero-alpha
                // pixels as transparent and preserve unchanged source.
                const transparent=j.before[i+3]===0&&use[i+3]===0,src=transparent?j.before:use;
                let pixelChanged=false;for(let c=0;c<4;c++){out.push(src[i+c]);if(src[i+c]!==j.before[i+c])pixelChanged=true;}mask.push(pixelChanged?255:0);changed=changed||pixelChanged;
            }
            j.before=null;
            if(!changed)return advanceRasterRegion(j,t);
            const encoded=RgbaTile.encode(out,w,h),encodedMask=RgbaTile.encodeBytes(mask);
            if(!encoded||!encodedMask){cancelRaster(false);doc.notice="RGBA TILE SAMPLE INVALID";return false;}
            const step=++j.rgbaStep; j.rgbaWaiting={step:step,tile:t};
            const packet={rgbaSerial:r.rgbaSerial,boardId:r.boardId,step:step,width:r.width,height:r.height,bounds:t,rgbaBasis:j.rgbaBasis};
            if(printArchive){if(!printArchive.patchRgbaTile(r,packet,encoded,encodedMask)){cancelRaster(false);doc.notice="RGBA TILE OWNER BUSY";return false;}}
            else rgbaRasterPixels(packet,encoded,encodedMask);
            return true;
        }
        const type=j.raw.storageType,exact=r.mark.protectAlpha?Alpha.exactAlpha(j.before,rgba):rgba,result=RasterMark.diff(Coverage.normalizePixels(j.before,type),Coverage.normalizePixels(exact,type),w,h,t.x,t.y,r.width,r.height,r.selectionRuns);j.before=null;
        if(!result.ok){cancelRaster(false);doc.notice=result.reason+" // NO CHANGE";return false;}
        for(const m of result.marks){j.marks.push(m);j.runs+=m.runs.length;}
        if(j.runs>32768||j.marks.length>doc.maxDocumentStrokes||JSON.stringify(j.marks).length>780000){cancelRaster(false);doc.notice="RASTER COMPLEXITY LIMIT // NO CHANGE";return false;}
        return advanceRasterRegion(j,t);
    }
    function advanceRasterRegion(j,t){const b=j.receipt.bounds;j.x+=t.width;if(j.x>=b.x+b.width){j.x=b.x;j.y+=t.height;}Qt.callLater(()=>{if(rasterJob===j)requestRasterTile(false);});return true;}
    function acceptRgbaTileOwnerResult(serial,step,result){
        const j=rasterJob,waiting=j?.rgbaWaiting;
        if(!j||!waiting||j.receipt.rgbaSerial!==serial||waiting.step!==step)return false;
        if(!doc.rasterSourceValid(j.receipt)||doc.pendingRaster?.rgbaSerial!==serial||!RgbaTile.sources(result?.mark,result?.assetSources)||result.mark.width!==j.receipt.width||result.mark.height!==j.receipt.height){cancelRaster(false);doc.notice="RGBA TILE TRANSACTION REFUSED // NO CHANGE";return false;}
        // Each staged region creates an immutable receipt. The live layer still
        // points at the original basis until the whole gesture validates.
        j.rgbaBasis=result.mark;j.rgbaResult=result;j.rgbaWaiting=null;
        return advanceRasterRegion(j,waiting.tile);
    }
    Connections{target:view.printArchive;ignoreUnknownSignals:true;function onRgbaTilePatched(serial,step,result){view.acceptRgbaTileOwnerResult(serial,step,result);}function onRgbaAffineStaged(serial,revision,result){view.doc.acceptTiledStage(serial,revision,result);}}
    property string mergeFeedback:""
    function showMergeFeedback(){mergeFeedback=doc.notice;mergeFeedbackTimer.restart();}
    Timer{id:mergeFeedbackTimer;interval:5500;onTriggered:view.mergeFeedback=""}
    function cancelMerge(clearNotice=true){
        if(!mergeJob)return false;mergeJob=null;
        if(sampleBinding?.action==="merge-tile"){sampleBinding=null;if(sampler.busy)sampler.retire();}
        if(clearNotice){doc.notice="MERGE CANCELLED // NO CHANGE";showMergeFeedback();}
        return true;
    }
    function mergeLayers(mode,expected=null){
        // An accidental second press must not silently restart a valid tiled merge.
        if(mergeJob)return true;
        cancelHit();cancelTiledRegion();cancelBlend();cancelTransformCapture();
        if(sampler.busy){doc.notice="ARTWORK SAMPLE BUSY // MERGE NOT STARTED";showMergeFeedback();return false;}
        const r=doc.mergeReceipt(mode);
        if(expected&&JSON.stringify(expected)!==JSON.stringify(r)){doc.notice="REVIEWED LAYER STACK CHANGED // NO CHANGE";return false;}
        if(!r){if(!doc.notice)doc.notice="MERGE NOT AVAILABLE // NO CHANGE";showMergeFeedback();return false;}
        const live=doc.selectedBoard,plan=r.mergeFolders.length?doc.mergePlan(mode):null,b=plan?.sampleBoard??live;
        const sources=doc.layerList(b).filter(l=>r.ids.includes(l.id));
        if(r.mode==="convert-vector"){const ok=doc.commitMergedLayers(r,sources[0].content);showMergeFeedback();return ok;}
        const layers=r.mode==="rasterize"||r.mode.startsWith("convert-")?sources.map(l=>Object.assign({},l,{visible:true,opacity:100,blendMode:"normal",folderId:""})):sources;
        mergeJob={receipt:r,board:b,layers:layers,x:0,y:0,marks:[],runs:0,tiles:0};return requestMergeTile();
    }
    function requestMergeTile(){
        const j=mergeJob;if(!j||!doc.mergeSourceValid(j.receipt)){cancelMerge(false);doc.notice="MERGE SOURCE CHANGED // NO CHANGE";showMergeFeedback();return false;}
        const r=j.receipt;if(j.y>=r.height){mergeJob=null;const ok=doc.commitMergedLayers(r,j.marks);if(!ok&&!doc.notice)doc.notice="MERGE REFUSED // NO CHANGE";showMergeFeedback();return ok;}
        const t={x:j.x,y:j.y,width:Math.min(512,r.width-j.x),height:Math.min(512,r.height-j.y)},token=++sampleSequence;
        sampleBinding={action:"merge-tile",token:token,tile:t};doc.notice="MERGING ACTUAL PIXELS // TILE "+(j.tiles+1);
        if(!sampler.start(token,j.board,j.layers,t.width,t.height,(r.mergeFolders.length>0||["visible","visible-copy","flatten-alpha","flatten-paper"].includes(r.mode)),t.x,t.y,["convert-8","convert-1","convert-halftone"].includes(r.mode),!["rasterize","convert-raster","convert-8","convert-1","convert-halftone"].includes(r.mode))){cancelMerge(false);doc.notice="MERGE SAMPLE REFUSED // NO CHANGE";showMergeFeedback();return false;}return true;
    }
    function acceptMergeTile(t,rgba,w,h){
        const j=mergeJob;if(!j||!doc.mergeSourceValid(j.receipt)||w!==t.width||h!==t.height){cancelMerge(false);doc.notice="MERGE SOURCE CHANGED // NO CHANGE";showMergeFeedback();return false;}
        const mode=j.receipt.mode,source=doc.layerList(j.board).find(l=>l.id===j.receipt.ids[0]);
        const converted=mode==="flatten-paper"?MergeTile.flattenPixels(rgba,w,h,j.receipt.paper):["convert-8","convert-1","convert-halftone"].includes(mode)?MergeTile.coveragePixels(rgba,w,h,doc.coverageLayer(source),mode==="convert-1"):rgba;
        const result=MergeTile.encode(converted,w,h,t.x,t.y);if(!result.ok){cancelMerge(false);doc.notice=result.reason+" // NO CHANGE";showMergeFeedback();return false;}
        if(result.mark){j.marks.push(result.mark);j.runs+=result.mark.runs.length;if(j.runs>32768||j.marks.length>doc.maxDocumentStrokes||JSON.stringify(j.marks).length>780000){cancelMerge(false);doc.notice="MERGE RASTER COMPLEXITY LIMIT // NO CHANGE";showMergeFeedback();return false;}}
        j.tiles++;j.x+=w;if(j.x>=j.receipt.width){j.x=0;j.y+=h;}Qt.callLater(()=>{if(mergeJob===j)requestMergeTile();});return true;
    }
    function cancelBlend(){doc.pendingBlend=null;if(sampleBinding?.action==="blend-brush"){sampleBinding=null;if(sampler.busy)sampler.retire();}}
    function requestBlend(){const r=doc.finishBlend();if(!r)return false;if(sampler.busy){doc.notice="ARTWORK SAMPLE BUSY";return false;}const b=doc.selectedBoard,l=doc.selectedLayer(b),t=r.tile,token=++sampleSequence;const raw=Object.assign({},l,{visible:true,opacity:100,blendMode:"normal",folderId:""});sampleBinding={action:"blend-brush",token:token,receipt:r};doc.notice="BLENDING ACTUAL PIGMENT";if(!sampler.start(token,b,[raw],t.width,t.height,false,t.x,t.y)){sampleBinding=null;doc.notice="BLEND SAMPLE REFUSED";return false;}return true;}
    function cancelHit(){if(hitJob){hitJob=null;if(sampleBinding?.action==="select-hit"){sampleBinding=null;if(sampler.busy)sampler.retire();}}}
    function hitValid(job){const b=doc.selectedBoard;return !!job&&!!b&&job.boardId===b.id&&job.signature===doc.regionSignature(b)&&job.selectedLayerId===b.selectedLayerId&&job.selectedFolderId===b.selectedFolderId&&job.width===doc.boardWidth(b)&&job.height===doc.boardHeight(b)&&selectActive;}
    function pickSceneObject(b,p,interior=true){
        if(!selectActive||!b||b.id!==doc.selectedId)return false;
        const object=doc.pickPerspectiveLayer(b,p,5/Math.max(.05,zoom),interior);
        if(!object)return false;cancelFlick();return beginPerspectiveEdit(object.id);
    }
    function selectArtwork(host,p){
        cancelHit();if(regionJob)cancelTiledRegion();if(sampler.busy)return false;
        const b=doc.selectedBoard,q=strokeAt(host,p),x=Math.floor(q.x),y=Math.floor(q.y),w=doc.boardWidth(b),h=doc.boardHeight(b),tile=Sample.pointTile(w,h,x,y);if(!b||host.modelData!==b.id||!tile)return false;
        if(selectActive){
            const sceneContext=doc.perspectiveEditing||doc.isPerspectiveLayer(doc.selectedLayer(b));
            if(pickSceneObject(b,[q.x,q.y],sceneContext))return true;
            if(sceneContext){doc.notice="NO 3D OBJECT AT POINT";return false;}
        }
        const candidates=doc.hitCandidates(b);if(!candidates.length){doc.notice="NO VISIBLE ARTWORK";return false;}
        hitJob={boardId:b.id,board:b,signature:doc.regionSignature(b),selectedLayerId:b.selectedLayerId,selectedFolderId:b.selectedFolderId,width:w,height:h,x:x,y:y,tile:tile,candidates:candidates,index:0};return requestHit();
    }
    function requestHit(){
        const job=hitJob;if(!hitValid(job)){cancelHit();doc.notice="SELECT SOURCE CHANGED";return false;}
        if(job.index>=job.candidates.length){hitJob=null;doc.notice="NO ARTWORK AT POINT";return false;}
        const candidate=job.candidates[job.index],tile=job.tile,token=++sampleSequence;
        if(job.checkingClipBase&&candidate.clipScope){
            sampleBinding={action:"select-hit",token:token};doc.notice="CHECKING NORMAL FOLDER CLIP ALPHA";
            if(!sampler.start(token,candidate.clipScope.board,candidate.clipScope.layers,tile.width,tile.height,true,tile.x,tile.y,false,true)){cancelHit();doc.notice="FOLDER CLIP SAMPLE REFUSED";return false;}return true;
        }
        const source=job.checkingClipBase?candidate.clipBase:candidate.layer;
        const path=job.checkingClipBase?[]:(Folders.ancestors(job.board,source)??[]);const ancestorMask=path.some(f=>f.mask?.enabled);
        const raw=Object.assign({},source,{visible:true,opacity:100,blendMode:"normal",folderId:ancestorMask?source.folderId:""});delete raw.clipBaseId;const masked=!!raw.mask?.enabled&&(raw.mask.version===2||raw.mask.content.length>0);
        const sampleBoard=ancestorMask?Object.assign({},job.board,{layers:[raw],layerFolders:path.map(f=>Object.assign({},f,{opacity:100,blendMode:"normal"}))}):job.board;
        sampleBinding={action:"select-hit",token:token};doc.notice="CHECKING VISIBLE LAYER "+(job.index+1)+"/"+job.candidates.length;
        if(!sampler.start(token,sampleBoard,[raw],tile.width,tile.height,masked||ancestorMask,tile.x,tile.y,false,true)){cancelHit();doc.notice="SELECT SAMPLE REFUSED";return false;}return true;
    }
    function acceptHit(rgba,w,h){
        const job=hitJob;if(!hitValid(job)){cancelHit();return false;}const tile=job.tile;
        if(w!==tile.width||h!==tile.height){cancelHit();doc.notice="SELECT SAMPLE MISMATCH";return false;}
        const i=Sample.pixelIndex(tile,rgba,w,h),candidate=job.candidates[job.index];if(i<0){cancelHit();return false;}
        if(job.checkingClipBase){const a=job.clipAlpha*rgba[i+3]/255;job.checkingClipBase=false;job.clipAlpha=0;if(Math.round(a*candidate.opacity)>0){hitJob=null;return doc.selectLayer(candidate.layer.id);}}
        else if(Math.round(rgba[i+3]*candidate.opacity)>0){if(!candidate.clipBase&&!candidate.clipScope){hitJob=null;return doc.selectLayer(candidate.layer.id);}job.checkingClipBase=true;job.clipAlpha=rgba[i+3];Qt.callLater(()=>{if(hitJob===job)requestHit();});return true;}
        job.index++;Qt.callLater(()=>{if(hitJob===job)requestHit();});return true;
    }
    function requestClipboard(action,mode=""){
        if(layerSelectionJob){doc.notice="LAYER SELECTION SAMPLE BUSY";return false;}
        if(regionJob)cancelTiledRegion();if(sampler.busy){doc.notice="ARTWORK SAMPLE BUSY";return false;}
        const receipt=doc.clipboardCaptureReceipt(action);if(!receipt)return false;if(action==="transform")receipt.mode=mode;
        const b=doc.selectedBoard,l=doc.selectedLayer(b),tile=receipt.bounds,token=++sampleSequence;
        const raw=Object.assign({},l,{visible:true,opacity:100,blendMode:"normal",folderId:""});
        sampleBinding={action:"selection-capture",token:token,receipt:receipt};doc.notice=action==="transform"?"SAMPLING TRANSFORM SOURCE":"COPYING SELECTED ARTWORK";
        if(!sampler.start(token,b,[raw],tile.w,tile.h,false,tile.x,tile.y)){sampleBinding=null;doc.notice="CLIPBOARD SAMPLE REFUSED";return false;}return true;
    }
    function requestMultiTransform(mode){
        if(layerSelectionJob||sampler.busy||sampleBinding){doc.notice="ARTWORK SAMPLE BUSY";return false;}
        if(regionJob)cancelTiledRegion();
        const receipt=doc.multiTransformReceipt(mode);if(!receipt)return false;
        return requestMultiTransformLayer(receipt,[]);
    }
    function requestMultiTransformLayer(receipt,sources){
        if(!doc.multiTransformValid(receipt)){doc.notice="MULTI-LAYER SOURCE CHANGED";return false;}
        if(sources.length===receipt.ids.length)return doc.beginMultiTransform(receipt,sources);
        const b=doc.selectedBoard,id=receipt.ids[sources.length],l=doc.layerList(b).find(v=>v.id===id),tile=receipt.bounds,token=++sampleSequence;
        const raw=Object.assign({},l,{visible:true,opacity:100,blendMode:"normal",folderId:""});
        sampleBinding={action:"selection-capture",token:token,receipt:receipt,sources:sources};
        doc.notice="SAMPLING LAYER "+(sources.length+1)+"/"+receipt.ids.length;
        if(!sampler.start(token,b,[raw],tile.w,tile.h,false,tile.x,tile.y)){sampleBinding=null;doc.notice="MULTI-LAYER SAMPLE REFUSED";return false;}return true;
    }
    function acceptMultiTransformSample(binding,rgba,w,h){
        const r=binding.receipt,sources=binding.sources;
        const result=doc.multiTransformSample(r,r.ids[sources.length],rgba,w,h);
        if(!result){doc.notice="MULTI-LAYER SOURCE CHANGED OR INVALID";return false;}
        return requestMultiTransformLayer(r,sources.concat([result]));
    }
    Timer{id:tiledPreviewDelay;interval:350;onTriggered:{
        const packet=view.doc.tiledStageRequest();if(!packet)return;
        if(view.printArchive){if(!view.printArchive.stageRgbaAffine(packet))view.doc.acceptTiledStage(packet.serial,packet.revision,null);}
        else view.rgbaAffineRequested(packet);
    }}
    Connections{target:view.doc;function onTransformDraftChanged(){
        const state=view.doc.transformDraft?.tiled?view.doc.transformDraft.state:null;
        if(state?.matrix&&!state.pending&&!state.ready&&state.failedRevision!==state.revision)tiledPreviewDelay.restart();else tiledPreviewDelay.stop();
    }}
    function beginSelectionTransform(mode){if(doc.transformDraft)doc.cancelTransform();if(drawingTools)drawingTools.setPaneMode(2,1);if(doc.wantsTiledTransform()){if(sampler.busy||sampleBinding||printArchive?.busy){doc.notice="ARTWORK OWNER BUSY";return false;}return doc.beginTiledTransform(mode);}if(doc.rowSelectionIds.length>1&&(doc.activeRegion||mode!=="move"||doc.linkedLayerCount<2))return requestMultiTransform(mode);if(doc.linkedLayerCount>1){if(mode==="move")return doc.beginLinkedMove();doc.notice="LINKED LAYERS // WHOLE-LAYER MOVE ONLY; UNLINK TO TRANSFORM REGION";return false;}return requestClipboard("transform",mode);}
    property bool highlightSelectionOutside:false
    property var layerSelectionJob:null
    function cancelLayerSelection(clearNotice=false){
        const j=layerSelectionJob;if(!j)return false;
        LayerSelection.cancel(j.policy);layerSelectionJob=null;
        if(sampleBinding?.action==="layer-selection-tile"){sampleBinding=null;if(sampler.busy)sampler.retire();}
        if(clearNotice)doc.notice="";return true;
    }
    function startLayerSelection(mode){
        if(sampler.busy||sampleBinding)return false;
        const receipt=doc.layerSelectionReceipt(mode);if(!receipt)return false;
        const policy=LayerSelection.start(receipt.w,receipt.h,mode);
        if(policy.state!=="sampling"){doc.notice=policy.reason;return false;}
        layerSelectionJob={receipt,policy};return requestLayerSelectionTile();
    }
    function requestLayerSelectionTile(){
        const active=layerSelectionJob;if(!active)return false;
        if(!doc.layerSelectionReceiptValid(active.receipt)){cancelLayerSelection();doc.notice="LAYER SELECTION SOURCE CHANGED // NO PARTIAL MASK";return false;}
        if(active.policy.state==="complete"){
            const result=LayerSelection.result(active.policy),receipt=active.receipt;layerSelectionJob=null;
            return doc.acceptLayerSelection(receipt,result);
        }
        const tile=LayerSelection.next(active.policy);if(!tile){cancelLayerSelection();doc.notice="LAYER SELECTION TILE REFUSED";return false;}
        const token=++sampleSequence;sampleBinding={action:"layer-selection-tile",token,tile};
        doc.notice="SELECTING FROM LAYER // "+(active.policy.tiles+1)+" TILES";
        if(!sampler.start(token,active.receipt.board,active.receipt.layers,tile.width,tile.height,true,tile.x,tile.y)){
            cancelLayerSelection();doc.notice="LAYER SELECTION SAMPLE REFUSED";return false;
        }
        return true;
    }
    function acceptLayerSelectionTile(binding,rgba,w,h){
        const active=layerSelectionJob;
        if(!active||!doc.layerSelectionReceiptValid(active.receipt)){cancelLayerSelection();doc.notice="LAYER SELECTION SOURCE CHANGED // NO PARTIAL MASK";return false;}
        if(w!==binding.tile.width||h!==binding.tile.height||!LayerSelection.accept(active.policy,binding.tile,rgba)){
            const why=active.policy.reason??"LAYER SELECTION SAMPLE MISMATCH";cancelLayerSelection();doc.notice=why;return false;
        }
        Qt.callLater(()=>{if(layerSelectionJob===active)requestLayerSelectionTile();});return true;
    }
    function selectionMenuReason(action){
        if(action==="highlight"||action==="deselect"&&layerSelectionJob)return "";
        if(sampler.busy||sampleBinding||layerSelectionJob||regionJob||hitJob||rasterJob||mergeJob)return "ARTWORK SAMPLE BUSY";
        return doc.selectionMenuReason(action);
    }
    function selectionMenuAction(action){
        if(action==="highlight"){highlightSelectionOutside=!highlightSelectionOutside;return true;}
        if(action==="deselect")return deselectRegion();
        const why=selectionMenuReason(action);if(why){doc.notice=why;return false;}
        if(action==="opacity"||action==="brightness")return startLayerSelection(action);
        if(action==="transform")return scaleRotateSelection();
        if(action==="mesh")return meshTransformSelection();
        if(action==="border")return doc.drawSelectionBorder(drawingTools.colorDraft.selectedHex,drawingTools.activeStroke.opacity,drawingTools.colorDraft.selectedAlpha===0);
        if(["all","inverse","expand","contract"].includes(action))return doc.selectionMenuMask(action);
        return false;
    }
    function moveSelection(){return beginSelectionTransform("move");}
    function scaleRotateSelection(){return beginSelectionTransform("scale");}
    function freeTransformSelection(){return beginSelectionTransform("free");}
    function meshTransformSelection(){if(!doc.activeRegion){doc.notice="SELECT ARTWORK BEFORE MESH TRANSFORM";return false;}return beginSelectionTransform("mesh");}
    function copySelection(){return requestClipboard("copy");}
    function cutSelection(){return requestClipboard("cut");}
    function clearLayerPixels(){if(regionJob)cancelTiledRegion();if(sampler.busy||sampleBinding||rasterJob||mergeJob||inlineText){doc.notice="ARTWORK SAMPLE OR EDIT BUSY";return false;}const ok=doc.clearLayerPixels();showMergeFeedback();return ok;}
    function deleteOutsideSelection(){if(regionJob)cancelTiledRegion();if(sampler.busy){doc.notice="ARTWORK SAMPLE BUSY";return false;}return doc.deleteOutsideSelection();}
    function pasteSelection(){if(regionJob)cancelTiledRegion();if(sampler.busy){doc.notice="ARTWORK SAMPLE BUSY";return false;}return doc.pasteSelection();}
    function cancelTiledRegion(clearNotice=false){
        if(!regionJob)return false;
        Sparse.cancel(regionJob.job);regionJob=null;
        if(sampleBinding?.action==="region-tile"){sampleBinding=null;if(sampler.busy)sampler.retire();}
        if(clearNotice)doc.notice="";
        return true;
    }
    function tiledSourceValid(receipt,checkControls=true){
        const b=doc.selectedBoard,l=doc.selectedLayer(b);
        if(!b||!l||b.id!==receipt.boardId||l.id!==receipt.layerId||doc.regionSignature(b)!==receipt.signature||doc.boardWidth(b)!==receipt.w||doc.boardHeight(b)!==receipt.h||drawingTools.paneOneActiveButton!==receipt.tool||doc.regionSourceMode!==receipt.sourceMode)return false;
        if(checkControls&&(doc.wandTolerance!==receipt.tolerance||(receipt.action==="wand"&&(doc.regionContiguous!==receipt.contiguous||doc.regionOperation!==receipt.operation))))return false;
        if(receipt.action==="bucket"&&(drawingTools.activeStroke.opacity!==receipt.opacity||JSON.stringify([drawingTools.colorDraft.slots,drawingTools.colorDraft.activeSlot])!==receipt.inkSignature))return false;
        return true;
    }
    function startTiledRegion(action,x,y,baseRuns=null){
        const b=doc.selectedBoard,l=doc.selectedLayer(b);if(!b||!l||!["wand","bucket"].includes(action)||sampler.busy)return false;
        const w=doc.boardWidth(b),h=doc.boardHeight(b),sourceMode=doc.regionSourceMode,contiguous=action==="bucket"?true:doc.regionContiguous;
        const source=doc.regionSource(b,l,sourceMode);if(!source.ok){doc.notice=source.reason;return false;}
        const job=Sparse.beginWand(w,h,x,y,doc.wandTolerance,contiguous,{tileSize:512});
        if(!job||job.state==="refused"){doc.notice=job?.reason??"REGION SAMPLE REFUSED";return false;}
        const receipt={action:action,x:x,y:y,w:w,h:h,boardId:b.id,layerId:l.id,tool:drawingTools.paneOneActiveButton,
            signature:doc.regionSignature(b),sourceMode:sourceMode,includeGroups:source.groups,contiguous:contiguous,tolerance:doc.wandTolerance,operation:doc.regionOperation,
            baseRuns:doc.copy(baseRuns??doc.activeRegion?.runs??[]),opacity:drawingTools.activeStroke.opacity,color:drawingTools.colorDraft.selectedHex,erase:drawingTools.colorDraft.selectedAlpha===0,
            inkSignature:JSON.stringify([drawingTools.colorDraft.slots,drawingTools.colorDraft.activeSlot])};
        if(action==="wand")doc.wandWitness=null;
        regionJob={job:job,receipt:receipt,board:b,layers:source.layers,tiles:0};
        return requestRegionTile();
    }
    function requestRegionTile(){
        const active=regionJob;if(!active)return false;
        if(!tiledSourceValid(active.receipt)){cancelTiledRegion();doc.notice="REGION SOURCE CHANGED // NO PARTIAL MASK";return false;}
        if(active.job.state==="complete"){
            const result=Sparse.result(active.job),receipt=active.receipt;regionJob=null;sampleBinding=null;
            if(!result.ok){doc.notice=result.reason;return false;}
            return receipt.action==="bucket"?doc.commitTiledBucket(result,receipt.color,receipt.opacity,receipt.erase):doc.acceptTiledWand(result,receipt);
        }
        const tile=Sparse.nextTile(active.job);
        if(!tile){const reason=active.job.reason??"REGION TILE REFUSED";cancelTiledRegion();doc.notice=reason;return false;}
        const token=++sampleSequence;sampleBinding={action:"region-tile",token:token,tile:tile};
        doc.notice="SAMPLING ARTWORK // "+(active.tiles+1)+" TILES";
        if(!sampler.start(token,active.board,active.layers,tile.width,tile.height,active.receipt.includeGroups,tile.x,tile.y)){cancelTiledRegion();doc.notice="REGION TILE SAMPLE REFUSED";return false;}
        return true;
    }
    function acceptRegionTile(receipt,rgba,w,h){
        const active=regionJob;if(!active||!tiledSourceValid(active.receipt)){cancelTiledRegion();return false;}
        const tile=receipt.tile;if(w!==tile.width||h!==tile.height||rgba.length!==w*h*4){cancelTiledRegion();doc.notice="REGION TILE RECEIPT MISMATCH";return false;}
        const status=Sparse.acceptTile(active.job,tile,rgba);
        if(!status.ok){const reason=status.reason??"REGION TILE REFUSED";cancelTiledRegion();doc.notice=reason;return false;}
        active.tiles++;Qt.callLater(()=>{if(regionJob===active)requestRegionTile();});return true;
    }
    function restartTiledControls(){
        const active=regionJob;
        if(!active)return;
        const r=active.receipt;if(tiledSourceValid(r,true))return;
        if(r.action!=="wand"||!tiledSourceValid(r,false)){cancelTiledRegion();doc.notice="REGION SETTINGS CHANGED // TRY AGAIN";return;}
        cancelTiledRegion();startTiledRegion("wand",r.x,r.y,r.baseRuns);
    }
    Connections{
        target:view.doc
        function onRasterMarkRequested(receipt){view.startRaster(receipt);}
        function onPrintStrokeRequested(receipt){view.startPrintStroke(receipt);}
        function onTiledWandResampleRequested(witness){
            if(!view.wandActive)return;
            view.cancelTiledRegion();view.startTiledRegion("wand",witness.x,witness.y,witness.baseRuns);
        }
        function onWandToleranceChanged(){view.restartTiledControls();}
        function onRegionContiguousChanged(){view.restartTiledControls();}
        function onRegionOperationChanged(){view.restartTiledControls();}
        function onRegionSourceModeChanged(){view.cancelTiledRegion(true);}
        function onSelectedBoardChanged(){if(view.cameraOrbit&&!view.cameraReceiptValid(view.cameraOrbit))view.cancelCameraOrbit();const q=view.doc.pendingLasso;if(q?.shape&&(q.boardId!==view.doc.selectedId||q.layerId!==view.doc.selectedLayer(view.doc.selectedBoard)?.id))view.doc.pendingLasso=null;if(view.inlineText&&!view.inlineTextCommitting&&view.doc.selectedLayer(view.doc.selectedBoard)?.id!==view.inlineText.layerId)view.cancelInlineText();}
        function onSelectedIdChanged(){view.cancelCameraOrbit();if(view.doc.pendingLasso?.shape)view.doc.pendingLasso=null;view.cancelInlineText();view.cancelLayerSelection(true);view.cancelRightEye();view.cancelTiledRegion(true);view.cancelTransformCapture();view.cancelHit();view.cancelBlend();view.cancelMerge(false);view.cancelRaster(false);view.cancelPrintCapture();}
    }
    Connections{target:view.drawingTools;function onPaneOneActiveButtonChanged(){view.cancelCameraOrbit();if(view.cameraToolActive)view.drawingTools.setPaneMode(2,1);if(view.drawingTools.paneOneActiveButton!=="3:0")view.doc.endPerspectiveEdit();if(view.doc.pendingLasso?.shape)view.doc.pendingLasso=null;view.cancelInlineText();view.cancelRightEye();view.cancelTiledRegion(true);view.cancelTransformCapture();view.cancelHit();view.cancelBlend();view.cancelMerge(false);view.cancelRaster(false);view.cancelPrintCapture();if(view.drawingTools.paneOneActiveButton==="1:7")view.meshTransformSelection();}}
    property var rightEye:null
    property int rightEyeSerial:0
    readonly property bool rightEyeHeld:!!rightEye&&!rightEye.released
    function cancelRightEye(){rightEye=null;rightEyeFlash.stop();}
    function beginRightEye(p){
        const b=doc.selectedBoard,ink=drawingTools?.colorDraft,logical=logicalAt(p.x,p.y);
        if(cameraToolActive||selectActive&&doc.isPerspectiveLayer(doc.selectedLayer(b)))return false;
        if(!b||!ink||cameraOrbit||sampler.busy||doc.pendingStroke||doc.pendingLasso||doc.pendingGradient||doc.transformActive||regionJob||draggingBoard||logical.x<b.x||logical.y<b.y||logical.x>=b.x+doc.boardWidth(b)||logical.y>=b.y+doc.boardHeight(b))return false;
        cancelRightEye();cancelFlick();forceActiveFocus();
        const color=ink.selectedHex;
        rightEye={serial:++rightEyeSerial,boardId:b.id,tool:drawingTools.paneOneActiveButton,original:[parseInt(color.slice(1,3),16),parseInt(color.slice(3,5),16),parseInt(color.slice(5,7),16),ink.selectedAlpha],sampled:null,queued:null,last:null,released:false,point:p};
        updateRightEye(p);return true;
    }
    function updateRightEye(p){
        if(!rightEye||rightEye.released)return;
        const b=doc.selectedBoard,q=logicalAt(p.x,p.y),x=Math.floor(q.x-b.x),y=Math.floor(q.y-b.y);
        if(b.id!==rightEye.boardId||drawingTools.paneOneActiveButton!==rightEye.tool){cancelRightEye();return;}
        let next=Object.assign({},rightEye,{point:p});
        if(x>=0&&y>=0&&x<doc.boardWidth(b)&&y<doc.boardHeight(b)&&(!next.last||next.last.x!==x||next.last.y!==y)){
            next.last={x:x,y:y};next.queued=next.last;
        }
        rightEye=next;pumpRightEye();
    }
    function releaseRightEye(p){if(!rightEye)return;updateRightEye(p);if(!rightEye)return;rightEye=Object.assign({},rightEye,{released:true});pumpRightEye();}
    function pumpRightEye(){
        if(!rightEye||sampler.busy)return;
        if(rightEye.queued){
            const pos=rightEye.queued,serial=rightEye.serial;
            rightEye=Object.assign({},rightEye,{queued:null});
            if(samplePoint(pos.x,pos.y,serial))return;
        }
        if(rightEye.released&&!rightEye.committed){
            const rgba=rightEye.sampled;
            if(rgba){
                rightEye=Object.assign({},rightEye,{committed:true});
                drawingTools.colorDraft.sampleRgba(rgba[0],rgba[1],rgba[2],rgba[3]);
                // A completed right-gesture commits once, never invokes the I return
                // unless the operator was already using temporary I.
                drawingTools.finishTemporaryEyedropper();
                rightEyeFlash.restart();
            }else cancelRightEye();
        }
    }
    Timer{id:rightEyeFlash;interval:280;onTriggered:view.cancelRightEye()}
    SoulEyedropperPreview{
        parent:view;z:20;visible:!!view.rightEye
        x:Math.max(0,Math.min(view.width-width,(view.rightEye?.point.x??0)+15))
        y:Math.max(0,Math.min(view.height-height,(view.rightEye?.point.y??0)-height-10))
        original:view.rightEye?.original??null;sampled:view.rightEye?.sampled??null
        board:view.doc.selectedBoard;stars:view.guideStars
    }
    MouseArea{
        parent:view;z:19;anchors.fill:parent;acceptedButtons:Qt.RightButton;preventStealing:true
        enabled:!view.penTestActive&&!view.doc.transformActive
        cursorShape:view.rightEyeHeld?Qt.CrossCursor:Qt.ArrowCursor
        onPressed:mouse=>{if(mouse.source!==Qt.MouseEventNotSynthesized||!view.beginRightEye(Qt.point(mouse.x,mouse.y)))mouse.accepted=false;}
        onPositionChanged:mouse=>{if(pressed&&view.rightEyeHeld)view.updateRightEye(Qt.point(mouse.x,mouse.y));}
        onReleased:mouse=>view.releaseRightEye(Qt.point(mouse.x,mouse.y))
        onCanceled:view.cancelRightEye()
    }
    // Mouse-only middle click is a local chronological Undo. A movement
    // beyond native drag slop commits the gesture to pan, never Undo.
    property bool middleGestureAllowed:true
    function middleGestureReady(){
        return middleGestureAllowed&&!penTestActive&&!tabletInkContact&&!!doc.selectedBoard&&!doc.transformDraft&&
            !doc.pendingStroke&&!doc.pendingRaster&&!doc.pendingLasso&&!doc.pendingGradient&&!doc.pendingBlend&&
            !draggingBoard&&!brushSizingActive&&!cameraOrbit&&!rightEyeHeld&&!sampleBinding&&!regionJob&&!hitJob&&!mergeJob&&!rasterJob&&
            !sampler.busy&&!Shortcuts.protectedEditorFocus(view.Window.window?.activeFocusItem);
    }
    function middleInsideBoard(px,py){
        const b=doc.selectedBoard;if(!b)return false;
        const p=logicalAt(px,py);
        return p.x>=b.x&&p.y>=b.y&&p.x<b.x+doc.boardWidth(b)&&p.y<b.y+doc.boardHeight(b);
    }
    MouseArea{
        id:middleMouse
        objectName:"soulCanvasMiddleGesture"
        parent:view;z:19;anchors.fill:parent
        acceptedButtons:Qt.MiddleButton;preventStealing:true
        enabled:view.middleGestureAllowed&&!view.penTestActive&&!view.doc.transformActive
        property bool panning:false
        property point start:Qt.point(0,0)
        property point origin:Qt.point(0,0)
        property string boardId:""
        property bool undoCandidate:false
        readonly property real dragSlop:6
        cursorShape:panning?Qt.ClosedHandCursor:Qt.ArrowCursor
        function track(x,y){
            if(!panning&&Math.hypot(x-start.x,y-start.y)>=dragSlop){panning=true;undoCandidate=false;}
            if(panning){
                const p=view.inverseScreenDelta(x-start.x,y-start.y);
                view.setPan((origin.x-p.x)/view.zoom,(origin.y-p.y)/view.zoom);
            }
        }
        onPressed:mouse=>{
            if(mouse.source!==Qt.MouseEventNotSynthesized||mouse.modifiers!==Qt.NoModifier||mouse.buttons!==Qt.MiddleButton||!view.middleGestureReady()){mouse.accepted=false;return;}
            view.cancelFlick();panning=false;boardId=view.doc.selectedId;
            start=Qt.point(mouse.x,mouse.y);origin=Qt.point(view.contentX,view.contentY);
            undoCandidate=view.middleInsideBoard(mouse.x,mouse.y);
        }
        onPositionChanged:mouse=>{if(pressed&&boardId===view.doc.selectedId&&view.middleGestureReady())track(mouse.x,mouse.y);else if(pressed)undoCandidate=false;}
        onReleased:mouse=>{
            if(boardId===view.doc.selectedId&&view.middleGestureReady()){
                track(mouse.x,mouse.y);
                if(undoCandidate&&!panning&&view.middleInsideBoard(mouse.x,mouse.y)){view.forceActiveFocus();view.undoEdit();}
            }
            panning=false;undoCandidate=false;boardId="";
        }
        onCanceled:{panning=false;undoCandidate=false;boardId="";}
    }
    function sampleArtwork(host,p){
        const b=doc.selectedBoard;if(!b||host.modelData!==b.id)return false;
        const q=strokeAt(host,p);return samplePoint(Math.floor(q.x),Math.floor(q.y),0);
    }
    function samplePoint(x,y,rightSerial=0){
        const b=doc.selectedBoard;if(!b)return false;if(regionJob)cancelTiledRegion();if(sampler.busy)return false;
        const w=doc.boardWidth(b),h=doc.boardHeight(b);
        if(x<0||y<0||x>=w||y>=h)return false;
        const token=++sampleSequence;const activeLayer=doc.selectedLayer(b);
        const action=rightSerial!==0||eyedropperActive?"eyedropper":wandActive?"wand":"bucket";
        if(action==="bucket"&&doc.activeRegion)return doc.bucket(null,w,h,x,y,drawingTools.colorDraft.selectedHex,drawingTools.activeStroke.opacity,drawingTools.colorDraft.selectedAlpha===0);
        const sourceMode=action==="eyedropper"?"visible":doc.regionSourceMode,source=doc.regionSource(b,activeLayer,sourceMode);
        if(!source.ok||!source.layers.length){doc.notice=source.reason??"CHOOSE A LAYER";return false;}
        const tile=action==="eyedropper"?Sample.pointTile(w,h,x,y):Sample.fullRegion(w,h);
        if(!tile){if(action==="eyedropper"){doc.notice="POINT SAMPLE INVALID";return false;}return startTiledRegion(action,x,y);}
        sampleBinding={action:action,rightSerial:rightSerial,opacity:drawingTools.activeStroke.opacity,layerId:activeLayer?.id,sourceMode:sourceMode,token:token,boardId:b.id,signature:JSON.stringify([doc.layerList(b),b.layerFolders,b.assetSources]),width:w,height:h,tile:tile,inkSignature:JSON.stringify([drawingTools.colorDraft.slots,drawingTools.colorDraft.activeSlot]),x:x,y:y,tool:drawingTools.paneOneActiveButton};
        doc.notice="";if(!sampler.start(token,b,source.layers,tile.width,tile.height,source.groups,tile.x,tile.y)){sampleBinding=null;doc.notice="ARTWORK SAMPLE REFUSED";return false;}return true;
    }
    SoulArtworkSampler{
        id:sampler;parent:view
        onCompleted:(token,rgba,w,h)=>{
            const receipt=view.sampleBinding;view.sampleBinding=null;
            if(receipt?.rightSerial){
                const state=view.rightEye;
                if(!state||state.serial!==receipt.rightSerial)return;
                if(receipt.token!==token||state.boardId!==view.doc.selectedId||state.tool!==view.drawingTools.paneOneActiveButton||view.doc.selectedLayer(view.doc.selectedBoard)?.id!==receipt.layerId||JSON.stringify([view.drawingTools.colorDraft.slots,view.drawingTools.colorDraft.activeSlot])!==receipt.inkSignature||JSON.stringify([view.doc.layerList(view.doc.selectedBoard),view.doc.selectedBoard.layerFolders,view.doc.selectedBoard.assetSources])!==receipt.signature||view.doc.boardWidth(view.doc.selectedBoard)!==receipt.width||view.doc.boardHeight(view.doc.selectedBoard)!==receipt.height){view.cancelRightEye();return;}
                const i=Sample.pixelIndex(receipt.tile,rgba,w,h);
                if(i>=0)view.rightEye=Object.assign({},state,{sampled:rgba.slice(i,i+4)});
                view.pumpRightEye();return;
            }
            if(receipt?.action==="layer-selection-tile"&&receipt.token===token){view.acceptLayerSelectionTile(receipt,rgba,w,h);return;}
            if(receipt?.action==="region-tile"&&receipt.token===token){view.acceptRegionTile(receipt,rgba,w,h);return;}
            if(receipt?.action==="print-coverage"&&receipt.token===token){view.acceptPrintCoverage(receipt.receipt,rgba,w,h);return;}
            if(receipt?.action==="raster-tile"&&receipt.token===token){view.acceptRasterTile(receipt,rgba,w,h);return;}
            if(receipt?.action==="merge-tile"&&receipt.token===token){view.acceptMergeTile(receipt.tile,rgba,w,h);return;}
            if(receipt?.action==="blend-brush"&&receipt.token===token){view.doc.acceptBlendSample(receipt.receipt,rgba,w,h);return;}
            if(receipt?.action==="select-hit"&&receipt.token===token){view.acceptHit(rgba,w,h);return;}
            if(receipt?.action==="selection-capture"&&receipt.token===token){if(receipt.receipt.kind==="multi-transform")view.acceptMultiTransformSample(receipt,rgba,w,h);else view.doc.acceptClipboardCapture(receipt.receipt,rgba,w,h);return;}
            if(!receipt||receipt.token!==token||view.doc.selectedId!==receipt.boardId||view.drawingTools.paneOneActiveButton!==receipt.tool||view.doc.selectedLayer(view.doc.selectedBoard)?.id!==receipt.layerId||(receipt.action!=="eyedropper"&&view.doc.regionSourceMode!==receipt.sourceMode)||(receipt.action==="bucket"&&view.drawingTools.activeStroke.opacity!==receipt.opacity)||JSON.stringify([view.doc.layerList(view.doc.selectedBoard),view.doc.selectedBoard.layerFolders,view.doc.selectedBoard.assetSources])!==receipt.signature||view.doc.boardWidth(view.doc.selectedBoard)!==receipt.width||view.doc.boardHeight(view.doc.selectedBoard)!==receipt.height||JSON.stringify([view.drawingTools.colorDraft.slots,view.drawingTools.colorDraft.activeSlot])!==receipt.inkSignature)return;
            if(w!==receipt.tile.width||h!==receipt.tile.height||rgba.length!==w*h*4){view.doc.notice="ARTWORK SAMPLE RECEIPT MISMATCH";return;}
            if(receipt.action==="wand")view.doc.acceptWand(rgba,w,h,receipt.x,receipt.y);
            else if(receipt.action==="bucket")view.doc.bucket(rgba,w,h,receipt.x,receipt.y,view.drawingTools.colorDraft.selectedHex,receipt.opacity,view.drawingTools.colorDraft.selectedAlpha===0);
            else {const i=Sample.pixelIndex(receipt.tile,rgba,w,h);if(i<0){view.doc.notice="POINT SAMPLE RECEIPT MISMATCH";return;}if(view.drawingTools.colorDraft.sampleRgba(rgba[i],rgba[i+1],rgba[i+2],rgba[i+3]))view.drawingTools.finishTemporaryEyedropper();}
        }
        onRefused:(token,reason)=>{if(view.sampleBinding?.token===token){if(view.sampleBinding.rightSerial){view.sampleBinding=null;view.pumpRightEye();return;}const layerSelection=view.sampleBinding.action==="layer-selection-tile",tiled=view.sampleBinding.action==="region-tile",hit=view.sampleBinding.action==="select-hit",merge=view.sampleBinding.action==="merge-tile",raster=view.sampleBinding.action==="raster-tile",print=view.sampleBinding.action==="print-coverage";view.sampleBinding=null;if(layerSelection)view.cancelLayerSelection();if(print)view.doc.cancelPrintStroke();if(tiled)view.cancelTiledRegion();if(hit)view.cancelHit();if(merge)view.cancelMerge(false);if(raster)view.cancelRaster(false);view.doc.notice=reason;if(merge)view.showMergeFeedback();}}
    }
    GohuText{objectName:"soulArtworkOperationNotice";parent:view;z:7;visible:((view.mergeFeedback!==""&&view.mergeFeedback===view.doc.notice)||(/^PIXEL .+ REQUIRES RASTER OR ARTWORK LAYER$/.test(view.doc.notice)&&view.drawingTools?.paneOneActiveButton)||view.eyedropperActive||view.regionActive||view.textActive||view.selectActive||view.doc.transformDraft||view.doc.rowSelectionIds.length>1&&view.doc.activeRegion||view.blendActive||view.mergeJob||view.rasterJob||view.doc.pendingPrint||!!view.doc.printMark()||view.sampleBinding?.action==="selection-capture")&&view.doc.notice!=="";anchors.left:parent.left;anchors.top:parent.top;anchors.margins:4;text:view.doc.notice;color:Colors.yellow;font.pixelSize:10}
    readonly property bool handActive:drawingTools?.paneOneActiveButton==="3:6"
    readonly property bool blendActive:drawingTools?.paneOneActiveButton==="1:6"
    readonly property bool meshToolActive:drawingTools?.paneOneActiveButton==="1:7"
    readonly property string pendingTool:""
    GohuText{parent:view;z:7;visible:view.pendingTool!=="";anchors.left:parent.left;anchors.top:parent.top;anchors.margins:4;text:view.pendingTool+" // NOT YET AVAILABLE";color:Colors.yellow;font.pixelSize:10}
    function strokeAt(host,p){return Qt.point((host.x-host.docLeft+p.x)/paintZoom,(host.y-host.docTop+p.y)/paintZoom);}
    function selectSnapMode(mode){if(cameraOrbit)return false;if(!drawingTools||!doc||doc.pendingStroke||doc.pendingGradient||doc.pendingLasso||doc.pendingRaster||doc.pendingBlend||doc.transformActive)return false;return drawingTools.selectSnapMode(mode);}
    function beginPerspectiveEdit(id){if(!doc.beginPerspectiveEdit(id))return false;if(!drawingTools.paneButtonOpen(3,0))drawingTools.togglePaneButton(3,0);drawingTools.setPaneMode(2,1);cancelFlick();forceActiveFocus();return true;}
    function endPerspectiveEdit(){const ended=doc.endPerspectiveEdit();if(ended)forceActiveFocus();return ended;}
    function snapSpec(board,preview=false){if(!board)return null;if(preview&&cameraOrbit?.kind==="advanced"&&cameraOrbit.boardId===board.id)return Object.assign({mode:10},cameraOrbit.value);return drawingTools?.snapGrid.mode===11?doc.classicPerspectiveSpec(board):drawingTools?.snapSpec?.(board.id,preview)??null;}
    property var cameraOrbit:null
    readonly property var cameraTarget:{
        const b=doc?.selectedBoard,l=doc?.selectedLayer(b),stage=doc?.perspectiveStage(b,l);
        if(stage)return {kind:"scene",boardId:b.id,selectedId:l.id,stageId:stage.id,name:stage.name,editable:!doc.layerLocked(b,l)&&!doc.layerLocked(b,stage),record:stage.perspective3d};
        const rig=drawingTools?.perspectiveRig;if(b&&drawingTools?.snapGrid.mode===10&&rig)return {kind:"advanced",boardId:b.id,stageId:String(rig.id),name:"Advanced 3D Grid "+rig.id,editable:true,record:rig};
        return null;
    }
    // Scene-only visibility of the already composed artwork. This is
    // presentation, never a layer visibility edit or export setting.
    property bool sceneArtworkVisible:true
    readonly property bool sceneEditActive:!!doc.perspectiveEditing||cameraToolActive&&cameraTarget?.kind==="scene"
    onSceneEditActiveChanged:if(!sceneEditActive)sceneArtworkVisible=true
    function toggleSceneArtwork(){if(!sceneEditActive)return false;sceneArtworkVisible=!sceneArtworkVisible;return true}
    function editCameraView(action,id=0){return cameraReady()&&!cameraOrbit&&cameraTarget?.kind==="scene"?doc.editPerspectiveCameraView(action,id):0}
    readonly property var cameraReadback:cameraOrbit?.value??cameraTarget?.record??null
    function cameraReceiptValid(q){
        const t=cameraTarget;return !!q&&!!t&&cameraToolActive&&t.editable&&t.kind===q.kind&&t.boardId===q.boardId&&t.stageId===q.stageId&&t.selectedId===q.selectedId&&Object.keys(Object.assign({},q.expected,t.record)).every(k=>JSON.stringify(q.expected[k])===JSON.stringify(t.record[k]));
    }
    function cameraReady(){return cameraToolActive&&!!cameraTarget?.editable&&!penTestActive&&!drawingTools.snapCalibration&&!doc.pendingStroke&&!doc.pendingRaster&&!doc.pendingLasso&&!doc.pendingGradient&&!doc.pendingBlend&&!doc.transformActive&&!draggingBoard&&!rightEyeHeld&&!regionJob&&!rasterJob&&!mergeJob&&!sampleBinding;}
    function beginCameraOrbit(p,kind="orbit"){
        if(!cameraReady()||!middleInsideBoard(p.x,p.y))return false;
        cancelFlick();forceActiveFocus();if(!cameraReady())return false;const t=cameraTarget,expected=doc.copy(t.record);
        cameraOrbit={kind:t.kind,boardId:t.boardId,selectedId:t.selectedId,stageId:t.stageId,expected:expected,value:expected,start:[p.x,p.y],gesture:kind};return true;
    }
    function updateCameraOrbit(p){
        const q=cameraOrbit;if(!cameraReceiptValid(q)){cancelCameraOrbit();return false;}
        const next=doc.copy(q.expected),dx=p.x-q.start[0],dy=p.y-q.start[1];
        if(q.gesture==="pan"){
            if(Math.hypot(dx,dy)<.5){cameraOrbit=Object.assign({},q,{value:next});return true;}
            const b=doc.selectedBoard,cam=Snap.perspectiveCamera(Object.assign({},q.expected,{objectScale:q.expected.scale??1}),doc.boardWidth(b),doc.boardHeight(b));if(!cam)return false;
            const delta=inverseScreenDelta(dx,dy),factor=cam.distance/(cam.focal*zoom),bounded=n=>Math.max(-16,Math.min(16,Math.round(n*1000)/1000));
            next.panRight=bounded((q.expected.panRight??0)-delta.x*factor);next.panUp=bounded((q.expected.panUp??0)+delta.y*factor);
        }else{
            next.yaw=((Math.round(q.expected.yaw+dx*.45)+180)%360+360)%360-180;
            next.pitch=Math.max(-89,Math.min(89,Math.round(q.expected.pitch-dy*.45)));
        }
        cameraOrbit=Object.assign({},q,{value:next});return true;
    }
    function cancelCameraOrbit(){if(!cameraOrbit)return false;cameraOrbit=null;return true;}
    function commitCamera(q){
        if(!cameraReceiptValid(q))return false;
        if(Object.keys(Object.assign({},q.expected,q.value)).every(k=>JSON.stringify(q.expected[k])===JSON.stringify(q.value[k])))return true;
        return q.kind==="scene"?doc.setPerspectiveCamera(q.boardId,q.selectedId,q.stageId,q.expected,q.value):drawingTools.setPerspectiveCameraRig(q.expected,q.value);
    }
    function finishCameraOrbit(p){if(!updateCameraOrbit(p))return false;const q=cameraOrbit;cameraOrbit=null;return commitCamera(q);}
    function setCameraToolValue(key,value){
        if(!cameraReady()||cameraOrbit||!["yaw","pitch","roll","fov","distance","panRight","panUp"].includes(key)||!Number.isFinite(value))return false;
        const t=cameraTarget,expected=doc.copy(t.record),next=doc.copy(expected);if(key.startsWith("pan")){next.panRight=next.panRight??0;next.panUp=next.panUp??0;next[key]=Math.round(value*1000)/1000;}else next[key]=Math.round(value);return commitCamera(Object.assign({},t,{expected:expected,value:next}));
    }
    function resetCameraTool(){
        if(!cameraReady()||cameraOrbit)return false;const t=cameraTarget,expected=doc.copy(t.record),next=doc.copy(expected);
        const defaults=t.kind==="scene"?doc.defaultPerspectiveCameraPose():drawingTools.defaultPerspectiveCameraPose();for(const k of ["yaw","pitch","roll","fov","distance"])next[k]=defaults[k];delete next.panRight;delete next.panUp;
        return commitCamera(Object.assign({},t,{expected:expected,value:next}));
    }
    MouseArea{
        objectName:"soulPerspectiveCameraOrbit";parent:view;anchors.fill:parent;z:21
        visible:view.cameraToolActive;enabled:visible&&!view.drawingTools?.snapCalibration
        acceptedButtons:Qt.LeftButton|Qt.RightButton;preventStealing:true;cursorShape:pressed&&view.cameraOrbit?Qt.ClosedHandCursor:Qt.OpenHandCursor
        onPressed:m=>{if(!view.beginCameraOrbit(Qt.point(m.x,m.y),m.button===Qt.RightButton?"pan":"orbit")){if(view.middleInsideBoard(m.x,m.y)){m.accepted=true;view.doc.notice="CAMERA // SELECT AN UNLOCKED 3D SCENE OR ADVANCED GRID";}else m.accepted=false;}}
        onPositionChanged:m=>{if(pressed&&view.cameraOrbit)view.updateCameraOrbit(Qt.point(m.x,m.y));}
        onReleased:m=>{if(view.cameraOrbit)view.finishCameraOrbit(Qt.point(m.x,m.y));}
        onCanceled:view.cancelCameraOrbit()
    }
    property var snapStrokeContext:null
    property var pressureResponse:null
    function startInk(host,p,penPoint=null,straight=false,defer=false){
        if(rightEyeHeld||drawingTools?.snapCalibration)return false;
        const q=strokeAt(host,p);cancelFlick();forceActiveFocus();
        const stroke=drawingTools.activeStroke;
        const spec=drawingTool!=="pixel"&&drawingTool!=="figure"&&!(drawingTool==="line"&&drawingTools.measurementDraft.angleLock)?snapSpec(host.board,false):null;
        const ruler=drawingTool!=="pixel"&&drawingTool!=="figure"&&!(drawingTool==="line"&&drawingTools.measurementDraft.angleLock)?doc.rulerFrameTarget(host.board):null;
        const context=ruler?RulerFrame.context(ruler.rulerFrame,[q.x,q.y],doc.boardWidth(host.board),doc.boardHeight(host.board)):Snap.begin(spec,[q.x,q.y],doc.boardWidth(host.board),doc.boardHeight(host.board));
        const point=context?.point??[q.x,q.y];
        const print=doc.printMark(doc.selectedBoard);if(print&&printArchive?.busy){doc.notice="PRINT STROKE OWNER BUSY";return false;}const intent=print&&drawingTools.colorDraft.selectedAlpha>0?drawingTools.colorDraft.cmykValues(doc.selectedId):null,printInk=intent?["c","m","y","k"].map(k=>Math.round(intent[k]*255/100)):null;
        const layer=doc.selectedLayer(doc.selectedBoard),response=!print&&layer?.storageType!=="coverage1"&&Pressure.supported(drawingTool)?penProfile?.capture(penPoint):null;
        const pressure=response?penProfile.sample(penPoint,response):null;
        const started=doc.beginStroke(point[0],point[1],drawingTools.colorDraft.selectedHex,stroke.thickness,stroke.opacity,drawingTool,drawingTool==="figure"?drawingTools.figureSettings():null,drawingTool==="stamp"?drawingTools.stampSettings():null,drawingTools.colorDraft.selectedAlpha===0,drawingTool==="brush"?drawingTools.brushSettings():null,straight,drawingTools.antiAliasAvailable?.(drawingTools.activeStrokeKey,doc.selectedLayer(doc.selectedBoard))===true?drawingTools.antiAliasFor(drawingTools.activeStrokeKey):true,context===null&&drawingTools.stabilizerAvailable?.(drawingTools.activeStrokeKey)===true?drawingTools.stabilizerFor(drawingTools.activeStrokeKey):0,drawingTools.softEdgeAvailable?.(drawingTools.activeStrokeKey,doc.selectedLayer(doc.selectedBoard))===true?drawingTools.softEdgeFor(drawingTools.activeStrokeKey):null,printInk,pressure,defer);
        snapStrokeContext=started?context:null;pressureResponse=started?response:null;return started;
    }
    function addInk(host,p,penPoint=null,defer=false){
        const q=strokeAt(host,p),mark=(defer&&doc.deferredStroke?doc.deferredStroke:doc.pendingStroke)?.mark;
        if(mark?.tool==="line"&&drawingTools.measurementDraft.angleLock){const endpoint=drawingTools.measurementDraft.constrained(mark.points[0],q.x,q.y,doc.boardWidth(host.board),doc.boardHeight(host.board));doc.appendStroke(endpoint[0],endpoint[1],null,defer);}
        else{const projected=Snap.projectPath(snapStrokeContext,[q.x,q.y]),prior=mark?.pressure?.[mark.pressure.length-1],force=pressureResponse?penProfile.sample(penPoint,pressureResponse):null;for(let i=0;i<projected.length;i++){const point=projected[i],sample=prior&&force?Pressure.mix(prior,force,(i+1)/projected.length):null;doc.appendStroke(point[0],point[1],sample,defer);}}
    }
    Connections{target:view.doc
        function onPendingStrokeChanged(){if(!view.doc.pendingStroke&&!view.doc.deferredStroke){view.snapStrokeContext=null;view.pressureResponse=null;}}
        function onSelectedIdChanged(){if(view.drawingTools?.snapCalibration?.boardId!==view.doc.selectedId)view.drawingTools?.cancelSnapCalibration?.();view.snapStrokeContext=null;}
    }
    // Capture calibration before any board grip, pan or drawing handler.
    // The selected canvas and inverse view transform alone define the point.
    MouseArea{
        id:snapCapture;objectName:"soulSnapCalibrationCapture";parent:view;anchors.fill:parent;z:22
        enabled:!!view.drawingTools?.snapCalibration;visible:enabled
        hoverEnabled:true;acceptedButtons:Qt.LeftButton;preventStealing:true;cursorShape:Qt.CrossCursor
        property bool pressAdmitted:false
        property string pressedTarget:""
        function update(x,y){
            const b=view.doc.selectedBoard;if(!b)return false;
            const p=view.logicalAt(x,y);
            if(view.drawingTools.snapCalibration?.mode===11){
                const target=view.middleInsideBoard(x,y)?view.doc.pickPerspectiveLayer(b,[p.x-b.x,p.y-b.y],5/Math.max(.05,view.zoom),true):null;
                return view.drawingTools.updateClassicSnapTarget(b.id,target?.id??"");
            }
            return view.drawingTools.updateSnapCalibration(b.id,p.x-b.x,p.y-b.y,view.doc.boardWidth(b),view.doc.boardHeight(b));
        }
        onPositionChanged:mouse=>update(mouse.x,mouse.y)
        onPressed:mouse=>{view.cancelFlick();view.forceActiveFocus();pressAdmitted=update(mouse.x,mouse.y);pressedTarget=view.drawingTools.snapCalibration?.mode===11?view.drawingTools.snapCalibration.value??"":"";mouse.accepted=true;}
        onReleased:mouse=>{const admitted=update(mouse.x,mouse.y),q=view.drawingTools.snapCalibration;
            if(pressAdmitted&&admitted){if(q?.mode===11){if(q.value===pressedTarget&&view.doc.setClassicPerspectiveTarget(q.value))view.drawingTools.cancelSnapCalibration();}else view.drawingTools.commitSnapCalibration(view.doc.selectedId);}
            pressAdmitted=false;pressedTarget="";mouse.accepted=true;}

        onDoubleClicked:mouse=>{
            const board=view.doc.selectedBoard;
            if((view.drawingTools?.snapCalibration?.mode!==8||view.drawingTools.snapCalibration.kind!=="straight")||!board){mouse.accepted=false;return;}
            update(mouse.x,mouse.y);pressAdmitted=false;
            view.drawingTools.finishSnapPerspective(board.id,view.doc.boardWidth(board),view.doc.boardHeight(board));
            mouse.accepted=true;
        }
        onCanceled:{pressAdmitted=false;pressedTarget="";}
        onWheel:wheel=>{wheel.accepted=true;}
    }
    // The page Canvas clips all guide lines and artwork. Off-page reference
    // dots alone are drawn in viewport coordinates, so the user can place
    // real logical anchors in the workspace margins and find them on zoom.
    Item {
        id:snapOffpage;objectName:"soulSnapOffpageOverlay";parent:view;anchors.fill:parent;z:21;enabled:false;clip:true
        readonly property var board:view.doc.selectedBoard
        readonly property var spec:board?view.snapSpec(board,true):null
        readonly property var points:{
            if(!spec)return [];
            let points=Snap.anchorPoints(spec).map(p=>({point:p,computed:false}));
            if(spec.mode===6&&board){
                const w=view.doc.boardWidth(board),h=view.doc.boardHeight(board),vp=Snap.vanishingIntersection(spec.points,w,h);
                if(vp)points=points.concat([{point:[vp[0]/w,vp[1]/h],computed:true}]);
            }
            return points.filter(a=>a.point[0]<0||a.point[0]>1||a.point[1]<0||a.point[1]>1);
        }
        Repeater {
            model:snapOffpage.points
            Item {
                id:anchor
                required property var modelData
                required property int index
                objectName:"soulSnapOffpageAnchor_"+index
                enabled:false;width:modelData.computed?7:8;height:width
                readonly property bool computed:modelData.computed
                readonly property color color:computed?(view.drawingTools?.snapCalibration?Colors.orange:Colors.cyan):Colors.magenta
                readonly property point screenPoint:snapOffpage.board?view.screenAt(snapOffpage.board.x+modelData.point[0]*view.doc.boardWidth(snapOffpage.board),snapOffpage.board.y+modelData.point[1]*view.doc.boardHeight(snapOffpage.board)):Qt.point(-100,-100)
                x:screenPoint.x-width/2;y:screenPoint.y-height/2
                // A calculated intersection is not a user-placed reference.
                Rectangle{anchors.fill:parent;visible:anchor.computed;radius:width/2;color:anchor.color}
                Canvas{
                    anchors.fill:parent;visible:!anchor.computed;renderTarget:Canvas.Image
                    onAvailableChanged:if(available)requestPaint()
                    onWidthChanged:requestPaint();onHeightChanged:requestPaint()
                    onPaint:{const c=getContext("2d");c.reset();c.clearRect(0,0,width,height);if(visible)PickerIcons.fillSolarStar(c,width/2,height/2,width/2,anchor.color)}
                }
            }
        }
    }
    GohuText{
        objectName:"soulSnapCalibrationCue";parent:view;z:23;visible:!!view.drawingTools?.snapCalibration
        anchors.horizontalCenter:parent.horizontalCenter;anchors.top:parent.top;anchors.topMargin:5
        width:Math.min(parent.width-6,implicitWidth);text:{
            const q=view.drawingTools?.snapCalibration;
            if(!q)return "";
            const stage=q.points?.length??0;
            if(q.mode===5)return (stage===0?"CLICK CIRCLE CENTER":"CLICK RADIUS / RING SPACING")+" · ESC CANCEL";
            if(q.mode===6)return "CLICK "+["FIRST LINE START","FIRST LINE END","SECOND LINE START","SECOND LINE END"][stage]+" · "+(stage+1)+"/4"+(stage===3&&!q.ready&&q.hover?" · DISTINCT LINE END REQUIRED":"")+" · ESC CANCEL";
            if(q.mode===7)return "CLICK ARC POINT "+(stage+1)+" / 3"+(stage===2&&!q.ready?" · NON-COLLINEAR POINT REQUIRED":"")+" · ESC CANCEL";
            if(q.mode===8&&q.kind!=="straight"){
                const names=["LEFT POLE","RIGHT POLE","TOP POLE","BOTTOM POLE","CENTER VANISHING POINT"];
                return "CLICK "+names[stage]+" · "+(stage+1)+"/"+q.count+(!q.ready&&stage>=3&&q.hover?" · VALID DISTINCT CROSSING AXES REQUIRED":"")+" · ESC CANCEL";
            }
            if(q.mode===8)return stage>=Snap.MAX_PERSPECTIVE_POINTS?"POINT LIMIT · DOUBLE CLICK FINISH · ESC CANCEL":"CLICK VANISHING POINT "+(stage+1)+" · DOUBLE CLICK FINISH · ESC CANCEL";
            if(q.mode===10)return "CLICK 3D GRID ORIGIN · ESC CANCEL";
            if(q.mode===11){const l=view.doc.classicPerspectiveTargetChoices().find(l=>l.id===q.value);return "CLICK 3D SNAP OBJECT"+(l?" · "+l.name:"")+" · ESC CANCEL";}
            if(q.mode===9)return "CLICK ROOM HORIZON / VANISHING POINT · ESC CANCEL";
            return "MOVE GUIDES · LEFT CLICK LOCK · ESC CANCEL";
        }
        color:Colors.orange;font.pixelSize:10;horizontalAlignment:Text.AlignHCenter;elide:Text.ElideRight
    }
    // Perspective variants share the stable Point slot. Selecting a variant
    // never overwrites another saved calibration; star remains the only
    // calibration entry point and Escape discards staged coordinates.
    Row {
        parent:view;z:24;anchors.horizontalCenter:parent.horizontalCenter;anchors.top:parent.top;anchors.topMargin:22;spacing:3
        visible:view.drawingTools?.snapCalibration?.mode===8
        Repeater {
            model:[{id:"straight",label:"POINT",name:"Straight vanishing points"},{id:"four",label:"4 CURVE",name:"Four-point curvilinear perspective"},{id:"five",label:"5 CURVE",name:"Five-point curvilinear perspective"}]
            ModeButton {
                required property var modelData
                objectName:"soulSnapPerspectiveKind_"+modelData.id;width:72;height:22;textOnly:true;bordered:true
                labelText:modelData.label;labelFontSize:9;Accessible.name:modelData.name;selected:view.drawingTools?.snapGrid.perspectiveKind===modelData.id
                onTriggered:view.drawingTools.selectSnapPerspectiveKind(modelData.id)
            }
        }
    }
    property bool syncingCamera:false
    property bool viewportReady:false
    property bool componentReady:false
    property bool initialCenterPending:false
    property real observedWidth:0
    property real observedHeight:0
    property var resizeAnchor:null
    property string draggingBoard:""
    readonly property var workspaceBackground:drawingTools?.workspaceBackground??({mode:"grid"})
    property bool displayGrid:false
    property int gridSpacing:16
    property bool pixelGrid:true
    // Keep every line registered to an integer document-pixel boundary.
    // At dense zoom levels, display power-of-two major divisions instead
    // of hiding the grid or replacing it with screen-space decoration.
    readonly property int gridDisplayPitch:{
        const base=pixelGrid?1:Math.max(1,gridSpacing);
        const z=paintZoom, minimum=pixelGrid?6:4;
        if(!Number.isFinite(z)||z<=0)return base;
        return base*Math.pow(2,Math.max(0,Math.ceil(Math.log2(minimum/(base*z)))));
    }
    property bool selectionBorderVisible:true
    property bool canvasBorderVisible:true
    readonly property real zoom:doc.zoom
    readonly property int viewRotation:doc.cameraRotation
    readonly property bool viewMirrorY:doc.cameraMirrorY
    readonly property bool viewMirrorX:doc.cameraMirrorX
    // A zoom/restore changes scale and two scroll coordinates together. Never
    // let the visible board loaders observe the intermediate out-of-view
    // geometry (especially distant canvases), which would retire their image
    // and Canvas backing stores while the logical selection stays valid.
    property var paintCamera:({zoom:1,x:0,y:0,ox:0,oy:0,w:0,h:0,rotation:0,mirrorY:false,mirrorX:false})
    readonly property real paintZoom:paintCamera.zoom
    readonly property var renderBounds:ViewGeometry.bounds(paintCamera.w,paintCamera.h,paintCamera.rotation)
    readonly property real renderWidth:Math.max(0,renderBounds.width)
    readonly property real renderHeight:Math.max(0,renderBounds.height)
    readonly property real renderLeft:(paintCamera.w-renderWidth)/2
    readonly property real renderTop:(paintCamera.h-renderHeight)/2
    function publishPaintCamera(force=false){
        if(!force&&(syncingCamera||doc.switchingCamera||resizeAnchor))return;
        const next={zoom:zoom,x:contentX,y:contentY,ox:originScreenX,oy:originScreenY,w:width,h:height,rotation:viewRotation,mirrorY:viewMirrorY,mirrorX:viewMirrorX};
        const prev=paintCamera;
        if(Object.keys(next).some(k=>next[k]!==prev[k]))paintCamera=next;
    }
    readonly property var guideStars:astro.stars
    readonly property var guideBodies:astro.receiptKey===astro.key?astro.bodies:[]
    readonly property var guideIss:astro.issReceipt
    readonly property string guideExpectedKey:astro.key
    readonly property string guideReceiptKey:astro.receiptKey
    readonly property string guideCurrentKey:astro.key
    readonly property var guideResolvedObserver:astro.resolvedGuide
    readonly property string guideSampledUtc:astro.sampledUtc
    readonly property real worldWidth:doc.documentWidth*zoom
    readonly property real worldHeight:doc.documentHeight*zoom
    readonly property real originScreenX:Math.max(0,(width-worldWidth)/2)
    readonly property real originScreenY:Math.max(0,(height-worldHeight)/2)
    readonly property real gridStep:Math.pow(2,Math.floor(Math.log2(64/paintZoom)))
    readonly property real gridPixels:gridStep*paintZoom
    readonly property real firstGridX:Math.floor((paintCamera.x+renderLeft-paintCamera.ox)/gridPixels)*gridPixels
    readonly property real firstGridY:Math.floor((paintCamera.y+renderTop-paintCamera.oy)/gridPixels)*gridPixels
    contentWidth:Math.max(width,worldWidth);contentHeight:Math.max(height,worldHeight)
    flickableDirection:Flickable.HorizontalAndVerticalFlick
    boundsBehavior:Flickable.StopAtBounds;clip:true
    interactive:viewRotation===0&&!viewMirrorY&&!viewMirrorX&&!doc.transformActive&&!view.blendActive&&!view.tabletInkContact
    activeFocusOnTab:true
    function clamp(value,max){return Math.max(0,Math.min(value,Math.max(0,max)));}
    function inverseScreen(px,py){return ViewGeometry.fromScreen(px,py,width,height,viewRotation,viewMirrorY,viewMirrorX);}
    function inverseScreenDelta(dx,dy){return ViewGeometry.fromScreenDelta(dx,dy,viewRotation,viewMirrorY,viewMirrorX);}
    function logicalAt(px,py){const p=inverseScreen(px,py);return Qt.point((contentX+p.x-originScreenX)/zoom,(contentY+p.y-originScreenY)/zoom);}
    function screenAt(x,y){const p=ViewGeometry.toScreen(x*zoom+originScreenX-contentX,y*zoom+originScreenY-contentY,width,height,viewRotation,viewMirrorY,viewMirrorX);return Qt.point(p.x,p.y);}
    function rotateView(){return rotateViewBy(30);}
    function rotateViewBy(step){
        if(cameraOrbit||draggingBoard||doc.pendingStroke||doc.pendingLasso||doc.pendingGradient||rotatedPan.pressed||middleMouse.pressed||tabletInkContact)return false;
        if(![-30,30].includes(step))return false;
        cancelFlick();doc.cameraRotation=ViewGeometry.turn(viewRotation,step,viewMirrorY,viewMirrorX);publishPaintCamera(true);
        return true;
    }
    function flipView(axis){
        if(cameraOrbit||draggingBoard||doc.pendingStroke||doc.pendingLasso||doc.pendingGradient||rotatedPan.pressed||middleMouse.pressed||tabletInkContact)return false;
        if(!["x","y"].includes(axis))return false;
        cancelFlick();if(axis==="y")doc.cameraMirrorY=!viewMirrorY;else doc.cameraMirrorX=!viewMirrorX;publishPaintCamera(true);return true;
    }
    function setPan(x,y){
        syncingCamera=true;contentX=clamp(x*zoom,contentWidth-width);contentY=clamp(y*zoom,contentHeight-height);syncingCamera=false;
        doc.cameraX=contentX/zoom;doc.cameraY=contentY/zoom;doc.cameraReady=true;publishPaintCamera(true);
    }
    function restoreCamera(){
        if(width<=0||height<=0)return;
        if(doc.cameraReady)setPan(doc.cameraX,doc.cameraY);
        else centerSelected();
        viewportReady=true;
    }
    function noteCamera(){if(viewportReady&&!resizeAnchor&&!syncingCamera&&!doc.switchingCamera&&doc.cameraReady){doc.cameraX=contentX/zoom;doc.cameraY=contentY/zoom;}}
    Connections{target:view.doc;function onCameraRevisionChanged(){view.viewportReady=false;view.initialCenterPending=false;settleTimer.stop();Qt.callLater(view.activateCamera);}}
    onContentXChanged:{noteCamera();publishPaintCamera();}
    onContentYChanged:{noteCamera();publishPaintCamera();}
    onZoomChanged:publishPaintCamera()
    onViewRotationChanged:publishPaintCamera()
    onViewMirrorYChanged:publishPaintCamera()
    onViewMirrorXChanged:publishPaintCamera()
    onOriginScreenXChanged:publishPaintCamera()
    onOriginScreenYChanged:publishPaintCamera()
    function settleInitial(){if(!initialCenterPending||width<=0||height<=0)return;centerSelected();settleTimer.restart();}
    Timer{id:settleTimer;interval:120;onTriggered:{view.initialCenterPending=false;view.viewportReady=true;}}
    function activateCamera(){if(!componentReady||!visible)return;if(!doc.cameraReady){initialCenterPending=true;settleInitial();}else if(!viewportReady&&!initialCenterPending)restoreCamera();}
    Component.onCompleted:{observedWidth=width;observedHeight=height;componentReady=true;publishPaintCamera();Qt.callLater(activateCamera);}
    Component.onDestruction:viewportReady=false
    onVisibleChanged:if(visible)Qt.callLater(activateCamera);else {cancelCameraOrbit();cancelLayerSelection(true);cancelRightEye();cancelTiledRegion(true);if(doc){doc.cancelStroke();doc.pendingLasso=null;doc.pendingGradient=null;}}
    function viewportSizeChanged(){
        if(componentReady&&visible&&viewportReady&&doc.cameraReady&&!doc.switchingCamera&&observedWidth>0&&observedHeight>0&&!resizeAnchor){
            const oldX=Math.max(0,(observedWidth-worldWidth)/2),oldY=Math.max(0,(observedHeight-worldHeight)/2);
            resizeAnchor=Qt.point(doc.cameraX+(observedWidth/2-oldX)/zoom,doc.cameraY+(observedHeight/2-oldY)/zoom);
            Qt.callLater(()=>{
                const anchor=resizeAnchor;
                if(anchor&&visible)setPan(anchor.x-(width/2-originScreenX)/zoom,anchor.y-(height/2-originScreenY)/zoom);
                resizeAnchor=null;
            });
        }
        observedWidth=width;observedHeight=height;
        if(componentReady&&visible&&initialCenterPending)settleInitial();
        else if(componentReady&&visible&&!viewportReady)Qt.callLater(activateCamera);
    }
    onWidthChanged:{viewportSizeChanged();publishPaintCamera();}
    onHeightChanged:{viewportSizeChanged();publishPaintCamera();}
    function centerSelected(){
        const b=doc.selectedBoard, x=b?b.x+doc.boardWidth(b)/2:doc.documentWidth/2,y=b?b.y+doc.boardHeight(b)/2:doc.documentHeight/2;
        setPan(x-(width/2-originScreenX)/zoom,y-(height/2-originScreenY)/zoom);
    }
    function zoomAt(value,px,py){
        if(cameraOrbit||draggingBoard||doc.pendingStroke||doc.pendingLasso||doc.pendingGradient||!Number.isFinite(value)||!Number.isFinite(px)||!Number.isFinite(py))return false;
        value=Math.max(doc.minZoom,Math.min(doc.maxZoom,value));if(value===zoom)return false;
        cancelFlick();const point=logicalAt(px,py),screen=inverseScreen(px,py);syncingCamera=true;doc.zoom=value;
        contentX=clamp(point.x*zoom+originScreenX-screen.x,contentWidth-width);
        contentY=clamp(point.y*zoom+originScreenY-screen.y,contentHeight-height);
        syncingCamera=false;noteCamera();publishPaintCamera(true);return true;
    }
    function zoomCenter(value){return zoomAt(value,width/2,height/2);}
    function fitDocument(){const b=ViewGeometry.bounds(doc.documentWidth,doc.documentHeight,viewRotation);return zoomCenter(Math.min(width/b.width,height/b.height));}
    function cameraCommand(id){
        if(cameraOrbit||draggingBoard||doc.pendingStroke||doc.pendingLasso||doc.pendingGradient||doc.transformActive||width<=0||height<=0)return false;
        if(id==="rotate"||id==="rotateRight")return rotateView();
        if(id==="rotateLeft")return rotateViewBy(-30);
        if(id==="flipVertical")return flipView("y");
        if(id==="flipHorizontal")return flipView("x");
        if(id==="zoomIn")return zoomCenter(zoom*1.25);
        if(id==="zoomOut")return zoomCenter(zoom/1.25);
        if(id==="zoom")return zoomCenter(1);
        if(id==="fitScreen"){fitDocument();setPan(doc.documentWidth/2-(width/2-originScreenX)/zoom,doc.documentHeight/2-(height/2-originScreenY)/zoom);return true;}
        if(id==="reset"){syncingCamera=true;doc.cameraRotation=0;doc.cameraMirrorY=false;doc.cameraMirrorX=false;syncingCamera=false;zoomCenter(1);centerSelected();publishPaintCamera(true);return true;}
        if(id==="fitNavigator"){const board=doc.selectedBoard;if(!board)return false;const b=ViewGeometry.bounds(doc.boardWidth(board),doc.boardHeight(board),viewRotation);zoomCenter(Math.min(width/b.width,height/b.height));centerSelected();return true;}
        return false;
    }
    function spawnHere(name){const p=logicalAt(width/2,height/2);return doc.spawn(p.x,p.y,120,name);}
    function createCanvas(width,height,metadata,name,skyGuide=null,guideOpacity=null,recordTimelapse=false,skySeed=null,animationCels=0,working=null){const p=logicalAt(view.width/2,view.height/2);return doc.spawnCanvas(p.x,p.y,width,height,metadata,name,skyGuide,guideOpacity,recordTimelapse,skySeed,animationCels,working);}
    function jumpHistory(boardId,key,receipt){if(rasterJob||doc.pendingRaster||doc.pendingPrint)return false;sampleBinding=null;return doc.jumpHistory(boardId,key,receipt);}
    function undoEdit(){cancelLayerSelection();if(inlineText)return cancelInlineText();if(doc.pendingPrint||doc.pendingPrintStack)return cancelPrintCapture();if(rasterJob||doc.pendingRaster)return cancelRaster();sampleBinding=null;return doc.undoEdit();}
    function redoEdit(){cancelLayerSelection();if(inlineText)return cancelInlineText();if(doc.pendingPrint||doc.pendingPrintStack)return cancelPrintCapture();if(rasterJob||doc.pendingRaster)return cancelRaster();sampleBinding=null;return doc.redoEdit();}
    function cancelTransformCapture(){if(sampleBinding?.action==="selection-capture"&&(sampleBinding.receipt?.action==="transform"||sampleBinding.receipt?.kind==="multi-transform")){sampleBinding=null;if(sampler.busy)sampler.retire();}return doc.cancelTransform();}
    function regionGestureOperation(modifiers){
        const shift=(modifiers&Qt.ShiftModifier)!==0,alt=(modifiers&Qt.AltModifier)!==0;
        return shift&&alt?"intersect":shift?"add":alt?"subtract":doc.regionOperation;
    }
    function deselectRegion(){
        cancelLayerSelection();cancelTransformCapture();
        // A previously requested asynchronous Wand sample must not resurrect
        // the selection after an explicit clear. No document content changes.
        cancelTiledRegion();sampleBinding=null;
        return doc.clearRegion();
    }
    Keys.onPressed:event=>{
        if(view.cameraOrbit&&event.key===Qt.Key_Escape){view.cancelCameraOrbit();event.accepted=true;return;}
        if(doc.perspectiveEditing&&event.key===Qt.Key_Escape){view.endPerspectiveEdit();event.accepted=true;return;}
        if(doc.pendingLasso&&event.key===Qt.Key_Escape){doc.pendingLasso=null;doc.notice="";event.accepted=true;return;}
        if(view.drawingTools?.snapCalibration&&event.key===Qt.Key_Escape){view.drawingTools.cancelSnapCalibration();event.accepted=true;return;}
        if((doc.pendingPrint||doc.pendingPrintStack)&&event.key===Qt.Key_Escape){view.cancelPrintCapture();event.accepted=true;return;}
        if((rasterJob||doc.pendingRaster)&&event.key===Qt.Key_Escape){view.cancelRaster();event.accepted=true;return;}
        if(mergeJob&&event.key===Qt.Key_Escape){view.cancelMerge();event.accepted=true;return;}
        if((doc.pendingBlend||sampleBinding?.action==="blend-brush")&&event.key===Qt.Key_Escape){view.cancelBlend();doc.notice="";event.accepted=true;return;}
        if((doc.transformDraft||sampleBinding?.receipt?.kind==="multi-transform")&&event.key===Qt.Key_Escape){view.cancelTransformCapture();event.accepted=true;return;}
        if(doc.transformDraft&&event.key===Qt.Key_Return){doc.applyTransform();event.accepted=true;return;}
        if(view.toolShortcutHandler){view.toolShortcutHandler(event);return;}
        const viewEntry=Shortcuts.binding(event.key,event.modifiers,{});
        const camera=Shortcuts.cameraCommandFor(viewEntry);
        if(camera&&!Shortcuts.protectedEditorFocus(view.Window.window?.activeFocusItem)){
            if(!event.isAutoRepeat)view.cameraCommand(camera);
            event.accepted=true;return;
        }
        if(!view.toolShortcutHandler&&event.modifiers===(Qt.ControlModifier|Qt.ShiftModifier)&&event.key===Qt.Key_Z){view.redoEdit();event.accepted=true;return;}
        if(event.modifiers===Qt.ControlModifier){
            if(!view.toolShortcutHandler&&event.key===Qt.Key_Z){view.undoEdit();event.accepted=true;return;}
            if(!view.toolShortcutHandler&&event.key===Qt.Key_Y){view.redoEdit();event.accepted=true;return;}
            if(!view.toolShortcutHandler&&event.key===Qt.Key_D&&!doc.pendingStroke&&!view.draggingBoard){view.deselectRegion();event.accepted=true;return;}
        }
    }
    SoulSkyGuideReader{id:astro;objectName:"soulAstroGuideReader";guide:["fixed","live"].includes(view.doc.selectedBoard?.skyGuide?.mode)?view.doc.selectedBoard.skyGuide:null;sampling:view.visible&&!!guide&&!view.doc.selectedBoard?.metadata?.paperColor;issEnabled:view.doc.selectedBoard?.skyIss===true;issRetrySerial:view.doc.issRetrySerial}
    GohuText{objectName:"soulMaskEditIndicator";parent:view;z:7;visible:view.doc.maskEditing;anchors.left:parent.left;anchors.top:parent.top;anchors.leftMargin:4;anchors.topMargin:view.doc.notice?18:4;width:Math.min(Math.max(0,(parent.width-12)/2),implicitWidth);elide:Text.ElideRight;text:"MASK EDIT // WHITE REVEALS · BLACK / ERASER HIDES";color:Colors.yellow;font.pixelSize:9}
    GohuText{objectName:"soulTimelapseLiveIndicator";parent:view;z:7;visible:view.doc.timelapseState()!=="off";anchors.right:parent.right;anchors.top:parent.top;anchors.rightMargin:4;anchors.topMargin:astro.sampling?18:4;width:Math.min(Math.max(0,(parent.width-12)/2),implicitWidth);elide:Text.ElideRight;text:view.doc.timelapseState()==="paused-limit"?"TIMELAPSE PAUSED":"● TIMELAPSE "+view.doc.timelapseFrameCount()+" FRAMES"+(view.doc.timelapsePending()?" · WRITING":"");color:view.doc.timelapseState()==="paused-limit"?Colors.yellow:Colors.rose;font.pixelSize:9}
    GohuText{id:astroGuideNotice;parent:view;z:6;visible:astro.sampling;anchors.right:parent.right;anchors.top:parent.top;anchors.margins:3;text:astro.notice+(astro.resolvedGuide&&Number.isFinite(astro.resolvedGuide.lat)?" • "+Number(astro.resolvedGuide.lat).toFixed(2)+", "+Number(astro.resolvedGuide.lon).toFixed(2):"");width:Math.min(parent.width-6,implicitWidth);elide:Text.ElideRight;font.pixelSize:9;color:Colors.white;opacity:.8}
    GohuText{objectName:"soulBoardIssNotice";parent:view;z:6;visible:astro.sampling&&astro.issEnabled&&astro.issNotice!=="";anchors.right:parent.right;anchors.top:parent.top;anchors.topMargin:15;anchors.rightMargin:3;width:Math.min(parent.width-6,implicitWidth);elide:Text.ElideRight;text:astro.issNotice;font.pixelSize:9;color:Colors.cyan}
    GohuText{
        id:workspaceSkyNotice;objectName:"soulWorkspaceSkyNotice";parent:view;z:6;anchors.left:parent.left;anchors.bottom:parent.bottom;anchors.margins:4
        visible:!!workspaceSky.item?.notice;width:Math.min(parent.width-8,implicitWidth);elide:Text.ElideRight
        text:workspaceSky.item?.notice??"";font.pixelSize:9;color:Colors.cyan
    }
    GohuText{objectName:"soulWorkspaceIssNotice";parent:view;z:6;visible:!!workspaceSky.item?.issNotice;anchors.left:parent.left;anchors.bottom:parent.bottom;anchors.bottomMargin:16;anchors.leftMargin:4;width:Math.min(parent.width-8,implicitWidth);elide:Text.ElideRight;text:workspaceSky.item?.issNotice??"";font.pixelSize:9;color:Colors.cyan}
    WheelHandler{
        id:zoomWheel;parent:view
        target:null;acceptedModifiers:Qt.KeyboardModifierMask
        blocking:true
        acceptedDevices:PointerDevice.Mouse|PointerDevice.TouchPad
        onWheel:event=>{
            const delta=event.angleDelta.y||event.angleDelta.x||(event.pixelDelta.y||event.pixelDelta.x)*3;
            if(delta!==0){const p=zoomWheel.parent.mapToItem(view,point.position.x,point.position.y);
                if(view.cameraToolActive&&view.middleInsideBoard(p.x,p.y)){
                    if(view.cameraReady()&&!view.cameraOrbit){const before=view.cameraReadback.distance,step=Math.max(1,Math.round(Math.abs(delta)/120));view.setCameraToolValue("distance",Math.max(2,Math.min(24,before-(delta>0?step:-step))));}
                }else view.zoomAt(view.zoom*Math.pow(1.25,delta/120),p.x,p.y);
            }
            event.accepted=true;
        }
    }
    // Rotated hand/blank-space drag pans in logical axes using the inverse
    // screen delta. Unrotated mode retains the native Flickable including
    // its original inertia. Board-local drawing/measurement handlers remain
    // above this background and use their own inverse-mapped positions.
    MouseArea{
        id:rotatedPan
        objectName:"soulRotatedPan"
        parent:view;anchors.fill:parent;z:-1
        enabled:(view.viewRotation!==0||view.viewMirrorY||view.viewMirrorX)&&!view.tabletInkContact;acceptedButtons:Qt.LeftButton;preventStealing:true
        cursorShape:pressed?Qt.ClosedHandCursor:Qt.OpenHandCursor
        property point start:Qt.point(0,0)
        property point origin:Qt.point(0,0)
        onPressed:mouse=>{view.cancelFlick();view.forceActiveFocus();start=Qt.point(mouse.x,mouse.y);origin=Qt.point(view.contentX,view.contentY);}
        onPositionChanged:mouse=>{if(pressed){const p=view.inverseScreenDelta(mouse.x-start.x,mouse.y-start.y);view.setPan((origin.x-p.x)/view.zoom,(origin.y-p.y)/view.zoom);}}
    }
    // Reflection wraps the rotated paint layer, so Qt's actual scene
    // transform matches the camera's explicit inverse pointer projection.
    Item{
        id:mirrorLayer;parent:view;anchors.fill:parent
        transform:Scale{origin.x:mirrorLayer.width/2;origin.y:mirrorLayer.height/2;xScale:view.paintCamera.mirrorX?-1:1;yScale:view.paintCamera.mirrorY?-1:1}
    }
    Item{
        id:paintLayer
        parent:mirrorLayer;x:view.renderLeft;y:view.renderTop;width:view.renderWidth;height:view.renderHeight
        rotation:view.paintCamera.rotation;transformOrigin:Item.Center;clip:true
        objectName:"soulVirtualArtboardPaint"
        Loader{
            id:workspaceSky;objectName:"soulWorkspaceSkyLoader";anchors.fill:parent
            active:view.visible&&view.workspaceBackground.mode!=="grid"
            sourceComponent:SoulWorkspaceSky{
                backgroundSpec:view.workspaceBackground;camera:view.paintCamera;issEnabled:view.drawingTools?.workspaceIssEnabled??false;issRetrySerial:view.drawingTools?.workspaceIssRetrySerial??0
                renderLeft:view.renderLeft;renderTop:view.renderTop
                documentWidth:view.doc.documentWidth;documentHeight:view.doc.documentHeight
                board:view.doc.selectedBoard
                boardWidth:board?view.doc.boardWidth(board):0;boardHeight:board?view.doc.boardHeight(board):0
            }
        }
        Repeater{
            model:view.workspaceBackground.mode==="grid"?Math.min(80,Math.ceil(paintLayer.width/view.gridPixels)+3):0
            Rectangle{
                required property int index
                readonly property real gx:view.firstGridX+index*view.gridPixels
                x:view.paintCamera.ox+gx-view.paintCamera.x-paintLayer.x
                y:0
                width:1;height:paintLayer.height
                visible:x>=0&&x<=paintLayer.width
                color:Colors.rose;opacity:.10
            }
        }
        Repeater{
            model:view.workspaceBackground.mode==="grid"?Math.min(80,Math.ceil(paintLayer.height/view.gridPixels)+3):0
            Rectangle{
                required property int index
                readonly property real gy:view.firstGridY+index*view.gridPixels
                x:0
                y:view.paintCamera.oy+gy-view.paintCamera.y-paintLayer.y
                height:1;width:paintLayer.width
                visible:y>=0&&y<=paintLayer.height
                color:Colors.magenta;opacity:.10
            }
        }
        Repeater{
            model:view.doc.boardIds
            Item{
                id:boardHost
                property var perspectivePreview:null
                property var fileObjectPreview:null
                readonly property string perspectiveLayerIds:JSON.stringify(board?.layers?.filter(l=>view.doc.isPerspectiveLayer(l)).map(l=>l.id)??[])
                readonly property string rulerFrameIds:JSON.stringify(board?.layers?.filter(l=>view.doc.isRulerFrame(l)).map(l=>l.id)??[])
                readonly property string fileObjectIds:JSON.stringify(board?.layers?.filter(l=>view.doc.isFileObject(l)).map(l=>l.id)??[])
                required property string modelData
                readonly property var board:view.doc.board(modelData)
                readonly property real docLeft:board?view.paintCamera.ox+board.x*view.paintZoom-view.paintCamera.x-paintLayer.x:0
                readonly property real docTop:board?view.paintCamera.oy+board.y*view.paintZoom-view.paintCamera.y-paintLayer.y:0
                readonly property real docRight:docLeft+view.doc.boardWidth(board)*view.paintZoom
                readonly property real docBottom:docTop+view.doc.boardHeight(board)*view.paintZoom
                readonly property bool intersects:!!board&&view.doc.selectedId===modelData&&docRight>0&&docBottom>0&&docLeft<paintLayer.width&&docTop<paintLayer.height
                readonly property bool selected:view.doc.selectedId===modelData
                objectName:modelData==="square-1"?"soulWorkspaceSquare":"soulArtboard_"+modelData
                x:Math.max(0,docLeft);y:Math.max(0,docTop)
                width:Math.max(0,Math.min(paintLayer.width,docRight)-x)
                height:Math.max(0,Math.min(paintLayer.height,docBottom)-y)
                visible:intersects||view.draggingBoard===modelData
                clip:false
                z:selected?2:1
                // Keep the preview clipped to the exact fractional intersection,
                // but align the outline in viewport pixels independently of that clip.
                // Floor the leading edge and ceil the trailing edge inward; the
                // viewport itself clips the result, not the fractional content clip.
                readonly property real edgeLeft:Math.max(0,Math.floor(docLeft))
                readonly property real edgeTop:Math.max(0,Math.floor(docTop))
                readonly property real edgeRight:Math.min(paintLayer.width,Math.ceil(docRight))
                readonly property real edgeBottom:Math.min(paintLayer.height,Math.ceil(docBottom))
                readonly property color edgeInk:selected?Colors.yellow:Colors.white
                Loader{
                    anchors.fill:parent;clip:true;active:boardHost.intersects||view.draggingBoard===boardHost.modelData
                    sourceComponent:Item{
                        id:face
                        Canvas{
                            id:checker
                            visible:!boardHost.board?.metadata?.paperColor
                            readonly property int guideCoverage:Guide.coverage(boardHost.board?.guideOpacity)
                            onGuideCoverageChanged:requestPaint()
                            objectName:"soulArtboardTransparencyPreview"
                            anchors.fill:parent
                            // A viewport-only display aid, not part of the document.
                            readonly property int stride:Math.max(1,Math.pow(2,Math.ceil(Math.log2(14/(22*view.paintZoom)))))
                            readonly property real tile:22*stride*view.paintZoom
                            readonly property int seed:boardHost.board?.skySeed??0
                            onSeedChanged:requestPaint()
                            readonly property var astroGuide:boardHost.board?.skyGuide??null
                            readonly property var astroStars:astro.stars
                            readonly property var astroBodies:boardHost.selected?view.guideBodies:[]
                            readonly property var astroIss:boardHost.selected?view.guideIss:null
                            onAstroIssChanged:requestPaint()
                            onAstroGuideChanged:requestPaint()
                            onAstroStarsChanged:requestPaint();onAstroBodiesChanged:requestPaint()
                            readonly property real offsetX:boardHost.x-boardHost.docLeft
                            readonly property real offsetY:boardHost.y-boardHost.docTop
                            renderTarget:Canvas.Image
                            onTileChanged:requestPaint()
                            onOffsetXChanged:requestPaint()
                            onOffsetYChanged:requestPaint()
                            onWidthChanged:requestPaint()
                            onHeightChanged:requestPaint()
                            onPaint:Guide.paint(getContext("2d"),width,height,view.paintZoom,seed,astroGuide,astroStars,offsetX,offsetY,boardHost.docRight-boardHost.docLeft,boardHost.docBottom-boardHost.docTop,14,guideCoverage,false,astroBodies,astroIss)

                        }
                        Item{
                            objectName:"soulSceneColorProofSurface_"+boardHost.modelData
                            anchors.fill:parent
                            // Paper and actual artwork composite, never the
                            // transparency checker, overlays, sampler or export.
                            layer.enabled:boardHost.selected&&(view.colorProof.active||view.workingProfile.active)&&visible
                            layer.smooth:false
                            layer.effect:SoulColorProofEffect{lut:view.colorProof.active?view.colorProof.proofTexture:view.workingProfile.displayTexture}
                            Rectangle{objectName:"soulArtboardPaper";anchors.fill:parent;visible:!!boardHost.board?.metadata?.paperColor;color:boardHost.board?.metadata?.paperColor??"transparent"}
                            SoulArtboardLayerContent{
                                objectName:"soulSceneArtworkComposite_"+boardHost.modelData
                                visible:!boardHost.selected||!view.sceneEditActive||view.sceneArtworkVisible
                                anchors.fill:parent;board:view.doc.transformBoard(boardHost.board);layers:view.doc.transformLayers(boardHost.board);pendingStroke:view.doc.pendingStroke;queuedStrokes:view.doc.tabletStrokePreviews;pendingGradient:view.doc.pendingGradient;fileObjectPreview:boardHost.fileObjectPreview
                                zoom:view.paintZoom;offsetX:boardHost.x-boardHost.docLeft;offsetY:boardHost.y-boardHost.docTop
                            }
                        }
                        Loader{
                            anchors.fill:parent;z:3;active:boardHost.selected&&!!view.doc.activeMaskOverlay
                            sourceComponent:SoulArtworkPaintCanvas{
                                objectName:"soulMaskAreaOverlay";anchors.fill:parent;maskMode:true;maskOverlay:true
                                maskBasis:view.doc.activeMaskOverlay;marks:maskBasis?.content??[]
                                preview:view.doc.pendingStroke?.maskTarget&&view.doc.pendingStroke.layerId===view.doc.maskOverlayId?view.doc.pendingStroke.mark:null
                                scale:view.paintZoom;panX:boardHost.x-boardHost.docLeft;panY:boardHost.y-boardHost.docTop
                            }
                        }
                        MouseArea{
                            id:grip
                            objectName:"soulArtboardGrip_"+boardHost.modelData
                            anchors.fill:parent;acceptedButtons:Qt.LeftButton;preventStealing:true;enabled:!view.doc.transformActive&&!view.brushActive&&!view.handActive&&!view.cameraToolActive&&!view.selectActive&&!view.eyedropperActive&&!view.regionActive&&!view.measurementActive&&!view.textActive&&!view.blendActive&&!view.meshToolActive&&view.pendingTool===""
                            cursorShape:pressed?Qt.ClosedHandCursor:Qt.OpenHandCursor
                            property point start:Qt.point(0,0)
                            property point initial:Qt.point(0,0)
                            onPressed:mouse=>{
                                view.cancelFlick();view.forceActiveFocus();view.doc.select(boardHost.modelData);view.draggingBoard=boardHost.modelData;
                                start=mapToItem(paintLayer,mouse.x,mouse.y);initial=Qt.point(boardHost.board.x,boardHost.board.y);
                            }
                            onPositionChanged:mouse=>{
                                if(!pressed)return;const p=mapToItem(paintLayer,mouse.x,mouse.y);
                                view.doc.move(boardHost.modelData,initial.x+(p.x-start.x)/view.paintZoom,initial.y+(p.y-start.y)/view.paintZoom);
                            }
                            onReleased:view.draggingBoard=""
                            onCanceled:view.draggingBoard=""
                        }
                        // Native mouse press must claim the board before
                        // Flickable can start an exclusive pan. A passive
                        // DragHandler alone loses this race on Wayland.
                        MouseArea{
                            id:mouseInk
                            objectName:"soulBrushMouse_"+boardHost.modelData
                            anchors.fill:parent;enabled:!view.doc.transformActive&&view.brushActive
                            acceptedButtons:Qt.LeftButton;preventStealing:true
                            cursorShape:Qt.CrossCursor
                            property bool drawing:false
                            property bool fallbackDrawing:false
                            property bool sizing:false
                            property string sizeTool:""
                            property real sizeOriginX:0
                            property int sizeOrigin:0
                            function resizeAt(mouse){
                                if(!sizing||view.drawingTools.activeStrokeKey!==sizeTool)return;
                                const p=mapToItem(view,mouse.x,mouse.y),maximum=sizeTool==="pixel"?3:200;
                                view.drawingTools.setStroke(sizeTool,"thickness",Math.max(1,Math.min(maximum,sizeOrigin+Math.round(p.x-sizeOriginX))));
                            }
                            function retireFallback(){
                                if(!fallbackDrawing||!drawing)return false;
                                drawing=false;fallbackDrawing=false;view.doc.cancelStroke();return true;
                            }
                            onPressed:mouse=>{
                                // Native tablet owns an admitted contact. If Qt delivers only
                                // a compatibility mouse stream, however, ordinary ink must
                                // remain usable (without inventing pressure or device data).
                                if(view.tabletInkContact||tabletInk.pressed){mouse.accepted=true;return;}
                                const compatibility=mouse.source!==Qt.MouseEventNotSynthesized;
                                if((mouse.modifiers&(Qt.ControlModifier|Qt.AltModifier))===(Qt.ControlModifier|Qt.AltModifier)){
                                    view.cancelFlick();view.forceActiveFocus();sizing=true;view.brushSizingActive=true;sizeTool=view.drawingTools.activeStrokeKey;sizeOrigin=view.drawingTools.activeStroke.thickness;
                                    sizeOriginX=mapToItem(view,mouse.x,mouse.y).x;return;
                                }
                                drawing=view.startInk(boardHost,Qt.point(mouse.x,mouse.y),null,(mouse.modifiers&Qt.ShiftModifier)!==0);
                                fallbackDrawing=drawing&&compatibility;
                                if(fallbackDrawing)view.penProfile?.noteCompatibility();
                            }
                            onPositionChanged:mouse=>{if(pressed&&sizing)resizeAt(mouse);else if(pressed&&drawing)view.addInk(boardHost,Qt.point(mouse.x,mouse.y));}
                            onReleased:mouse=>{if(sizing){resizeAt(mouse);sizing=false;view.brushSizingActive=false;}else if(drawing){view.addInk(boardHost,Qt.point(mouse.x,mouse.y));view.doc.commitStroke();}drawing=false;fallbackDrawing=false;}
                            onCanceled:{if(sizing){view.drawingTools.setStroke(sizeTool,"thickness",sizeOrigin);sizing=false;view.brushSizingActive=false;}if(drawing)view.doc.cancelStroke();drawing=false;fallbackDrawing=false;}
                        }
                        TapHandler{
                            id:tabletInk;objectName:"soulBrushDrag_"+boardHost.modelData
                            enabled:!view.doc.transformActive&&view.brushActive&&!view.drawingTools?.snapCalibration&&!view.rightEyeHeld
                            acceptedButtons:Qt.LeftButton;acceptedDevices:PointerDevice.Stylus|PointerDevice.Airbrush
                            // ReleaseWithinBounds acquires an exclusive grab at tablet press,
                            // unlike PointHandler. Track outside the board until contact lifts.
                            gesturePolicy:TapHandler.ReleaseWithinBounds
                            grabPermissions:PointerHandler.CanTakeOverFromAnything|PointerHandler.ApprovesCancellation
                            property bool drawing:false
                            property bool deferred:false
                            property bool attempted:false
                            property var lastSample:null
                            function sample(){
                                if(!pressed||!(point.pressedButtons&Qt.LeftButton))return;
                                const next=[point.position.x,point.position.y,point.pressure];
                                if(lastSample&&lastSample.every((v,i)=>v===next[i]))return;
                                lastSample=next;
                                if(!attempted){
                                    // A platform can deliver its mouse companion first.
                                    // Only its uncommitted compatibility mark is retired;
                                    // the exact native contact claims the stroke once.
                                    mouseInk.retireFallback();
                                    view.tabletInkOwner=tabletInk;attempted=true;
                                    view.penProfile?.observe(point);
                                    deferred=!!view.doc.pendingRaster||view.doc.tabletStrokePreviews.length>0;
                                    drawing=view.startInk(boardHost,point.position,point,(point.modifiers&Qt.ShiftModifier)!==0,deferred);
                                }else if(drawing){if(view.penDiagnosticsActive)view.penProfile?.observe(point);view.addInk(boardHost,point.position,point,deferred);}
                            }
                            function finish(cancelled){if(view.tabletInkOwner===tabletInk)view.tabletInkOwner=null;attempted=false;lastSample=null;if(!drawing)return;drawing=false;if(deferred)view.doc.finishDeferredStroke(cancelled);else if(cancelled)view.doc.cancelStroke();else view.doc.commitStroke();deferred=false;}
                            onPointChanged:sample()
                            onPressedChanged:{if(pressed)sample();else if(!(point.pressedButtons&Qt.LeftButton))finish(false);}
                            onGrabChanged:(transition,p)=>{if(transition===PointerDevice.CancelGrabExclusive)finish(true);else if(transition===PointerDevice.UngrabExclusive)finish(false);}
                            onCanceled:finish(true)
                            onEnabledChanged:if(!enabled)finish(true)
                            Component.onDestruction:if(view&&view.doc)finish(true)
                        }
                        TapHandler{
                            enabled:!view.doc.transformActive&&(view.eyedropperActive||view.wandActive||view.bucketActive);acceptedButtons:Qt.LeftButton;gesturePolicy:TapHandler.WithinBounds
                            onTapped:eventPoint=>view.sampleArtwork(boardHost,eventPoint.position)
                        }
                        Rectangle{
                            id:textBounds
                            objectName:"soulTextEditBounds"
                            readonly property var receipt:view.textActive?view.drawingTools.textDraft.context(view.textTool):null
                            readonly property var target:receipt?.boardId===boardHost.modelData&&receipt?.layerId===view.doc.selectedLayer(boardHost.board)?.id?receipt.expected:null
                            visible:!!target;x:target?target.x*view.paintZoom-(boardHost.x-boardHost.docLeft):0;y:target?target.y*view.paintZoom-(boardHost.y-boardHost.docTop):0
                            width:target?target.width*view.paintZoom:0;height:target?target.height*view.paintZoom:0;color:"transparent";border.width:1;border.color:Colors.yellow;z:3
                        }
                        Loader{
                            id:inlineTextLoader;z:10
                            readonly property var session:view.inlineText
                            active:!!session&&session.boardId===boardHost.modelData
                            x:session?session.x*view.paintZoom-(boardHost.x-boardHost.docLeft):0
                            y:session?session.y*view.paintZoom-(boardHost.y-boardHost.docTop):0
                            width:Math.max(0,(view.drawingTools?.textDraft.fields("text").width??130)*view.paintZoom)
                            height:Math.max(0,(view.drawingTools?.textDraft.fields("text").height??80)*view.paintZoom)
                            sourceComponent:SoulInlineTextEditor{
                                draft:view.drawingTools.textDraft;layoutDraft:view.drawingTools;zoom:view.paintZoom
                                onCommitRequested:view.commitInlineText()
                                onCancelRequested:view.cancelInlineText()
                            }
                        }
                        TapHandler{enabled:!view.doc.transformActive&&view.textActive&&!view.inlineText;acceptedButtons:Qt.LeftButton;gesturePolicy:TapHandler.WithinBounds;onTapped:eventPoint=>view.placeOrEditText(boardHost,eventPoint.position)}
                        SoulMeasurementOverlay{
                            anchors.fill:parent;z:3;points:view.measurementActive?view.drawingTools.measurementDraft.record(boardHost.modelData,view.protractorActive?"protractor":"angle"):null
                            mode:view.protractorActive?"protractor":"angle";zoom:view.paintZoom;panX:boardHost.x-boardHost.docLeft;panY:boardHost.y-boardHost.docTop
                        }
                        TapHandler{
                            enabled:!view.doc.transformActive&&(view.protractorActive);acceptedButtons:Qt.LeftButton;gesturePolicy:TapHandler.WithinBounds
                            onTapped:eventPoint=>{const q=view.strokeAt(boardHost,eventPoint.position);view.drawingTools.measurementDraft.addPoint(boardHost.modelData,q.x,q.y);view.forceActiveFocus();}
                        }
                        DragHandler{
                            id:angleDrag;target:null;enabled:!view.doc.transformActive&&(view.angleActive);acceptedButtons:Qt.LeftButton;dragThreshold:0;grabPermissions:PointerHandler.CanTakeOverFromAnything;cursorShape:Qt.CrossCursor
                            property bool measuring:false
                            onActiveChanged:{if(active){const q=view.strokeAt(boardHost,centroid.pressPosition);measuring=view.drawingTools.measurementDraft.startDirection(boardHost.modelData,q.x,q.y);if(measuring){const p=view.strokeAt(boardHost,centroid.position);view.drawingTools.measurementDraft.updateDirection(boardHost.modelData,p.x,p.y);}view.forceActiveFocus();}else if(measuring){view.drawingTools.measurementDraft.endDirection();measuring=false;}}
                            onActiveTranslationChanged:if(active&&measuring){const q=view.strokeAt(boardHost,centroid.position);view.drawingTools.measurementDraft.updateDirection(boardHost.modelData,q.x,q.y);}
                            onCanceled:{if(measuring)view.drawingTools.measurementDraft.cancelDirection();measuring=false;}
                        }
                        MouseArea{
                            id:transformDrag;objectName:"soulTransformDrag";anchors.fill:parent;z:5;enabled:boardHost.selected&&view.doc.transformActive&&view.doc.transformDraft.mode!=="mesh";acceptedButtons:Qt.LeftButton;preventStealing:true;cursorShape:Qt.SizeAllCursor
                            property var initial:null
                            property point start:Qt.point(0,0)
                            function moveTo(x,y){if(!initial)return;const p=view.strokeAt(boardHost,Qt.point(x,y));view.doc.updateTransform({dx:Math.round(initial.dx+p.x-start.x),dy:Math.round(initial.dy+p.y-start.y)});}
                            onPressed:mouse=>{initial=view.doc.transformDraft;start=view.strokeAt(boardHost,Qt.point(mouse.x,mouse.y));view.cancelFlick();view.forceActiveFocus();}
                            onPositionChanged:mouse=>{if(pressed)moveTo(mouse.x,mouse.y);}
                            onReleased:mouse=>{moveTo(mouse.x,mouse.y);initial=null;}
                            onCanceled:{if(initial)view.doc.updateTransform({dx:initial.dx,dy:initial.dy});initial=null;}
                        }
                        MouseArea{
                            id:blendMouse;objectName:"soulBlendBrushMouse";anchors.fill:parent;z:5;enabled:boardHost.selected&&view.blendActive&&!view.doc.transformActive;acceptedButtons:Qt.LeftButton;preventStealing:true;cursorShape:Qt.CrossCursor
                            property bool blending:false
                            onPressed:mouse=>{if(sampler.busy){view.doc.notice="ARTWORK SAMPLE BUSY";return;}view.cancelFlick();view.forceActiveFocus();const p=view.strokeAt(boardHost,Qt.point(mouse.x,mouse.y));blending=view.doc.beginBlend(p.x,p.y,view.drawingTools.activeStroke.thickness,view.drawingTools.activeStroke.opacity);}
                            onPositionChanged:mouse=>{if(pressed&&blending){const p=view.strokeAt(boardHost,Qt.point(mouse.x,mouse.y));view.doc.appendBlend(p.x,p.y);}}
                            onReleased:mouse=>{if(blending){const p=view.strokeAt(boardHost,Qt.point(mouse.x,mouse.y));view.doc.appendBlend(p.x,p.y);blending=false;view.requestBlend();}blending=false;}
                            onCanceled:{view.cancelBlend();blending=false;}
                        }
                        SoulBlendStrokeOverlay{
                            anchors.fill:parent;z:4;receipt:boardHost.selected?view.doc.pendingBlend:null;zoom:view.paintZoom;panX:boardHost.x-boardHost.docLeft;panY:boardHost.y-boardHost.docTop
                        }
                        SoulMeshHandles{
                            anchors.fill:parent;z:6;visible:boardHost.selected&&view.doc.transformActive&&view.doc.transformDraft?.mode==="mesh"
                            doc:view.doc;zoom:view.paintZoom;panX:boardHost.x-boardHost.docLeft;panY:boardHost.y-boardHost.docTop
                        }
                        SoulRegionOverlay{
                            objectName:"soulRegionSelectionOverlay";anchors.fill:parent;z:2
                            selection:boardHost.selected&&(view.selectionBorderVisible||view.highlightSelectionOutside)?(view.doc.transformSelection??view.doc.activeRegion):null
                            borderVisible:view.selectionBorderVisible;highlightOutside:view.highlightSelectionOutside
                            lasso:boardHost.selected?view.doc.pendingLasso:null
                            gradient:boardHost.selected?view.doc.pendingGradient:null
                            zoom:view.paintZoom;panX:boardHost.x-boardHost.docLeft;panY:boardHost.y-boardHost.docTop
                        }
                        Repeater {
                            model:JSON.parse(boardHost.perspectiveLayerIds)
                            SoulPerspectiveLayerOverlay{
                                required property string modelData;anchors.fill:parent;z:8;doc:view.doc;board:boardHost.board;guideLayer:boardHost.board?.layers?.find(l=>l.id===modelData)??null;zoom:view.paintZoom
                                offsetX:boardHost.x-boardHost.docLeft;offsetY:boardHost.y-boardHost.docTop;operation:view.selectActive&&!view.drawingTools?.snapCalibration;showAxes:view.doc.perspectiveEditing||view.cameraToolActive;snapTargetHover:view.drawingTools?.snapCalibration?.mode===11&&view.drawingTools.snapCalibration.value===guideLayer?.id;scenePreview:view.cameraOrbit?.kind==="scene"&&view.cameraOrbit.boardId===boardHost.board.id?{id:view.cameraOrbit.stageId,value:view.cameraOrbit.value}:boardHost.perspectivePreview;onStagePreview:value=>boardHost.perspectivePreview=value;onPickRequested:value=>view.pickSceneObject(boardHost.board,[value.x,value.y],true)
                            }
                        }
                        Repeater{
                            model:JSON.parse(boardHost.rulerFrameIds)
                            SoulRulerFrameOverlay{
                                required property string modelData;anchors.fill:parent;z:8;doc:view.doc;board:boardHost.board;guideLayer:boardHost.board?.layers?.find(l=>l.id===modelData)??null;zoom:view.paintZoom
                                offsetX:boardHost.x-boardHost.docLeft;offsetY:boardHost.y-boardHost.docTop;operation:view.selectActive&&!view.drawingTools?.snapCalibration
                            }
                        }
                        Repeater{
                            model:JSON.parse(boardHost.fileObjectIds)
                            SoulFileObjectOverlay{
                                required property string modelData;anchors.fill:parent;z:8;doc:view.doc;board:boardHost.board;objectLayer:boardHost.board?.layers?.find(l=>l.id===modelData)??null;zoom:view.paintZoom
                                offsetX:boardHost.x-boardHost.docLeft;offsetY:boardHost.y-boardHost.docTop;operation:view.selectActive&&!view.drawingTools?.snapCalibration;onGeometryPreview:value=>boardHost.fileObjectPreview=value
                            }
                        }
                        Loader{
                            id:snapGuideLoader;objectName:"soulSnapGuideLoader";anchors.fill:parent;z:6;enabled:false
                            readonly property var spec:boardHost.selected?view.snapSpec(boardHost.board,true):null
                            active:!!spec&&boardHost.selected&&view.drawingTools?.snapGrid.mode!==11&&(!view.doc.rulerFrameTarget(boardHost.board)||!!view.drawingTools?.snapCalibration)
                            sourceComponent:SoulSnapGuide{spec:snapGuideLoader.spec;documentWidth:view.doc.boardWidth(boardHost.board);documentHeight:view.doc.boardHeight(boardHost.board);zoom:view.paintZoom;offsetX:boardHost.x-boardHost.docLeft;offsetY:boardHost.y-boardHost.docTop;calibrating:!!view.drawingTools?.snapCalibration}
                        }
                        Canvas{
                            objectName:"soulCanvasViewGrid";anchors.fill:parent;z:5
                            visible:view.displayGrid;enabled:false;renderTarget:Canvas.Image
                            readonly property real step:view.gridDisplayPitch*view.paintZoom
                            readonly property real panX:boardHost.x-boardHost.docLeft
                            readonly property real panY:boardHost.y-boardHost.docTop
                            onStepChanged:requestPaint();onPanXChanged:requestPaint();onPanYChanged:requestPaint()
                            onWidthChanged:requestPaint();onHeightChanged:requestPaint();onVisibleChanged:if(visible)requestPaint()
                            onPaint:{
                                const c=getContext("2d");c.reset();c.clearRect(0,0,width,height);
                                // Adaptive integer-major lines remain legible at low zoom.
                                // Dark/light alternating stroke contrasts with both paper
                                // and dark artwork, without changing either.
                                if(!visible||step<4||!Number.isFinite(step))return;
                                c.strokeStyle="rgba(0,0,0,.48)";c.lineWidth=1;c.beginPath();
                                for(let x=Math.ceil(panX/step)*step-panX;x<=width;x+=step){c.moveTo(x,0);c.lineTo(x,height);}
                                for(let y=Math.ceil(panY/step)*step-panY;y<=height;y+=step){c.moveTo(0,y);c.lineTo(width,y);}
                                c.stroke();
                                c.strokeStyle="rgba(255,255,255,.65)";c.setLineDash([3,3]);c.stroke();
                            }
                        }
                        DragHandler{
                            id:regionDrag;target:null;enabled:!view.doc.transformActive&&(view.lassoActive||view.shapeSelectorActive&&boardHost.selected||view.gradientActive);acceptedButtons:Qt.LeftButton;dragThreshold:0
                            grabPermissions:PointerHandler.CanTakeOverFromAnything;cursorShape:Qt.CrossCursor
                            property bool tracing:false
                            property bool gradient:false
                            property bool shaped:false
                            function appendPoint(p){if(gradient)view.doc.appendGradient(p.x,p.y);else if(shaped)view.doc.appendShapeSelection(p.x,p.y);else view.doc.appendLasso(p.x,p.y);}
                            onActiveChanged:{
                                if(active){
                                    const q=view.strokeAt(boardHost,centroid.pressPosition);
                                    gradient=view.gradientActive;shaped=view.shapeSelectorActive;
                                    const operation=view.regionGestureOperation(centroid.modifiers);
                                    if(shaped){view.cancelFlick();view.forceActiveFocus();view.cancelLayerSelection();}
                                    const colors=view.drawingTools.colorDraft.gradientColors();
                                    tracing=gradient?view.doc.beginGradient(q.x,q.y,colors[0],colors[1],view.drawingTools.activeStroke.opacity):shaped?view.doc.beginShapeSelection(q.x,q.y,view.drawingTools.selectionShapeSettings(),operation):view.doc.beginLasso(q.x,q.y,false,operation);
                                    if(tracing)appendPoint(view.strokeAt(boardHost,centroid.position));
                                }else if(tracing)Qt.callLater(()=>{if(tracing&&!active){if(gradient)view.doc.finishGradient();else view.doc.finishLasso();tracing=false;}});
                            }
                            onActiveTranslationChanged:if(active&&tracing)appendPoint(view.strokeAt(boardHost,centroid.position))
                            onCanceled:{view.doc.pendingLasso=null;view.doc.pendingGradient=null;tracing=false;}
                        }
                        TapHandler{
                            enabled:!view.doc.transformActive&&(view.selectActive);acceptedButtons:Qt.LeftButton;gesturePolicy:TapHandler.WithinBounds
                            onTapped:eventPoint=>{view.selectArtwork(boardHost,eventPoint.position);view.forceActiveFocus();}
                        }
                    }
                }
                Rectangle{objectName:"soulArtboardTopEdge";x:boardHost.edgeLeft-boardHost.x;y:boardHost.edgeTop-boardHost.y;width:Math.max(0,boardHost.edgeRight-boardHost.edgeLeft);height:1;visible:view.canvasBorderVisible&&boardHost.intersects&&boardHost.docTop>=0;color:boardHost.edgeInk;z:2}
                Rectangle{objectName:"soulArtboardBottomEdge";x:boardHost.edgeLeft-boardHost.x;y:boardHost.edgeBottom-1-boardHost.y;width:Math.max(0,boardHost.edgeRight-boardHost.edgeLeft);height:1;visible:view.canvasBorderVisible&&boardHost.intersects&&boardHost.docBottom<=paintLayer.height;color:boardHost.edgeInk;z:2}
                Rectangle{objectName:"soulArtboardLeftEdge";x:boardHost.edgeLeft-boardHost.x;y:boardHost.edgeTop-boardHost.y;width:1;height:Math.max(0,boardHost.edgeBottom-boardHost.edgeTop);visible:view.canvasBorderVisible&&boardHost.intersects&&boardHost.docLeft>=0;color:boardHost.edgeInk;z:2}
                Rectangle{objectName:"soulArtboardRightEdge";x:boardHost.edgeRight-1-boardHost.x;y:boardHost.edgeTop-boardHost.y;width:1;height:Math.max(0,boardHost.edgeBottom-boardHost.edgeTop);visible:view.canvasBorderVisible&&boardHost.intersects&&boardHost.docRight<=paintLayer.width;color:boardHost.edgeInk;z:2}
            }
        }
    }
}

