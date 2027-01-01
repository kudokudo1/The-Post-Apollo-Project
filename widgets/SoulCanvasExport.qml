import QtQuick
import Quickshell
import Quickshell.Io
import "../components"

// Explicit local Save As or app handoff. Native editable Save/Save Duplicate
// never crosses this path; only a captured immutable artwork snapshot does.
Item{
    id:root
    required property var doc
    property var request:null
    readonly property bool busy:request!==null
    property bool choosing:false
    property string stopReason:""
    readonly property bool canCancel:busy&&!choosing&&!stopReason
    property string notice:""
    // Session-owned file receipts only. Never trust a pathname from an archived document.
    property var fileTargets:({})
    function fileTarget(id=doc.selectedId){return fileTargets[id]??null;}
    function bindFileTarget(id,target){
        if(!doc.board(id)||!target||typeof target.path!=="string"||!target.path.startsWith("/")||!["png","jpeg","webp","svg","gif"].includes(target.format)||!["paper","guide","alpha"].includes(target.background)||!Array.isArray(target.file)||!Array.isArray(target.parent)||!(/^[a-f0-9]{64}$/).test(target.sha256))return false;
        // A second open board must not acquire the same local path silently.
        for(const other of Object.keys(fileTargets))if(other!==id&&doc.openBoardIds.includes(other)&&fileTargets[other].path===target.path)return false;
        const next=Object.assign({},fileTargets);for(const other of Object.keys(next))if(other!==id&&next[other].path===target.path)delete next[other];next[id]=target;fileTargets=next;return true;
    }
    function saveKnown(view){const target=fileTarget();return target?start(target.format,target.background,view,false,target):false;}
    function startApplication(background,view=null){return start("png",background,view,true);}
    function start(format,background,view=null,application=false,target=null){
        if((application&&(format!=="png"||background==="guide"))||busy||worker.running||!["png","jpeg","webp","svg","gif"].includes(format)||!["paper","guide","alpha"].includes(background)||
            ["jpeg","gif"].includes(format)&&background==="alpha")return false;
        const b=doc.selectedBoard,w=doc.boardWidth(b),h=doc.boardHeight(b);
        if(!b||!Number.isInteger(w)||!Number.isInteger(h)||w<1||h<1||w>8192||h>8192||w*h>16777216){
            notice="EXPORT LIMITED TO 16M PIXELS // MAX SIDE 8192";return false;
        }
        let guide=null;
        if(background==="guide"){
            const mode=b.skyGuide??null,astro=mode&&["fixed","live"].includes(mode.mode);
            if(astro&&(!view||view.guideReceiptKey!==(view.guideExpectedKey??JSON.stringify(mode))||!view.guideSampledUtc)){
                notice="NO CURRENT ASTROTERM GUIDE RECEIPT // EXPORT REFUSED";return false;
            }
            guide={seed:b.skySeed??0,mode:mode,stars:astro?view.guideStars:[],bodies:astro?view.guideBodies:[],iss:astro?view.guideIss:null,coverage:b.guideOpacity??40};
        }
        request={application:application,board:JSON.parse(JSON.stringify(b)),layers:JSON.parse(JSON.stringify(doc.layerList(b))),guide:guide,
            header:{format:format,width:w,height:h,dpi:b.metadata?.dpi??96,paper:background==="paper"?(b.metadata?.paperColor??"#ffffff"):background==="guide"?String(Colors.black):null,name:doc.label(b.id),background:background,target:target}};
        choosing=false;stopReason="";notice="RENDERING ARTWORK // "+w+" × "+h;worker.running=true;return true;
    }
    function abort(reason){if(!busy)return false;stopReason=reason;capture.retire();worker.running=false;notice=reason;return true;}
    function cancel(){return canCancel?abort("EXPORT CANCELLED"):false;}
    SoulCanvasExportCapture{
        id:capture
        onTileReady:record=>{if(root.request&&worker.running)worker.write(JSON.stringify(record)+"\n");}
        onCompleted:{if(root.request&&worker.running){worker.write('{"end":true}\n');root.choosing=root.request.application||!root.request.header.target;root.notice=root.request.header.target?"UPDATING EXACT LOCAL FILE":root.request.application?"CHOOSE LOCAL APPLICATION // OPEN ARTWORK COPY":"CHOOSE NEW SAVE AS FILE // EXISTING FILES ARE NOT REPLACED";}}
        onRefused:reason=>root.abort(reason)
    }
    Process{
        id:worker
        command:["/usr/bin/python3","-B",Quickshell.shellPath(root.request?.application?"scripts/soul/canvas_app_handoff.py":"scripts/soul/canvas_export.py")]
        stdinEnabled:true
        onStarted:{
            if(!root.request){running=false;return;}
            const q=root.request;
            write(JSON.stringify(q.header)+"\n");
            if(!capture.start(q.board,q.layers,q.header.width,q.header.height,q.guide)){root.abort("EXPORT CAPTURE REFUSED");}
        }
        stdout:StdioCollector{id:reply}
        onExited:code=>{
            if(!root.request)return;
            const application=root.request.application,boardId=root.request.board.id;capture.retire();root.request=null;root.choosing=false;
            if(root.stopReason){root.notice=root.stopReason;root.stopReason="";return;}
            let r=null;try{r=JSON.parse(reply.text);}catch(error){}
            if(code===0&&r?.ok&&!application&&!root.bindFileTarget(boardId,r.fileTarget)){root.notice="FILE SAVED // OPEN BOARD ASSOCIATION NOT CHANGED";return;}
            root.notice=code===0&&r?.ok?(application?"APP OPEN REQUESTED // ":"SAVED FILE // ")+r.name+" // "+r.width+" × "+r.height:r?.reason??"EXPORT OUTCOME UNKNOWN";
        }
    }
}
