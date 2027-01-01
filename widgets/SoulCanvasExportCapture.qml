import QtQuick
import "SoulTransparencyPaint.js" as Guide
import "SoulDraftLayerPolicy.js" as Draft
import "SoulExportScopePolicy.js" as Scope

// Tile the actual shared artwork renderer at 1:1. Never sample the screen,
// guide, selected mask, pending stroke or viewport. Only one tile is live.
Item{
    id:root
    property var request:null
    property var tile:null
    property var capture:null
    property var selectedBytes:null
    property string capturePhase:"artwork"
    property bool consumed:false
    property int attempts:0
    readonly property bool busy:request!==null
    signal tileReady(var tile)
    signal completed()
    signal refused(string reason)
    x:-width-16;y:-height-16;width:tile?.width??1;height:tile?.height??1
    function start(board,layers,w,h,guide=null){return begin(board,layers,w,h,guide,null,false);}
    function startScope(scope){
        if(!scope?.ok||!["single-layer","page"].includes(scope.scope))return false;
        return begin(scope.board,scope.layers,scope.width,scope.height,null,scope.clipMask??null,scope.transparentClip===true);
    }
    function begin(board,layers,w,h,guide,clipMask,transparentClip){
        if(busy||!board||!Array.isArray(layers)||!Scope.dimensions(w,h)||clipMask&&(!clipMask.board||!Array.isArray(clipMask.layers)))return false;
        request={board:JSON.parse(JSON.stringify(board)),layers:JSON.parse(JSON.stringify(Draft.exportLayers(layers))),width:w,height:h,guide:guide?JSON.parse(JSON.stringify(guide)):null,clipMask:clipMask?JSON.parse(JSON.stringify(clipMask)):null,transparentClip:transparentClip};
        next(0,0);return true;
    }
    function next(x,y){
        if(y>=request.height){retire();completed();return;}
        tile={x:x,y:y,width:Math.min(512,request.width-x),height:Math.min(512,request.height-y)};
        attempts=0;selectedBytes=null;capturePhase="artwork";source.active=true;clipSource.active=!!request.clipMask;waiter.restart();
    }
    function releaseCapture(){if(capture){pixels.unloadImage(capture.url);capture=null;}}
    function retire(){waiter.stop();deadline.stop();releaseCapture();source.active=false;clipSource.active=false;selectedBytes=null;tile=null;request=null;}
    function failure(reason){if(!busy)return;retire();refused(reason);}
    function b64(bytes){
        const chars="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/",n=bytes.length;let out="";
        for(let i=0;i<n;i+=3){const v=(bytes[i]<<16)|((bytes[i+1]??0)<<8)|(bytes[i+2]??0);
            out+=chars[(v>>18)&63]+chars[(v>>12)&63]+(i+1<n?chars[(v>>6)&63]:"=")+(i+2<n?chars[v&63]:"=");}
        return out;
    }
    Loader{
        id:source;anchors.fill:parent;active:false
        sourceComponent:SoulArtboardLayerContent{
            board:root.request?.board??null;layers:root.request?.layers??[];zoom:1
            offsetX:root.tile?.x??0;offsetY:root.tile?.y??0
            objectPrefix:"soulExportArtwork"
        }
    }
    // Second bounded capture only for clipped single-layer exports. Both
    // sources use the same actual native artwork renderer (no base RGB output).
    Loader{
        id:clipSource;anchors.fill:parent;active:false
        sourceComponent:SoulArtboardLayerContent{
            board:root.request?.clipMask?.board??null;layers:root.request?.clipMask?.layers??[];zoom:1
            offsetX:root.tile?.x??0;offsetY:root.tile?.y??0;objectPrefix:"soulExportClipAlpha"
        }
    }
    function grab(item,phase,expected){
        if(!item){failure("EXPORT ARTWORK TILE REFUSED");return;}
        capturePhase=phase;consumed=false;deadline.restart();
        if(!item.grabToImage(result=>{
            if(root.tile!==expected)return;
            root.capture=result;pixels.loadImage(result.url);
            if(pixels.isImageLoaded(result.url))pixels.requestPaint();
        },Qt.size(expected.width,expected.height)))failure("EXPORT ARTWORK TILE REFUSED");
    }
    function deliver(bytes,expected){
        const record={x:expected.x,y:expected.y,width:expected.width,height:expected.height,rgba:root.b64(bytes)};
        Qt.callLater(()=>{
            if(root.tile!==expected)return;
            deadline.stop();root.releaseCapture();source.active=false;clipSource.active=false;root.selectedBytes=null;
            root.tileReady(record);
            if(!root.busy)return;
            const x=expected.x+expected.width,y=expected.y;
            root.next(x>=root.request.width?0:x,x>=root.request.width?y+expected.height:y);
        });
    }
    Timer{
        id:waiter;interval:50;repeat:true
        onTriggered:{
            if(!root.busy)return;
            if(++root.attempts>200){root.failure("EXPORT ARTWORK TILE NOT READY");return;}
            if(!source.item?.sampleReady||root.request.clipMask&&!clipSource.item?.sampleReady)return;
            stop();root.grab(source.item,"artwork",root.tile);
        }
    }
    Timer{id:deadline;interval:5000;onTriggered:root.failure("EXPORT ARTWORK TILE TIMEOUT")}
    Canvas{
        id:pixels;anchors.fill:parent;renderTarget:Canvas.Image
        onImageLoaded:requestPaint()
        onPaint:{
            if(!root.busy||!root.capture||root.consumed||!isImageLoaded(root.capture.url))return;
            root.consumed=true;
            const c=getContext("2d");c.reset();c.clearRect(0,0,width,height);
            const g=root.capturePhase==="artwork"?root.request.guide:null;
            if(g)Guide.paint(c,width,height,1,g.seed,g.mode,g.stars,root.tile.x,root.tile.y,root.request.width,root.request.height,14,g.coverage,false,g.bodies??[],g.iss??null);
            c.drawImage(root.capture.url,0,0,width,height);
            const expected=root.tile,rgba=c.getImageData(0,0,width,height).data;
            if(root.capturePhase==="clip"){
                if(!Scope.clipAlpha(root.selectedBytes,rgba)){root.failure("EXPORT CLIP ALPHA INVALID");return;}
                root.deliver(root.selectedBytes,expected);return;
            }
            if(root.request.transparentClip){const blank=Array.from(rgba);if(!Scope.clipAlpha(blank,null,true)){root.failure("EXPORT CLIP ALPHA INVALID");return;}root.deliver(blank,expected);return;}
            if(root.request.clipMask){root.selectedBytes=Array.from(rgba);Qt.callLater(()=>{if(root.tile!==expected)return;deadline.stop();root.releaseCapture();root.grab(clipSource.item,"clip",expected);});return;}
            root.deliver(rgba,expected);
        }
    }
}
