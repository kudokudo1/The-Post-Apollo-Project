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
    property bool publishing:false
    property real frameIndex:0
    property string previousHead:""
    readonly property bool busy:request!==null
    readonly property bool canCancel:busy&&!choosing&&!stopReason
    property string notice:""
    function start(view,cropMode="canvas",maxSide=1280,fps=12,background="guide"){
        if(!view||busy||worker.running||!["canvas","selection"].includes(cropMode)||![320,640,1280].includes(maxSide)||![6,12,24].includes(fps)||!["guide","neutral"].includes(background))return false;
        const b=doc.selectedBoard,t=b?.timelapse,count=Timelapse.count(t);if(!t||count<2||doc.timelapsePending(b)){notice=doc.timelapsePending(b)?"WAIT FOR PENDING TIMELAPSE CHECKPOINTS":"RECORD AT LEAST TWO ARTWORK CHECKPOINTS";return false;}
        const r=doc.activeRegion?.bounds,crop=cropMode==="selection"?r?{x:r.x,y:r.y,width:r.w,height:r.h}:null:null;
        if(cropMode==="selection"&&!crop){notice="SELECT A CANVAS REGION FIRST";return false;}
        const w=crop?.width??doc.boardWidth(b),h=crop?.height??doc.boardHeight(b),scale=maxSide/Math.max(w,h);
        const width=Math.max(2,Math.round(w*scale/2)*2),height=Math.max(2,Math.round(h*scale/2)*2);
        let guide=null;if(background==="guide"&&(t.version===2||t.frames.some(f=>!f.paperColor))){
            const mode=b.skyGuide??null,astro=mode&&["fixed","live"].includes(mode.mode);
            const missing=!!astro&&(!view||view.guideReceiptKey!==(view.guideExpectedKey??JSON.stringify(mode))||!view.guideSampledUtc);
            guide=missing?{missing:true}:{seed:b.skySeed??0,mode:mode,stars:astro?view.guideStars:[],bodies:astro?view.guideBodies:[],iss:astro?view.guideIss:null,coverage:b.guideOpacity??40};
        }
        request={record:JSON.parse(JSON.stringify(t)),draftIds:doc.layerList(b).filter(l=>l.draftLayer===true).map(l=>l.id),assets:t.version===2?{}:JSON.parse(JSON.stringify(b.assetSources??{})),crop:crop,guide:guide,header:{width:width,height:height,fps:fps,count:count,name:doc.label(b.id)}};
        renderHost=view;result=null;stopReason="";choosing=false;publishing=false;frameIndex=0;previousHead="0".repeat(64);notice="RENDERING CANVAS VIDEO // "+width+" × "+height;worker.running=true;return true;
    }
    function abort(reason){if(!busy)return false;if(CredenzaFilePicker.owns(root))CredenzaFilePicker.cancel(root,false);stopReason=reason;capture.retire();reader.retire();worker.running=false;notice=reason;return true;}
    function cancel(){return canCancel?abort("TIMELAPSE VIDEO CANCELLED"):false;}
    function cancelForWindowClose(){return busy&&!publishing?abort("TIMELAPSE EXPORT CANCELLED // WINDOW CLOSED"):false;}
    function handle(line){
        let m;try{m=JSON.parse(line);}catch(e){return;}
        if(!busy)return;
        if(m.event==="ready"){
            const q=request,i=m.index;
            if(i===q.header.count&&i===frameIndex){reader.retire();choosing=true;notice="ENCODING MP4 // CHOOSE NEW FILE";worker.write('{"end":true}\n');return;}
            if(!Number.isSafeInteger(i)||i<0||i>=q.header.count||i!==frameIndex){abort("INVALID VIDEO FRAME ACK");return;}
            notice="RENDERING TIMELAPSE // "+(i+1)+" / "+q.header.count;
            if(q.record.version===2){
                if(!reader.request(q.record,i))abort("TIMELAPSE FRAME READ REFUSED");
            }else renderFrame(Timelapse.materialize(q.record,i,q.assets));
        }else if(m.event==="destination-ready"){
            if(fixtureOutput||!choosing||!worker.running||CredenzaFilePicker.owns(root)){abort("INVALID VIDEO DESTINATION REQUEST");return;}
            const q=request;
            if(!CredenzaFilePicker.requestNew(root,{kind:"new",format:"mp4",name:q.header.name+"-timelapse",title:"EXPORT NEW TIMELAPSE MP4 // NO OVERWRITE"},destination=>{
                if(request!==q||!choosing||!worker.running){abort("TIMELAPSE DESTINATION CONTEXT CHANGED");return;}
                publishing=true;worker.write(JSON.stringify({destination:destination})+"\n");notice="PUBLISHING NEW MP4";
            },()=>abort("TIMELAPSE EXPORT CANCELLED")))abort("CREDENZA PICKER UNAVAILABLE");
        }else if(m.event==="result")result=m;
    }
    Component.onDestruction:if(CredenzaFilePicker.owns(root))CredenzaFilePicker.cancel(root,false)
    function renderFrame(b){
        if(!busy||!b){abort("TIMELAPSE FRAME REFUSED");return;}
        const q=request,crop=q.crop??{x:0,y:0,width:b.width,height:b.height};
        if(q.guide?.missing&&!b.metadata?.paperColor){abort("ASTRO GUIDE NOT READY // CHOOSE NEUTRAL OR WAIT");return;}
        if(!capture.start(b,crop,q.header.width,q.header.height,q.guide?.missing?null:q.guide,frameIndex,q.draftIds))abort("TIMELAPSE FRAME REFUSED");
    }
    SoulTimelapseFrameReader{
        id:reader
        onReceived:r=>{
            if(!root.busy)return;
            if(r.previousSha256!==root.previousHead||root.frameIndex===root.request.header.count-1&&r.headSha256!==root.request.record.headSha256){root.abort("TIMELAPSE CHAIN MISMATCH");return;}
            root.previousHead=r.headSha256;
            root.renderFrame(Timelapse.materialize(r.record,0,r.assetSources??{}));
        }
        onRefused:reason=>root.abort(reason)
    }
    SoulTimelapseFrameCapture{id:capture;parent:root.renderHost??root;onFrameReady:frame=>{if(root.busy&&worker.running){root.frameIndex++;worker.write(JSON.stringify(frame)+"\n");}}onRefused:reason=>root.abort(reason)}
    Process{
        id:worker
        objectName:"soulTimelapseSelectionWorker"
        command:["/usr/bin/python3","-B",Quickshell.shellPath("scripts/soul/timelapse_video.py")].concat(root.fixtureOutput?["--fixture-output",root.fixtureOutput]:["--selected-destination"])
        stdinEnabled:true
        onStarted:if(root.request)write(JSON.stringify(root.request.header)+"\n");else running=false
        stdout:SplitParser{onRead:line=>root.handle(line)}
        onExited:code=>{
            if(!root.busy)return;if(CredenzaFilePicker.owns(root))CredenzaFilePicker.cancel(root,false);capture.retire();reader.retire();root.renderHost=null;root.request=null;root.choosing=false;root.publishing=false;
            if(root.stopReason){root.notice=root.stopReason;root.stopReason="";return;}
            const r=root.result;root.notice=code===0&&r?.ok?"TIMELAPSE MP4 SAVED // "+r.name+" // "+r.count+" FRAMES":r?.reason??"TIMELAPSE VIDEO OUTCOME UNKNOWN";
        }
    }
}
