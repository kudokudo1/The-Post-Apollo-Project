import QtQuick
import Quickshell
import Quickshell.Io
import "../components"

// One local Canvas transport. Explicit writes only; no retry or guessed success.
Item{
    id:archive
    required property var doc
    readonly property alias exporter:exporter
    readonly property alias timelapseVideo:video
    property var destinationPicker:null
    SoulCanvasExport{id:exporter;doc:archive.doc;destinationPicker:archive.destinationPicker}
    SoulTimelapseVideo{id:video;doc:archive.doc}
    SoulTimelapseDiskOwner{id:recorder;doc:archive.doc}
    Component.onCompleted:if(doc)doc.timelapseDiskOwner=recorder
    Component.onDestruction:{cancelPrintSelection(false);if(doc?.timelapseDiskOwner===recorder)doc.timelapseDiskOwner=null}
    property var entries:[]
    property var pending:null
    readonly property bool busy:pending!==null||printSelecting
    property bool printSelecting:false
    property string notice:""
    property var importPoint:null
    property var fileObjectRequest:null
    property var printRequest:null
    signal printCreated(bool ok)
    signal rgbaTilePatched(int serial,int step,var result)
    signal rgbaAffineStaged(int serial,int revision,var result)
    function stageRgbaAffine(packet){return !busy&&doc.tiledStageMatches(packet)&&submit(packet.request,packet.receipt.boardId,"","",packet.serial,packet.revision);}
    Connections{
        target:archive.doc
        function onPrintStackRequested(r){
            const request={operation:"edit-print-stack",layers:r.rows,id:r.id,action:r.action,value:r.value};if(r.rows[0].image.cmyk.version===3)request.previous=r.previous;
            if(!archive.submit(request,r.boardId,"","",r.serial))archive.doc.cancelPrintStack(r.serial,"PRINT STACK SUBMISSION REFUSED");
        }
    }
    function patchRgbaTile(r,packet,rgba,mask){if(busy||doc.pendingRaster?.rgbaSerial!==r.rgbaSerial||!doc.rasterSourceValid(r)||packet.rgbaSerial!==r.rgbaSerial||typeof rgba!=="string")return false;const b=packet.bounds;return submit({operation:"patch-rgba-tiled",basis:packet.rgbaBasis,width:r.width,height:r.height,rect:[b.x,b.y,b.width,b.height],rgba:rgba,mask:mask},r.boardId,"","",r.rgbaSerial,packet.step);}
    function cancelPrintSelection(notify=true){
        if(!printSelecting)return false;
        if(CredenzaFilePicker.owns(archive))CredenzaFilePicker.cancel(archive,false);
        printSelecting=false;printRequest=null;notice="PRINT FILE SELECTION CANCELLED";if(notify)printCreated(false);return true;
    }
    function createPrint(width,height,metadata,name,point,transparent=false,tiled=false,catalogProfile=null){
        if(busy||!point||!Number.isInteger(width)||!Number.isInteger(height)||width<8||height<8||width>8192||height>8192||width*height>(tiled?16000000:4194304)||metadata?.colorExpression!=="CMYK"||metadata?.paperColor!==null||!doc.validMetadata(metadata)||name.trim()&&!doc.validName(name))return false;
        notice="";
        const exact={metadata:doc.copy(metadata),name:name,point:Qt.point(point.x,point.y)};
        printRequest=exact;
        if(catalogProfile){
            if(!catalogProfile.available||catalogProfile.space!=="CMYK"||!/^([0-9a-f]{64})$/.test(catalogProfile.digest)||!submit({operation:"create-print-cmyk",width:width,height:height,dpi:exact.metadata.dpi,ink:[0,0,0,0],transparent:transparent,tiled:tiled,catalogProfile:{id:catalogProfile.id,digest:catalogProfile.digest}})){printRequest=null;notice="PRINT CATALOG PROFILE REFUSED";return false;}
            return true;
        }
        printSelecting=true;
        const admitted=CredenzaFilePicker.request(archive,{mode:"file",title:"CHOOSE LOCAL CMYK ICC PROFILE",extensions:["icc","icm"]},urls=>{
            if(!printSelecting||printRequest!==exact)return;
            printSelecting=false;
            if(!submit({operation:"create-print-cmyk",width:width,height:height,dpi:exact.metadata.dpi,ink:[0,0,0,0],transparent:transparent,tiled:tiled,profileUri:urls[0]})){
                printRequest=null;notice="PRINT PROFILE REQUEST REFUSED";printCreated(false);
            }
        },()=>cancelPrintSelection());
        if(!admitted){printSelecting=false;printRequest=null;notice="CREDENZA PICKER UNAVAILABLE";return false;}
        return true;
    }
    function patchPrint(ink,rect=null){
        const b=doc.selectedBoard,m=doc.printMark(b);
        if(busy||!m||!doc.printEditable(b)||!ink||ink.selectedAlpha===0)return false;
        const q=ink.cmykValues(b.id),values=["c","m","y","k"].map(k=>Math.round(q[k]*255/100));
        if(!values.every(v=>Number.isInteger(v)&&v>=0&&v<=255))return false;
        if(b.printComposite)return doc.requestPrintStack("patch",b.selectedLayerId,{rect:rect??[0,0,m.width,m.height],ink:values});
        return submit({operation:"patch-print-cmyk",image:m,rect:rect??[0,0,m.width,m.height],ink:values},b.id);
    }
    function strokePrint(r,coverage){
        if(busy||!doc.printStrokeValid(r)||typeof coverage!=="string")return false;
        const t=r.bounds;
        if(doc.selectedBoard?.printComposite)return doc.requestPrintStack("stroke",r.layerId,{rect:[t.x,t.y,t.width,t.height],ink:r.ink,coverage:coverage},r);
        return submit({operation:"stroke-print-cmyk",image:r.image,rect:[t.x,t.y,t.width,t.height],ink:r.ink,coverage:coverage},r.boardId,"","",r.serial);
    }
    function exportPrint(flatten=false){
        const b=doc.selectedBoard,m=doc.printComposite(b);
        if(!m||doc.pendingPrintStack||doc.pendingPrint||busy)return false;
        const exact={boardId:b.id,image:doc.copy(m),name:doc.label(b.id),flatten:flatten};printSelecting=true;printRequest=exact;
        const ok=CredenzaFilePicker.requestNew(archive,{kind:"new",format:"tiff",name:exact.name,title:"EXPORT NEW CMYK TIFF // NO OVERWRITE"},destination=>{
            if(!printSelecting||printRequest!==exact)return;
            printSelecting=false;printRequest=null;
            if(doc.selectedId!==exact.boardId||JSON.stringify(doc.printComposite(doc.selectedBoard))!==JSON.stringify(exact.image)||doc.pendingPrintStack||doc.pendingPrint){notice="PRINT SOURCE CHANGED // CHOOSE AGAIN";return;}
            if(!submit({operation:"export-print-cmyk",image:exact.image,name:exact.name,flatten:exact.flatten,destination:destination},exact.boardId))notice="PRINT EXPORT REFUSED";
        },()=>cancelPrintSelection(false));
        if(!ok){printSelecting=false;printRequest=null;notice="CREDENZA PICKER UNAVAILABLE";}
        return ok;
    }
    function submit(request,id="",renameFrom="",renameTo="",printSerial=0,rgbaStep=0){
        if(busy||worker.running)return false;
        pending={request:JSON.parse(JSON.stringify(request)),boardId:id,renameFrom:renameFrom,renameTo:renameTo,printSerial:printSerial,rgbaStep:rgbaStep};
        notice="";worker.running=true;return true;
    }
    function refresh(){return submit({operation:"list"});}
    function saveSelected(asNew,overrideName=""){
        const id=doc.selectedId,board=doc.selectedBoard,value=doc.exportSnapshot(id),original=doc.label(id);
        if(!board||!value||doc.pendingPrint||doc.pendingPrintStack||doc.pendingRaster){if(doc.timelapsePending(board))notice="WAIT FOR PENDING TIMELAPSE CHECKPOINTS";return false;}
        if(overrideName){if(!doc.validName(overrideName))return false;value.name=overrideName.trim();}
        return submit({operation:"save",source:asNew?null:board.archiveRef??null,document:value},id,asNew&&overrideName?original:"",asNew&&overrideName?value.name:"");
    }
    function importFileObject(mode,sourceKind){
        if(busy||!["clipboard","photo"].includes(sourceKind))return false;
        const receipt=doc.fileObjectReceipt(mode);if(!receipt)return false;
        fileObjectRequest=receipt;
        if(submit({operation:"import-file-object-"+sourceKind,targetWorking:doc.selectedBoard?.workingProfile??null},receipt.boardId))return true;
        fileObjectRequest=null;return false;
    }
    function importPicture(kind,point){if(!["clipboard","photo"].includes(kind)||!point||busy)return false;importPoint=Qt.point(point.x,point.y);if(submit({operation:"import-"+kind}))return true;importPoint=null;return false;}
    function importLocalFileObject(row,receipt){
        if(!row||!receipt||busy||exporter.busy||JSON.stringify(doc.fileObjectReceipt("new"))!==JSON.stringify(receipt)){notice="IMPORT TARGET CHANGED OR NOT READY";return false;}
        fileObjectRequest=receipt;
        if(submit({operation:"import-local-image",path:row.path,identity:row.identity,size:row.sizeBytes,modified:row.modifiedExact,change:row.changeExact,targetWorking:doc.selectedBoard?.workingProfile??null},receipt.boardId))return true;
        fileObjectRequest=null;return false;
    }
    function openLocalImage(row,point){
        if(!row||!point||busy||exporter.busy||typeof row.path!=="string"||!Array.isArray(row.identity)||!Number.isSafeInteger(row.sizeBytes))return false;
        importPoint=Qt.point(point.x,point.y);
        if(submit({operation:"open-local-image",path:row.path,identity:row.identity,size:row.sizeBytes,modified:row.modifiedExact,change:row.changeExact}))return true;
        importPoint=null;return false;
    }
    function open(ref){return !!ref&&submit({operation:"open",ref:ref});}
    Process{
        id:worker
        objectName:"soulArchiveSelectionWorker"
        command:["/usr/bin/python3","-B",Quickshell.shellPath("scripts/soul/canvas_archive.py")]
        stdinEnabled:true
        onStarted:worker.write(JSON.stringify(archive.pending.request)+"\n")
        stdout:StdioCollector{id:reply}
        onExited:code=>{
            const submitted=archive.pending;archive.pending=null;
            let result=null;try{result=JSON.parse(reply.text);}catch(error){}
            if(code!==0||!result?.ok){archive.importPoint=null;archive.fileObjectRequest=null;archive.notice=result?.reason??"ARCHIVE OUTCOME UNKNOWN";if(submitted.request.operation==="stage-rgba-affine")archive.rgbaAffineStaged(submitted.printSerial,submitted.rgbaStep,null);if(submitted.request.operation==="patch-rgba-tiled")archive.rgbaTilePatched(submitted.printSerial,submitted.rgbaStep,null);if(submitted.request.operation==="edit-print-stack")archive.doc.cancelPrintStack(submitted.printSerial,archive.notice);if(submitted.request.operation==="stroke-print-cmyk"&&archive.doc.pendingPrint?.serial===submitted.printSerial)archive.doc.cancelPrintStroke();if(submitted.request.operation==="create-print-cmyk"){archive.printRequest=null;archive.printCreated(false);}return;}
            if(Array.isArray(result.entries))archive.entries=result.entries;
            if(submitted.request.operation==="save"){
                if(!archive.doc.acceptArchived(submitted.boardId,result.entry.ref)){archive.notice="SAVED TO LIBRARY // BOARD CLOSED";return;}
                if(submitted.renameTo&&archive.doc.label(submitted.boardId)===submitted.renameFrom)archive.doc.rename(submitted.boardId,submitted.renameTo);
                archive.notice="SAVED // "+result.entry.document.name+" R"+result.entry.ref.revision;
            }else if(submitted.request.operation==="open"){
                archive.notice=archive.doc.openArchived(result.entry,result.assetSources??{})?"OPENED // "+result.entry.document.name:"OPEN REFUSED";
            }else if(submitted.request.operation==="open-local-image"){
                const point=archive.importPoint;archive.importPoint=null;
                const target=result.fileTarget;
                for(const id of Object.keys(exporter.fileTargets))if(doc.openBoardIds.includes(id)&&exporter.fileTarget(id).path===target.path){archive.notice="FILE ALREADY OPEN // SELECT ITS EXISTING CANVAS";return;}
                if(point&&doc.importImage(result.image,result.source,point.x,point.y,"Opened",result.working??null)){
                    archive.notice=result.requiresSaveAs?"OPENED FLATTENED RGB // ORIGINAL CMYK PROFILE UNKNOWN; USE SAVE AS":
                        exporter.bindFileTarget(doc.selectedId,target,result.openedOutputProfile?{output:result.openedOutputProfile,embed:true,flattenedCmyk:true}:null)?"OPENED LOCAL FILE // FLATTENED ARTWORK":"OPENED ARTWORK // FILE ASSOCIATION REFUSED";
                }else archive.notice="OPEN REJECTED // NO DOCUMENT CHANGE";
            }else if(submitted.request.operation==="create-print-cmyk"){
                const q=archive.printRequest;archive.printRequest=null;
                const exactProfile=!submitted.request.catalogProfile||result.image?.cmyk?.profileSha256===submitted.request.catalogProfile.digest;
                const ok=!!q&&exactProfile&&archive.doc.createPrintCanvas(result.image,result.assetSources??result.source,q.point.x,q.point.y,q.metadata,q.name);
                archive.notice=ok?"ICC CMYK PRINT CANVAS // PROFILED PROOF":"PRINT CANVAS REFUSED";archive.printCreated(ok);
            }else if(submitted.request.operation==="stage-rgba-affine"){
                archive.notice="RGBA AFFINE PREVIEW STAGED";archive.rgbaAffineStaged(submitted.printSerial,submitted.rgbaStep,result);
            }else if(submitted.request.operation==="patch-rgba-tiled"){
                archive.notice="RGBA REGION STAGED";archive.rgbaTilePatched(submitted.printSerial,submitted.rgbaStep,result);
            }else if(submitted.request.operation==="edit-print-stack"){
                archive.notice=archive.doc.finishPrintStack(submitted.printSerial,result)?"CMYK STACK UPDATED":"PRINT STACK CHANGED // NO DOCUMENT EDIT";
            }else if(submitted.request.operation==="patch-print-cmyk"){
                archive.notice=archive.doc.applyPrintEdit(submitted.boardId,submitted.request.image,result.image,result.assetSources??result.source)?"CMYK SEPARATIONS UPDATED":"PRINT SOURCE CHANGED // NO DOCUMENT EDIT";
            }else if(submitted.request.operation==="stroke-print-cmyk"){
                archive.notice=archive.doc.finishPrintStroke(submitted.printSerial,submitted.boardId,submitted.request.image,result.image,result.assetSources??result.source)?"CMYK BRUSH SEPARATIONS UPDATED":"PRINT STROKE CANCELLED OR SOURCE CHANGED";
            }else if(submitted.request.operation==="export-print-cmyk"){
                archive.notice="EXPORTED CMYK TIFF // "+result.name;
            }else if(["import-file-object-clipboard","import-file-object-photo","import-local-image"].includes(submitted.request.operation)){
                const q=archive.fileObjectRequest;archive.fileObjectRequest=null;
                archive.notice=q&&JSON.stringify(doc.selectedBoard?.workingProfile??null)===JSON.stringify(submitted.request.targetWorking??null)&&archive.doc.acceptFileObject(q,result.image,result.source)?archive.doc.notice:"FILE OBJECT SOURCE REFUSED // NO DOCUMENT CHANGE";
            }else if(["import-clipboard","import-photo"].includes(submitted.request.operation)){
                const point=archive.importPoint;archive.importPoint=null;
                archive.notice=point&&archive.doc.importImage(result.image,result.source,point.x,point.y,submitted.request.operation==="import-clipboard"?"Clipboard":"Photo",result.working??null)?"IMAGE IMPORTED":"IMPORT REFUSED";
            }else archive.notice="LOCAL CANVAS LIBRARY";
        }
    }
}
