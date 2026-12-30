import QtQuick
import Quickshell
import Quickshell.Io
import "../components"
import "SoulTimelapsePolicy.js" as Timelapse
Item{
    id:root
    required property var doc
    property string fixtureOutput:"" // explicit disposable native fixture only
    property var request:null
    property Item renderHost:null
    property var result:null
    property string stopReason:""
    property bool choosing:false
    readonly property bool busy:request!==null
    readonly property bool canCancel:busy&&!choosing&&!stopReason
    property string notice:""
    function start(view,cropMode="canvas",maxSide=1280,fps=12,background="guide"){
        if(!view||busy||worker.running||!["canvas","selection"].includes(cropMode)||![320,640,1280].includes(maxSide)||![6,12,24].includes(fps)||!["guide","neutral"].includes(background))return false;
        const b=doc.selectedBoard,t=b?.timelapse;if(!t||t.frames.length<2){notice="RECORD AT LEAST TWO ARTWORK CHECKPOINTS";return false;}
        const r=doc.activeRegion?.bounds,crop=cropMode==="selection"?r?{x:r.x,y:r.y,width:r.w,height:r.h}:null:null;
        if(cropMode==="selection"&&!crop){notice="SELECT A CANVAS REGION FIRST";return false;}
        const w=crop?.width??doc.boardWidth(b),h=crop?.height??doc.boardHeight(b),scale=maxSide/Math.max(w,h);
        const width=Math.max(2,Math.round(w*scale/2)*2),height=Math.max(2,Math.round(h*scale/2)*2);
        let guide=null;if(background==="guide"&&t.frames.some(f=>!f.paperColor)){
            const mode=b.skyGuide??null,astro=mode&&["fixed","live"].includes(mode.mode);
            if(astro&&(!view||view.guideReceiptKey!==(view.guideExpectedKey??JSON.stringify(mode))||!view.guideSampledUtc)){notice="ASTRO GUIDE NOT READY // CHOOSE NEUTRAL OR WAIT";return false;}
            guide={seed:b.skySeed??0,mode:mode,stars:astro?view.guideStars:[],bodies:astro?view.guideBodies:[],iss:astro?view.guideIss:null,coverage:b.guideOpacity??40};
        }
        request={record:JSON.parse(JSON.stringify(t)),draftIds:doc.layerList(b).filter(l=>l.draftLayer===true).map(l=>l.id),assets:JSON.parse(JSON.stringify(b.assetSources??{})),crop:crop,guide:guide,header:{width:width,height:height,fps:fps,count:t.frames.length,name:doc.label(b.id)}};
        renderHost=view;result=null;stopReason="";choosing=false;notice="RENDERING CANVAS VIDEO // "+width+" × "+height;worker.running=true;return true;
    }
    function abort(reason){if(!busy)return false;stopReason=reason;capture.retire();worker.running=false;notice=reason;return true;}
    function cancel(){return canCancel?abort("TIMELAPSE VIDEO CANCELLED"):false;}
    function handle(line){
        let m;try{m=JSON.parse(line);}catch(e){return;}
        if(!busy)return;
        if(m.event==="ready"){
            const q=request,i=m.index;
            if(i===q.header.count){choosing=true;notice="ENCODING MP4 // CHOOSE NEW FILE";worker.write('{"end":true}\n');return;}
            if(!Number.isInteger(i)||i<0||i>=q.header.count){abort("INVALID VIDEO FRAME ACK");return;}
            const b=Timelapse.materialize(q.record,i,q.assets),crop=q.crop??{x:0,y:0,width:b?.width??1,height:b?.height??1};
            notice="RENDERING TIMELAPSE // "+(i+1)+" / "+q.header.count;
            if(!capture.start(b,crop,q.header.width,q.header.height,q.guide,i,q.draftIds))abort("TIMELAPSE FRAME REFUSED");
        }else if(m.event==="result")result=m;
    }
    SoulTimelapseFrameCapture{id:capture;parent:root.renderHost??root;onFrameReady:frame=>{if(root.busy&&worker.running)worker.write(JSON.stringify(frame)+"\n");}onRefused:reason=>root.abort(reason)}
    Process{
        id:worker
        command:["/usr/bin/python3","-B",Quickshell.shellPath("scripts/soul/timelapse_video.py")].concat(root.fixtureOutput?["--fixture-output",root.fixtureOutput]:[])
        stdinEnabled:true
        onStarted:if(root.request)write(JSON.stringify(root.request.header)+"\n");else running=false
        stdout:SplitParser{onRead:line=>root.handle(line)}
        onExited:code=>{
            if(!root.busy)return;capture.retire();root.renderHost=null;root.request=null;root.choosing=false;
            if(root.stopReason){root.notice=root.stopReason;root.stopReason="";return;}
            const r=root.result;root.notice=code===0&&r?.ok?"TIMELAPSE MP4 SAVED // "+r.name+" // "+r.count+" FRAMES":r?.reason??"TIMELAPSE VIDEO OUTCOME UNKNOWN";
        }
    }
}
