import QtQuick
import "../components"
import "SoulTransparencyPaint.js" as Guide
import "SoulDraftLayerPolicy.js" as Draft

// Private native artwork renderer. No grab of the widget/window/desktop.
// Fixed video frame geometry; one admitted canvas crop at a time.
Item{
    id:root
    property var request:null
    property var capture:null
    property int attempts:0
    readonly property bool busy:request!==null
    signal frameReady(var frame)
    signal refused(string reason)
    x:-width-32;y:-height-32;width:request?.width??1;height:request?.height??1
    function start(board,crop,w,h,guide,index,excludedIds=[]){
        if(busy||!board||!crop||w<2||h<2||w>1280||h>1280)return false;
        request={board:board,layers:Draft.exportLayers(board.layers,excludedIds),crop:crop,width:w,height:h,guide:guide,index:index};attempts=0;source.active=true;waiter.restart();return true;
    }
    function retire(){waiter.stop();deadline.stop();if(capture){pixels.unloadImage(capture.url);capture=null;}source.active=false;request=null;}
    function failure(reason){if(!busy)return;retire();refused(reason);}
    function b64(bytes){
        const chars="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/",n=bytes.length;let chunks=[],out="";
        for(let i=0;i<n;i+=3){const v=(bytes[i]<<16)|((bytes[i+1]??0)<<8)|(bytes[i+2]??0);out+=chars[(v>>18)&63]+chars[(v>>12)&63]+(i+1<n?chars[(v>>6)&63]:"=")+(i+2<n?chars[v&63]:"=");if(out.length>=8192){chunks.push(out);out="";}}
        chunks.push(out);return chunks.join("");
    }
    Loader{
        id:source;anchors.fill:parent;active:false
        sourceComponent:Rectangle{
            id:videoFrame;color:Colors.black
            readonly property var b:root.request?.board
            readonly property var crop:root.request?.crop
            readonly property real fit:crop?Math.min(width/crop.width,height/crop.height):1
            readonly property bool frameReady:boardClip.width<=0||boardClip.height<=0||art.sampleReady&&(!guideCanvas.visible||guideCanvas.paintReady)
            Item{
                id:cropHost;anchors.centerIn:parent
                width:Math.max(1,(videoFrame.crop?.width??1)*videoFrame.fit);height:Math.max(1,(videoFrame.crop?.height??1)*videoFrame.fit);clip:true
                Item{
                    id:boardClip;width:Math.max(0,Math.min(videoFrame.crop?.width??0,(videoFrame.b?.width??0)-(videoFrame.crop?.x??0))*videoFrame.fit)
                    height:Math.max(0,Math.min(videoFrame.crop?.height??0,(videoFrame.b?.height??0)-(videoFrame.crop?.y??0))*videoFrame.fit);clip:true
                    Rectangle{anchors.fill:parent;visible:!!videoFrame.b?.metadata?.paperColor;color:videoFrame.b?.metadata?.paperColor??"transparent"}
                    Canvas{
                        id:guideCanvas;anchors.fill:parent;visible:!videoFrame.b?.metadata?.paperColor&&!!root.request?.guide
                        property bool paintReady:false
                        renderTarget:Canvas.Image
                        onPaint:{
                            const g=root.request?.guide;if(!g||!videoFrame.b||!videoFrame.crop)return;
                            Guide.paint(getContext("2d"),width,height,videoFrame.fit,g.seed,g.mode,g.stars,videoFrame.crop.x*videoFrame.fit,videoFrame.crop.y*videoFrame.fit,videoFrame.b.width*videoFrame.fit,videoFrame.b.height*videoFrame.fit,14,g.coverage,false,g.bodies??[],g.iss??null);
                        }
                        onPainted:paintReady=true
                        onWidthChanged:{paintReady=false;requestPaint();}
                        onHeightChanged:{paintReady=false;requestPaint();}
                    }
                    SoulArtboardLayerContent{
                        id:art;anchors.fill:parent;board:videoFrame.b;layers:root.request?.layers??[];zoom:videoFrame.fit;sourceLimit:1280
                        offsetX:(videoFrame.crop?.x??0)*videoFrame.fit;offsetY:(videoFrame.crop?.y??0)*videoFrame.fit;objectPrefix:"soulTimelapseArtwork"
                    }
                }
            }
        }
    }
    Timer{
        id:waiter;interval:50;repeat:true
        onTriggered:{
            if(!root.busy)return;if(++root.attempts>200){root.failure("TIMELAPSE FRAME NOT READY");return;}
            if(!source.item?.frameReady)return;
            stop();deadline.restart();const expected=root.request;
            if(!source.item.grabToImage(result=>{if(root.request!==expected)return;root.capture=result;pixels.loadImage(result.url);if(pixels.isImageLoaded(result.url))pixels.requestPaint();},Qt.size(expected.width,expected.height)))root.failure("TIMELAPSE FRAME REFUSED");
        }
    }
    Timer{id:deadline;interval:7000;onTriggered:root.failure("TIMELAPSE FRAME TIMEOUT")}
    Canvas{
        id:pixels;anchors.fill:parent;renderTarget:Canvas.Image
        onImageLoaded:requestPaint()
        onPaint:{
            if(!root.busy||!root.capture||!isImageLoaded(root.capture.url))return;
            const c=getContext("2d");c.reset();c.clearRect(0,0,width,height);c.drawImage(root.capture.url,0,0,width,height);
            const q=root.request,rgba=c.getImageData(0,0,width,height).data,record={index:q.index,rgba:root.b64(rgba)};
            Qt.callLater(()=>{if(root.request!==q)return;root.retire();root.frameReady(record);});
        }
    }
}
