import QtQuick
import Quickshell
import Quickshell.Io
import "../components"

// Separate explicit export owner. Native document Save/Save As never crosses
// this path; only an immutable artwork snapshot and chosen export format do.
Item{
    id:root
    required property var doc
    property var request:null
    readonly property bool busy:request!==null
    property bool choosing:false
    property string stopReason:""
    readonly property bool canCancel:busy&&!choosing&&!stopReason
    property string notice:""
    function start(format,background,view=null){
        if(busy||worker.running||!["png","jpeg","webp","svg"].includes(format)||!["paper","guide","alpha"].includes(background)||
            format==="jpeg"&&background==="alpha")return false;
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
        request={board:JSON.parse(JSON.stringify(b)),layers:JSON.parse(JSON.stringify(doc.layerList(b))),guide:guide,
            header:{format:format,width:w,height:h,dpi:b.metadata?.dpi??96,paper:background==="paper"?(b.metadata?.paperColor??"#ffffff"):background==="guide"?String(Colors.black):null,name:doc.label(b.id)}};
        choosing=false;stopReason="";notice="RENDERING ARTWORK // "+w+" × "+h;worker.running=true;return true;
    }
    function abort(reason){if(!busy)return false;stopReason=reason;capture.retire();worker.running=false;notice=reason;return true;}
    function cancel(){return canCancel?abort("EXPORT CANCELLED"):false;}
    SoulCanvasExportCapture{
        id:capture
        onTileReady:record=>{if(root.request&&worker.running)worker.write(JSON.stringify(record)+"\n");}
        onCompleted:{if(root.request&&worker.running){worker.write('{"end":true}\n');root.choosing=true;root.notice="CHOOSE NEW EXPORT FILE // EXISTING FILES ARE NOT REPLACED";}}
        onRefused:reason=>root.abort(reason)
    }
    Process{
        id:worker
        command:["/usr/bin/python3","-B",Quickshell.shellPath("scripts/soul/canvas_export.py")]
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
            capture.retire();root.request=null;root.choosing=false;
            if(root.stopReason){root.notice=root.stopReason;root.stopReason="";return;}
            let r=null;try{r=JSON.parse(reply.text);}catch(error){}
            root.notice=code===0&&r?.ok?"EXPORTED // "+r.name+" // "+r.width+" × "+r.height:r?.reason??"EXPORT OUTCOME UNKNOWN";
        }
    }
}
