import QtQuick

// Private, viewport-independent 1:1 artwork sample. No paper, guide or
// astronomical refresh. Strict bounded allocation; no screenshot of desktop.
Item{
    id:root
    objectName:"soulArtworkSampler"
    property var request:null
    property var capture:null
    property int attempts:0
    readonly property bool busy:request!==null
    signal completed(var token,var rgba,int sampleWidth,int sampleHeight)
    signal refused(var token,string reason)
    visible:true;x:-1024;y:-1024;width:request?.width??1;height:request?.height??1
    function start(token,board,layers,width,height,includeGroups=true){
        if(busy||!Number.isInteger(width)||!Number.isInteger(height)||width<1||height<1||width>512||height>512)return false;
        request={token:token,board:board,layers:layers,width:width,height:height,includeGroups:includeGroups};attempts=0;waiter.restart();return true;
    }
    function finishFailure(reason){if(!request)return;const token=request.token;retire();refused(token,reason);}
    function retire(){waiter.stop();deadline.stop();if(capture){pixels.unloadImage(capture.url);capture=null;}request=null;}
    Loader{
        id:source
        anchors.fill:parent;active:root.busy
        sourceComponent:SoulArtboardLayerContent{
            board:root.request?.board;isolatedLayer:root.request?.includeGroups===false;layers:root.request?.layers??[];zoom:1
            objectPrefix:"soulPrivateSample"
        }
    }
    Timer{
        id:waiter;interval:50;repeat:true
        onTriggered:{
            if(!root.request)return;
            if(++root.attempts>40){root.finishFailure("ARTWORK SAMPLE NOT READY");return;}
            if(!source.item?.sampleReady)return;
            stop();deadline.restart();
            // Keep the grab result alive until Canvas has copied its actual bytes.
            const expected=root.request;
            if(!source.item.grabToImage(result=>{
                if(root.request!==expected)return;
                root.capture=result;
                pixels.loadImage(result.url);
                if(pixels.isImageLoaded(result.url))pixels.requestPaint();
            },Qt.size(expected.width,expected.height)))root.finishFailure("ARTWORK SAMPLE REFUSED");
        }
    }
    Timer{id:deadline;interval:2500;onTriggered:root.finishFailure("ARTWORK SAMPLE TIMEOUT")}
    Canvas{
        id:pixels;anchors.fill:parent;renderTarget:Canvas.Image
        onImageLoaded:requestPaint()
        onPaint:{
            if(!root.request||!root.capture||!isImageLoaded(root.capture.url))return;
            const ctx=getContext("2d");ctx.reset();ctx.clearRect(0,0,width,height);
            ctx.drawImage(root.capture.url,0,0,width,height);
            const rgba=ctx.getImageData(0,0,width,height).data;
            const token=root.request.token,w=root.request.width,h=root.request.height;
            // Copy the QML Canvas backing store before retiring it.
            const copy=Array.from(rgba);
            Qt.callLater(()=>{if(!root.request||root.request.token!==token)return;root.retire();root.completed(token,copy,w,h);});
        }
    }
}
