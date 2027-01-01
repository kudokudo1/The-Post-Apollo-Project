import QtQuick
import "SoulBlendPolicy.js" as Blend
import "SoulAdjustmentPolicy.js" as Adjustment
import "SoulFolderPolicy.js" as Folders
// Actual shared artwork composition only when a non-normal mode is present.
// Layer sources are the same native image/vector renderer, isolated at raw
// opacity. Capture only visible viewport dimensions, never document extent.
Item{
    id:root
    required property var sources
    required property bool sourcesReady
    required property string signature
    required property string objectPrefix
    property real sourceZoom:1
    property real sourceOffsetX:0
    property real sourceOffsetY:0
    // Different board identity must never display the old completed frame.
    property int sourceScope:0
    objectName:objectPrefix+"BlendCompositor"
    property int revision:0
    property int runningRevision:-1
    property int outputRevision:-1
    property bool busy:false
    property bool ready:false
    property string error:""
    property var queue:[]
    property int index:0
    property var capture:null
    property var rawSource:null
    property string capturePhase:"artwork"
    property bool consumed:false
    property var accumulator:null
    property var groupStack:[]
    // Each completed viewport buffer owns its geometry. While fresh blend
    // pixels are prepared, the last completed buffer is reprojected into
    // current board-local coordinates, rather than stretched or displaced
    // against the independently updated selection. Only the old completed
    // buffer and one bounded staging buffer can exist.
    property var frames:[null,null]
    property int frontIndex:0
    property int stagingIndex:-1
    property var runningProjection:null
    property int pixelWidth:0
    property int pixelHeight:0
    property int waitCount:0
    property var pendingTransition:null
    onSignatureChanged:schedule()
    onSourceScopeChanged:retireScope()
    onSourcesReadyChanged:if(sourcesReady&&!ready)schedule()
    onWidthChanged:schedule();onHeightChanged:schedule()
    Component.onCompleted:schedule()
    function discardStaging(){
        if(stagingIndex<0)return;
        const slots=frames.slice();slots[stagingIndex]=null;stagingIndex=-1;frames=slots;
    }
    function retireScope(){
        revision++;transitionTimer.stop();pendingTransition=null;deadline.stop();releaseCapture();busy=false;runningRevision=-1;
        queue=[];accumulator=null;rawSource=null;groupStack=[];runningProjection=null;frames=[null,null];
        frontIndex=0;stagingIndex=-1;outputRevision=-1;ready=false;error="";waitCount=0;
        startTimer.restart();
    }
    function schedule(){revision++;discardStaging();ready=false;error="";waitCount=0;if(!busy)startTimer.restart();}
    function releaseCapture(){if(capture){scratch.unloadImage(capture.url);capture=null;}}
    function fail(message){transitionTimer.stop();pendingTransition=null;deadline.stop();releaseCapture();discardStaging();busy=false;ready=false;error=message;accumulator=null;rawSource=null;groupStack=[];queue=[];}
    function abandon(){transitionTimer.stop();pendingTransition=null;deadline.stop();releaseCapture();busy=false;accumulator=null;rawSource=null;groupStack=[];queue=[];startTimer.restart();}
    function start(){
        if(busy||width<=0||height<=0)return;
        if(!sourcesReady){if(++waitCount<80)startTimer.restart();else fail("BLEND SOURCE NOT READY");return;}
        const w=Math.ceil(width),h=Math.ceil(height);
        if(w*h>Blend.maxPixels||sources.filter(o=>o.kind==="layer"||o.kind==="adjustment"||!o.kind).length>16||(Folders.maxDepth(sources)+1)*w*h>Blend.maxPixels*2){fail("BLEND VIEWPORT / GROUP BUFFER LIMIT");return;}
        pixelWidth=w;pixelHeight=h;queue=sources.slice();index=0;
        runningProjection={zoom:sourceZoom,x:sourceOffsetX,y:sourceOffsetY};
        accumulator=new Uint8Array(w*h*4);groupStack=[];runningRevision=revision;busy=true;nextSource();
    }
    function nextSource(){
        if(runningRevision!==revision){abandon();return;}
        if(index>=queue.length){
            const next=1-frontIndex,slots=frames.slice();
            slots[next]={revision:runningRevision,w:pixelWidth,h:pixelHeight,zoom:runningProjection.zoom,x:runningProjection.x,y:runningProjection.y,rgba:accumulator};
            stagingIndex=next;accumulator=null;groupStack=[];queue=[];busy=false;frames=slots;return;
        }
        const q=queue[index],token=runningRevision;
        if(q.kind==="begin"){
            groupStack.push({id:q.id,rgba:accumulator,passThrough:q.passThrough===true});accumulator=q.passThrough===true?new Uint8Array(accumulator):new Uint8Array(pixelWidth*pixelHeight*4);index++;nextSource();return;
        }
        if(q.kind==="end"){if(q.maskItem)captureItem(q.maskItem,"group-end-mask",token);else finishGroup(q,null);return;}
        if(q.kind==="group-mask"){captureItem(q.maskItem,"group-base-mask",token);return;}
        if(q.kind==="adjustment"){if(q.maskItem){captureItem(q.maskItem,"adjustment-mask",token);return;}if(!Adjustment.apply(accumulator,q.recipe,q.opacity)){fail("INVALID ADJUSTMENT");return;}index++;nextSource();return;}
        rawSource=null;captureItem(q.item,"artwork",token);
    }
    function finishGroup(q,mask){
        const parent=groupStack.pop();
        if(!parent||parent.id!==q.id||parent.passThrough!==(q.mode==="pass-through")||!(parent.passThrough?Blend.mixBackdrop(parent.rgba,accumulator,q.opacity,mask):(!mask||Blend.applyMask(accumulator,mask))&&Blend.compose(parent.rgba,accumulator,q.mode,q.opacity))){fail("GROUP COMPOSITE INVALID");return;}
        accumulator=parent.rgba;index++;nextSource();
    }
    function captureItem(item,phase,token){
        if(!item){fail("BLEND SOURCE UNAVAILABLE");return;}capturePhase=phase;
        deadline.restart();
        if(!item.grabToImage(result=>{
            if(token!==runningRevision||!busy)return;
            if(token!==revision){abandon();return;}
            consumed=false;capture=result;scratch.loadImage(result.url);
            if(scratch.isImageLoaded(result.url))scratch.requestPaint();
        },Qt.size(pixelWidth,pixelHeight)))fail("BLEND CAPTURE REFUSED");
    }
    // Keep deferred canvas transitions owned by the compositor lifetime.
    // A detached Qt.callLater closure can outlive a Loader's old instance.
    function deferTransition(callback){pendingTransition=callback;transitionTimer.restart();}
    Timer{id:transitionTimer;interval:0;onTriggered:{
        const callback=root.pendingTransition;root.pendingTransition=null;
        if(callback)callback();
    }}
    Timer{id:startTimer;interval:35;onTriggered:root.start()}
    Timer{id:deadline;interval:3000;onTriggered:root.fail("BLEND CAPTURE TIMEOUT")}
    Canvas{
        id:scratch
        x:-width-2;width:root.pixelWidth;height:root.pixelHeight
        renderTarget:Canvas.Image
        onImageLoaded:requestPaint()
        onPaint:{
            if(!root.busy||!root.capture||root.consumed||!isImageLoaded(root.capture.url))return;
            root.consumed=true;
            const ctx=getContext("2d");ctx.reset();ctx.clearRect(0,0,width,height);ctx.drawImage(root.capture.url,0,0,width,height);
            let src=new Uint8Array(ctx.getImageData(0,0,width,height).data);
            const current=root.queue[root.index];
            const token=root.runningRevision;
            if(current&&["group-end-mask","group-base-mask"].includes(root.capturePhase)){
                const end=root.capturePhase==="group-end-mask";
                root.deferTransition(()=>{if(!root.busy||token!==root.runningRevision)return;if(token!==root.revision){root.abandon();return;}root.deadlineStop();root.releaseCapture();if(end){root.finishGroup(current,src);return;}if(!Blend.applyMask(root.accumulator,src)){root.fail("FOLDER MASK SAMPLE INVALID");return;}root.index++;root.nextSource();});return;
            }
            if(current&&root.capturePhase==="adjustment-mask"){
                const ok=Adjustment.apply(root.accumulator,current.recipe,current.opacity,src);
                root.deferTransition(()=>{if(!root.busy||token!==root.runningRevision)return;if(token!==root.revision){root.abandon();return;}if(!ok){root.fail("ADJUSTMENT MASK SAMPLE INVALID");return;}root.deadlineStop();root.releaseCapture();root.index++;root.nextSource();});return;
            }
            if(current&&root.capturePhase==="artwork"&&current.maskItem){root.rawSource=src;root.deferTransition(()=>{if(!root.busy||token!==root.runningRevision)return;if(token!==root.revision){root.abandon();return;}root.deadlineStop();root.releaseCapture();root.captureItem(current.maskItem,"mask",token);});return;}
            if(root.capturePhase==="mask"){if(!Blend.applyMask(root.rawSource,src)){root.deferTransition(()=>{if(root.busy&&token===root.runningRevision)root.fail("LAYER MASK SAMPLE INVALID");});return;}src=root.rawSource;root.rawSource=null;}
            if(!current||!(current.clipped?Blend.clipCompose(root.accumulator,src,current.mode,current.opacity):Blend.compose(root.accumulator,src,current.mode,current.opacity))){
                root.deferTransition(()=>{if(root.busy&&token===root.runningRevision){if(token===root.revision)root.fail("BLEND SAMPLE INVALID");else root.abandon();}});return;
            }
            root.deferTransition(()=>{
                if(!root.busy||token!==root.runningRevision)return;
                if(token!==root.revision){root.abandon();return;}
                root.deadlineStop();root.releaseCapture();root.index++;root.nextSource();
            });
        }
    }
    function deadlineStop(){deadline.stop();}
    function presented(index,rendered){
        if(index!==stagingIndex||frames[index]?.revision!==rendered)return;
        if(rendered!==revision||busy)return;
        const old=frontIndex,slots=frames.slice();
        outputRevision=rendered;frontIndex=index;stagingIndex=-1;slots[old]=null;frames=slots;ready=true;
    }
    Repeater{
        model:2
        Loader{
            id:buffer
            required property int index
            readonly property var frame:root.frames[index]
            readonly property bool front:index===root.frontIndex
            readonly property real ratio:frame&&frame.zoom>0?root.sourceZoom/frame.zoom:1
            active:!!frame
            // Paint staging pixels out of the visible clip, then atomically
            // switch to the fully painted buffer. Never present partial bytes.
            x:front&&frame?frame.x*ratio-root.sourceOffsetX:-width-2
            y:front&&frame?frame.y*ratio-root.sourceOffsetY:0
            width:frame?.w??0;height:frame?.h??0
            scale:front?ratio:1;transformOrigin:Item.TopLeft
            opacity:front?1:0
            sourceComponent:Canvas{
                id:display
                objectName:buffer.front?root.objectPrefix+"BlendPixels":root.objectPrefix+"BlendStaging"
                anchors.fill:parent;renderTarget:Canvas.Image
                readonly property var frame:buffer.frame
                property int rendered:-1
                onFrameChanged:requestPaint();onWidthChanged:requestPaint();onHeightChanged:requestPaint()
                Component.onCompleted:requestPaint()
                onPaint:{
                    const ctx=getContext("2d");ctx.reset();ctx.clearRect(0,0,width,height);
                    const f=frame;if(!f||f.rgba.length!==f.w*f.h*4)return;
                    const rgba=f.rgba,w=f.w,h=f.h;
                    // Qt Software putImageData is not reliable. Paint exact
                    // source-over RGBA runs into the bounded backing store.
                    for(let y=0;y<h;y++){
                        let x=0;
                        while(x<w){
                            const i=(y*w+x)*4,a=rgba[i+3];if(!a){x++;continue;}
                            const r=rgba[i],g=rgba[i+1],b=rgba[i+2],start=x;x++;
                            while(x<w){const j=(y*w+x)*4;if(rgba[j]!==r||rgba[j+1]!==g||rgba[j+2]!==b||rgba[j+3]!==a)break;x++;}
                            ctx.fillStyle="rgba("+r+","+g+","+b+","+(a/255)+")";ctx.fillRect(start,y,x-start,1);
                        }
                    }
                    rendered=f.revision;
                }
                onPainted:root.presented(buffer.index,rendered)
            }
        }
    }
    Text{anchors.centerIn:parent;visible:root.error!=="";text:root.error;color:"#f2be4e";font.pixelSize:10}
}
