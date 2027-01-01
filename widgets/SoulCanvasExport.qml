import QtQuick
import Quickshell
import Quickshell.Io
import "../components"
import "SoulExportScopePolicy.js" as Scope
import "SoulDraftLayerPolicy.js" as Draft

// Explicit local Save As or app handoff. Native editable Save/Save Duplicate
// never crosses this path; only a captured immutable artwork snapshot does.
Item{
    id:root
    required property var doc
    property var destinationPicker:null
    property var request:null
    readonly property bool busy:request!==null
    property bool choosing:false
    property bool committing:false
    property string stopReason:""
    readonly property bool canCancel:busy&&!choosing&&!committing&&!stopReason
    property string notice:""
    // Session-owned file receipts only. Never trust a pathname from an archived document.
    property var fileTargets:({})
    property var fileTargetColors:({})
    property var cmykBaselines:({})
    property var pendingReseparation:null
    Connections{target:root.doc;function onSelectedIdChanged(){root.pendingReseparation=null;}}
    // Match the immutable renderer inputs, not UI selection, view, proof or
    // history. Only compare on explicit Save, never on each drawing event.
    function inkSignature(b,layers=null){
        if(!b)return "";
        return JSON.stringify([doc.boardWidth(b),doc.boardHeight(b),b.metadata?.dpi??96,b.metadata?.paperColor??"#ffffff",
            b.workingProfile??null,b.printComposite??null,b.layerFolders??[],Draft.exportLayers(layers??doc.layerList(b))]);
    }
    function pendingInk(){return !!(doc.pendingStroke||doc.pendingRaster||doc.pendingPrint||doc.pendingPrintStack||doc.pendingGradient||doc.pendingBlend||doc.transformDraft||doc.tabletStrokePreviews?.length);}

    function fileTarget(id=doc.selectedId){return fileTargets[id]??null;}
    function bindFileTarget(id,target,colors=null,signature=null){
        if(!doc.board(id)||!target||typeof target.path!=="string"||!target.path.startsWith("/")||!["png","jpeg","webp","svg","gif","tiff"].includes(target.format)||!["paper","guide","alpha"].includes(target.background)||!Array.isArray(target.file)||!Array.isArray(target.parent)||!(/^[a-f0-9]{64}$/).test(target.sha256))return false;
        // A second open board must not acquire the same local path silently.
        for(const other of Object.keys(fileTargets))if(other!==id&&doc.openBoardIds.includes(other)&&fileTargets[other].path===target.path)return false;
        if(colors&&colors.output&&!doc.validProofProfile(colors.output)||colors&&colors.embed!==null&&typeof colors.embed!=="boolean")return false;
        const next=Object.assign({},fileTargets),colorNext=Object.assign({},fileTargetColors),baselines=Object.assign({},cmykBaselines);
        for(const other of Object.keys(next))if(other!==id&&next[other].path===target.path){delete next[other];delete colorNext[other];delete baselines[other];}
        next[id]=target;fileTargets=next;colorNext[id]=colors?JSON.parse(JSON.stringify(colors)):null;fileTargetColors=colorNext;if(colors?.output?.space==="CMYK")baselines[id]=signature??inkSignature(doc.board(id));else delete baselines[id];cmykBaselines=baselines;return true;
    }
    function saveKnown(view){
        const id=doc.selectedId,target=fileTarget(),colors=fileTargetColors[id];
        if(!target||busy||pendingReseparation||pendingInk())return false;
        if(colors?.output?.space==="CMYK"){
            const signature=inkSignature(doc.selectedBoard);
            if(cmykBaselines[id]===signature){notice="NO ARTWORK CHANGES // ORIGINAL CMYK FILE NOT REWRITTEN";return true;}
            if(colors.flattenedCmyk){pendingReseparation={id:id,target:target,colors:colors,signature:signature};notice="CMYK RE-SEPARATION REVIEW REQUIRED";return true;}
        }
        return start(target.format,target.background,view,false,target,colors?.output??null,colors?.embed??null);
    }
    function cancelReseparation(){pendingReseparation=null;notice="ORIGINAL CMYK FILE UNCHANGED";}
    function confirmReseparation(view){
        const q=pendingReseparation;pendingReseparation=null;
        if(!q||busy||pendingInk()||q.id!==doc.selectedId||q.target!==fileTarget()||q.colors!==fileTargetColors[q.id]||q.signature!==inkSignature(doc.selectedBoard)){notice="CANVAS OR FILE CHANGED // REVIEW AGAIN";return false;}
        return start(q.target.format,q.target.background,view,false,q.target,q.colors.output,q.colors.embed,q);
    }
    function startApplication(background,view=null){return start("png",background,view,true);}
    function start(format,background,view=null,application=false,target=null,output=null,embed=null,review=null){
        if((application&&(format!=="png"||background==="guide"))||busy||worker.running||!["png","jpeg","webp","svg","gif","tiff"].includes(format)||!["paper","guide","alpha"].includes(background)||
            ["jpeg","gif"].includes(format)&&background==="alpha")return false;
        const b=doc.selectedBoard,w=doc.boardWidth(b),h=doc.boardHeight(b);
        if(!b||!Number.isInteger(w)||!Number.isInteger(h)||w<1||h<1||w>8192||h>8192||w*h>16777216){
            notice="EXPORT LIMITED TO 16M PIXELS // MAX SIDE 8192";return false;
        }
        if(target&&fileTargetColors[b.id]?.flattenedCmyk&&(!review||review.id!==b.id||review.target!==target||review.signature!==inkSignature(b))){notice="CMYK RE-SEPARATION REVIEW REQUIRED";return false;}
        if(output&&(!doc.validProofProfile(output)||application||!target&&JSON.stringify(output)!==JSON.stringify(b.proofProfile??null))){notice="SAVED OUTPUT ICC REQUIRED";return false;}
        if(output&&(format==="gif"||output.space==="CMYK"&&(!["jpeg","tiff"].includes(format)||background!=="paper"))){notice=output.space==="CMYK"?"CMYK OUTPUT // OPAQUE JPEG OR TIFF":"GIF DOES NOT SUPPORT OUTPUT ICC";return false;}
        if(embed!==null&&typeof embed!=="boolean")return false;
        let guide=null;
        if(background==="guide"&&(b.workingProfile||output)){notice="ICC EXPORT // CHOOSE PAPER OR TRANSPARENCY";return false;}
        if(background==="guide"){
            const mode=b.skyGuide??null,astro=mode&&["fixed","live"].includes(mode.mode);
            if(astro&&(!view||view.guideReceiptKey!==(view.guideExpectedKey??JSON.stringify(mode))||!view.guideSampledUtc)){
                notice="NO CURRENT ASTROTERM GUIDE RECEIPT // EXPORT REFUSED";return false;
            }
            guide={seed:b.skySeed??0,mode:mode,stars:astro?view.guideStars:[],bodies:astro?view.guideBodies:[],iss:astro?view.guideIss:null,coverage:b.guideOpacity??40};
        }
        request={application:application,board:JSON.parse(JSON.stringify(b)),layers:JSON.parse(JSON.stringify(doc.layerList(b))),guide:guide,
            header:{format:format,width:w,height:h,dpi:b.metadata?.dpi??96,paper:background==="paper"?(b.metadata?.paperColor??"#ffffff"):background==="guide"?String(Colors.black):null,name:doc.label(b.id),background:background,target:target}};
        if(b.workingProfile)request.header.workingProfile=JSON.parse(JSON.stringify(b.workingProfile));
        if(output)request.header.outputProfile=JSON.parse(JSON.stringify(output));
        if(embed!==null)request.header.embedIcc=embed;
        choosing=false;committing=false;stopReason="";
        // The actual artwork snapshot is already detached from the live
        // canvas. First-party destination choice happens before capture or
        // worker launch, so Cancel never starts a render or touches a file.
        if(!application&&!target){
            const q=request;
            choosing=true;notice="CHOOSE NEW SAVE AS FILE IN CREDENZA // EXISTING FILES ARE NOT REPLACED";
            if(typeof destinationPicker!=="function"||!destinationPicker({name:q.header.name,format,background},
                destination=>{
                    if(request!==q||!choosing)return;
                    if(!destination){cancelDestination(q);return;}
                    q.header.destination=JSON.parse(JSON.stringify(destination));choosing=false;
                    notice="RENDERING ARTWORK // "+w+" × "+h;worker.running=true;
                },()=>cancelDestination(q))){
                if(request===q){request=null;choosing=false;notice="CREDENZA SAVE PICKER UNAVAILABLE OR BUSY";}
                return false;
            }
            return true;
        }
        notice="RENDERING ARTWORK // "+w+" × "+h;worker.running=true;return true;
    }
    function cancelDestination(q){if(request!==q||!choosing)return false;request=null;choosing=false;committing=false;notice="SAVE CANCELLED";return true;}
    function scopeHeader(scope){const h={format:"png",width:scope.width,height:scope.height,dpi:scope.dpi,paper:null,name:String(scope.name||"Artwork").slice(0,48),background:"alpha",target:null};if(scope.board?.workingProfile)h.workingProfile=scope.board.workingProfile;return h;}
    function startScopeApplication(){
        if(busy||worker.running)return false;
        const b=doc.selectedBoard,l=doc.selectedLayer(b);if(!b||!l)return false;
        const scope=Scope.singleLayer(Object.assign({},b,{layers:doc.layerList(b)}),l.id);
        if(!scope.ok){notice=scope.reason;return false;}
        return startScopes([scope]);
    }
    function startPagesApplication(ids){
        if(busy||worker.running||!Array.isArray(ids)||ids.length<2||ids.length>8){notice="CHOOSE 2–8 DISTINCT OPEN CANVASES";return false;}
        const group=Scope.pages(doc,ids);if(!group.ok){notice=group.reason;return false;}
        return startScopes(group.pages);
    }
    function startScopes(scopes){
        const first=scopes[0];request={application:true,scopes:scopes,scopeIndex:0,board:first.board,layers:first.layers,guide:null,header:scopeHeader(first)};
        choosing=false;committing=false;stopReason="";notice="RENDERING ARTWORK // 1 / "+scopes.length;worker.running=true;return true;
    }
    function beginScope(){const q=request;if(!q||!worker.running)return;
        const scope=q.scopes?.[q.scopeIndex];
        worker.write(JSON.stringify(scope?scopeHeader(scope):q.header)+"\n");
        if(!(scope?capture.startScope(scope):capture.start(q.board,q.layers,q.header.width,q.header.height,q.guide)))abort("EXPORT CAPTURE REFUSED");
    }
    function abort(reason){if(!busy)return false;stopReason=reason;capture.retire();worker.running=false;notice=reason;return true;}
    function cancel(){return canCancel?abort("EXPORT CANCELLED"):false;}
    SoulCanvasExportCapture{
        id:capture
        onTileReady:record=>{if(root.request&&worker.running)worker.write(JSON.stringify(record)+"\n");}
        onCompleted:{if(root.request&&worker.running){if(!root.request.application)root.committing=true;worker.write('{"end":true}\n');if(root.request.scopes&&root.request.scopeIndex+1<root.request.scopes.length){root.request.scopeIndex++;root.notice="RENDERING ARTWORK // "+(root.request.scopeIndex+1)+" / "+root.request.scopes.length;Qt.callLater(root.beginScope);return;}root.choosing=root.request.application;root.notice=root.request.header.target?"UPDATING EXACT LOCAL FILE":root.request.application?"CHOOSE LOCAL APPLICATION // OPEN ARTWORK COPY":"WRITING NEW FILE // NO EXISTING FILE REPLACED";}}
        onRefused:reason=>root.abort(reason)
    }
    Process{
        id:worker;objectName:"soulCanvasExportProcess"
        command:["/usr/bin/python3","-B",Quickshell.shellPath(root.request?.application?"scripts/soul/canvas_app_handoff.py":"scripts/soul/canvas_export.py")].concat(root.request?.scopes?.length>1?["--pages",String(root.request.scopes.length)]:[])
        stdinEnabled:true
        onStarted:{
            if(!root.request){running=false;return;}
            root.beginScope();
        }
        stdout:StdioCollector{id:reply}
        onExited:code=>{
            if(!root.request)return;
            const application=root.request.application,boardId=root.request.board.id,signature=root.request.header.outputProfile?.space==="CMYK"?root.inkSignature(root.request.board,root.request.layers):null,colors={output:root.request.header.outputProfile??null,embed:root.request.header.embedIcc??null,flattenedCmyk:!!root.request.header.target&&root.fileTargetColors[boardId]?.flattenedCmyk===true};capture.retire();root.request=null;root.choosing=false;root.committing=false;
            if(root.stopReason){root.notice=root.stopReason;root.stopReason="";return;}
            let r=null;try{r=JSON.parse(reply.text);}catch(error){}
            if(code===0&&r?.ok&&!application&&!root.bindFileTarget(boardId,r.fileTarget,colors,signature)){root.notice="FILE SAVED // OPEN BOARD ASSOCIATION NOT CHANGED";return;}
            root.notice=code===0&&r?.ok?(application?"APP OPEN REQUESTED // ":"SAVED FILE // ")+r.name+" // "+(r.pages?String(r.pages)+" PAGES":r.width+" × "+r.height):r?.reason??"EXPORT OUTCOME UNKNOWN";
        }
    }
}
