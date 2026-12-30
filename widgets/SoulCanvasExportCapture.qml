import QtQuick
import "SoulTransparencyPaint.js" as Guide
import "SoulDraftLayerPolicy.js" as Draft

// Tile the actual shared artwork renderer at 1:1. Never sample the screen,
// guide, selected mask, pending stroke or viewport. Only one tile is live.
Item{
    id:root
    property var request:null
    property var tile:null
    property var capture:null
    property int attempts:0
    readonly property bool busy:request!==null
    signal tileReady(var tile)
    signal completed()
    signal refused(string reason)
    x:-width-16;y:-height-16;width:tile?.width??1;height:tile?.height??1
    function start(board,layers,w,h,guide=null){
        if(busy||!Number.isInteger(w)||!Number.isInteger(h)||w<1||h<1||w>8192||h>8192||w*h>16777216)return false;
        request={board:JSON.parse(JSON.stringify(board)),layers:JSON.parse(JSON.stringify(Draft.exportLayers(layers))),width:w,height:h,guide:guide?JSON.parse(JSON.stringify(guide)):null};
        next(0,0);return true;
    }
    function next(x,y){
        if(y>=request.height){retire();completed();return;}
        tile={x:x,y:y,width:Math.min(512,request.width-x),height:Math.min(512,request.height-y)};
        attempts=0;source.active=true;waiter.restart();
    }
    function retire(){waiter.stop();deadline.stop();if(capture){pixels.unloadImage(capture.url);capture=null;}source.active=false;tile=null;request=null;}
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
    Timer{
        id:waiter;interval:50;repeat:true
        onTriggered:{
            if(!root.busy)return;
            if(++root.attempts>200){root.failure("EXPORT ARTWORK TILE NOT READY");return;}
            if(!source.item?.sampleReady)return;
            stop();deadline.restart();const expected=root.tile;
            if(!source.item.grabToImage(result=>{
                if(root.tile!==expected)return;
                root.capture=result;pixels.loadImage(result.url);
                if(pixels.isImageLoaded(result.url))pixels.requestPaint();
            },Qt.size(expected.width,expected.height)))root.failure("EXPORT ARTWORK TILE REFUSED");
        }
    }
    Timer{id:deadline;interval:5000;onTriggered:root.failure("EXPORT ARTWORK TILE TIMEOUT")}
    Canvas{
        id:pixels;anchors.fill:parent;renderTarget:Canvas.Image
        onImageLoaded:requestPaint()
        onPaint:{
            if(!root.busy||!root.capture||!isImageLoaded(root.capture.url))return;
            const c=getContext("2d");c.reset();c.clearRect(0,0,width,height);
            const g=root.request.guide;
            if(g)Guide.paint(c,width,height,1,g.seed,g.mode,g.stars,root.tile.x,root.tile.y,root.request.width,root.request.height,14,g.coverage,false,g.bodies??[],g.iss??null);
            c.drawImage(root.capture.url,0,0,width,height);
            const expected=root.tile,rgba=c.getImageData(0,0,width,height).data;
            const record={x:expected.x,y:expected.y,width:expected.width,height:expected.height,rgba:root.b64(rgba)};
            Qt.callLater(()=>{
                if(root.tile!==expected)return;
                deadline.stop();pixels.unloadImage(root.capture.url);root.capture=null;source.active=false;
                root.tileReady(record);
                if(!root.busy)return;
                const x=expected.x+expected.width,y=expected.y;
                root.next(x>=root.request.width?0:x,x>=root.request.width?y+expected.height:y);
            });
        }
    }
}
