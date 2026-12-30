import QtQuick
import "SoulBlendPolicy.js" as Blend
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
    property bool consumed:false
    property var accumulator:null
    property var groupStack:[]
    property var output:null
    property int pixelWidth:0
    property int pixelHeight:0
    property int waitCount:0
    onSignatureChanged:schedule()
    onSourcesReadyChanged:if(sourcesReady&&!ready)schedule()
    onWidthChanged:schedule();onHeightChanged:schedule()
    Component.onCompleted:schedule()
    function schedule(){revision++;ready=false;error="";waitCount=0;if(!busy)startTimer.restart();}
    function releaseCapture(){if(capture){scratch.unloadImage(capture.url);capture=null;}}
    function fail(message){deadline.stop();releaseCapture();busy=false;ready=false;error=message;accumulator=null;groupStack=[];queue=[];}
    function abandon(){deadline.stop();releaseCapture();busy=false;accumulator=null;groupStack=[];queue=[];startTimer.restart();}
    function start(){
        if(busy||width<=0||height<=0)return;
        if(!sourcesReady){if(++waitCount<80)startTimer.restart();else fail("BLEND SOURCE NOT READY");return;}
        const w=Math.ceil(width),h=Math.ceil(height);
        if(w*h>Blend.maxPixels||sources.filter(o=>o.kind==="layer"||!o.kind).length>16||(Folders.maxDepth(sources)+1)*w*h>Blend.maxPixels*2){fail("BLEND VIEWPORT / GROUP BUFFER LIMIT");return;}
        pixelWidth=w;pixelHeight=h;queue=sources.slice();index=0;
        accumulator=new Uint8Array(w*h*4);groupStack=[];runningRevision=revision;busy=true;nextSource();
    }
    function nextSource(){
        if(runningRevision!==revision){abandon();return;}
        if(index>=queue.length){
            output=accumulator;outputRevision=runningRevision;accumulator=null;groupStack=[];queue=[];busy=false;display.requestPaint();return;
        }
        const q=queue[index],token=runningRevision;
        if(q.kind==="begin"){
            groupStack.push({id:q.id,rgba:accumulator});accumulator=new Uint8Array(pixelWidth*pixelHeight*4);index++;nextSource();return;
        }
        if(q.kind==="end"){
            const parent=groupStack.pop();if(!parent||parent.id!==q.id||!Blend.compose(parent.rgba,accumulator,q.mode,q.opacity)){fail("GROUP COMPOSITE INVALID");return;}
            accumulator=parent.rgba;index++;nextSource();return;
        }
        if(!q.item){fail("BLEND SOURCE UNAVAILABLE");return;}
        deadline.restart();
        if(!q.item.grabToImage(result=>{
            if(token!==runningRevision||!busy)return;
            if(token!==revision){abandon();return;}
            consumed=false;capture=result;scratch.loadImage(result.url);
            if(scratch.isImageLoaded(result.url))scratch.requestPaint();
        },Qt.size(pixelWidth,pixelHeight)))fail("BLEND CAPTURE REFUSED");
    }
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
            const src=Array.from(ctx.getImageData(0,0,width,height).data);
            const current=root.queue[root.index];
            if(!current||!Blend.compose(root.accumulator,src,current.mode,current.opacity)){Qt.callLater(()=>root.fail("BLEND SAMPLE INVALID"));return;}
            Qt.callLater(()=>{root.deadlineStop();root.releaseCapture();root.index++;root.nextSource();});
        }
    }
    function deadlineStop(){deadline.stop();}
    Canvas{
        id:display;objectName:root.objectPrefix+"BlendPixels"
        anchors.fill:parent;renderTarget:Canvas.Image
        onPaint:{
            const ctx=getContext("2d");ctx.reset();ctx.clearRect(0,0,width,height);
            const rgba=root.output,w=root.pixelWidth,h=root.pixelHeight;if(!rgba||rgba.length!==w*h*4)return;
            // Qt Software putImageData is not reliable. Paint exact source-over
            // RGBA runs into a clean canvas, coalescing identical pixels per row.
            for(let y=0;y<h;y++){
                let x=0;
                while(x<w){const i=(y*w+x)*4,a=rgba[i+3];if(!a){x++;continue;}
                    const r=rgba[i],g=rgba[i+1],b=rgba[i+2],start=x;x++;
                    while(x<w){const j=(y*w+x)*4;if(rgba[j]!==r||rgba[j+1]!==g||rgba[j+2]!==b||rgba[j+3]!==a)break;x++;}
                    ctx.fillStyle="rgba("+r+","+g+","+b+","+(a/255)+")";ctx.fillRect(start,y,x-start,1);
                }
            }
        }
        onPainted:if(root.outputRevision===root.revision&&!root.busy)root.ready=true
    }
    Text{anchors.centerIn:parent;visible:root.error!=="";text:root.error;color:"#f2be4e";font.pixelSize:10}
}
