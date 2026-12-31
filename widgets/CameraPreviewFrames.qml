import QtQuick

// Bounded two-frame handoff: decode offscreen, then publish only a complete
// frame. A slow or invalid replacement never removes the visible frame.
Item {
    id:frames
    objectName:"cameraWebcamFrame"
    property int front:-1
    property int decoding:-1
    property string queued:""
    signal framePresented()
    readonly property var current:front===0?first:front===1?second:null
    readonly property url source:current?current.source:""
    readonly property int status:current?current.status:Image.Null
    readonly property real paintedWidth:current?current.paintedWidth:0
    readonly property real paintedHeight:current?current.paintedHeight:0
    function clear(){
        pump.stop();queued="";decoding=-1;front=-1;
        first.source="";second.source="";
    }
    function submit(uri){
        if(!uri)return;
        if(decoding>=0){queued=uri;return;}
        // A newly arrived frame supersedes any older queued frame.
        pump.stop();queued="";
        if(current&&String(current.source)===uri)return;
        decoding=front===0?1:0;
        const image=decoding===0?first:second;
        image.source=uri;
        // Some data URLs are decoded immediately, others asynchronously.
        settled(decoding);
    }
    function settled(index){
        if(index<0||index!==decoding)return;
        const image=index===0?first:second;
        if(image.status!==Image.Ready&&image.status!==Image.Error)return;
        const previous=current;
        decoding=-1;
        if(image.status===Image.Ready){
            front=index;
            if(previous&&previous!==image)previous.source="";
            framePresented();
        }else image.source="";
        pump.restart();
    }
    Timer{id:pump;interval:0;repeat:false;onTriggered:{
        if(frames.decoding>=0)return;
        const uri=frames.queued;frames.queued="";if(uri)frames.submit(uri);
    }}
    Image{
        id:first;anchors.fill:parent;visible:frames.front===0
        fillMode:Image.PreserveAspectFit;cache:false;asynchronous:true
        onStatusChanged:frames.settled(0)
    }
    Image{
        id:second;anchors.fill:parent;visible:frames.front===1
        fillMode:Image.PreserveAspectFit;cache:false;asynchronous:true
        onStatusChanged:frames.settled(1)
    }
}
