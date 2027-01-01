import QtQuick
import Quickshell
import Quickshell.Io
import "../components"
import "../components/PhysicalPhotoPrintPolicy.js" as Photo
import "MediaDeckSourceReturnPolicy.js" as SourceReturn

// An explicit optical look at the exact physical print. It has no source
// custody, save authority, drag target or parked pose.
Item {
    id: look
    objectName:"mediaDeckPhotoLook"
    required property var media
    signal closeRequested()
    property var largePhoto:null
    property var request:null
    property string feedback:""
    readonly property var source:SourceReturn.fileSpec(media)
    readonly property bool exactPhoto:media?.kind==="shelf-file"&&!!Photo.kind(media.name)&&!!source
    function start(){
        if(!exactPhoto||worker.running)return;
        const exact=media,spec=source;
        request={exact:exact,spec:spec};
        feedback="FOCUSING PHOTO";deadline.restart();
        worker.exec(["/usr/bin/python3","-B",Quickshell.shellPath("scripts/media/credenza_disc_source.py"),"photo-look",spec.path,spec.folder,spec.identity]);
    }
    onMediaChanged:{largePhoto=null;feedback="";if(!worker.running)start();}
    Component.onCompleted:start()
    Timer {
        id:deadline;interval:7000
        onTriggered:{look.request=null;worker.running=false;look.feedback="PHOTO LOOK TIMED OUT // THUMBNAIL ONLY";}
    }
    Process {
        id:worker;objectName:"mediaDeckPhotoLookWorker"
        stdout:StdioCollector{id:reply}
        onExited:code=>{
            const r=look.request;look.request=null;deadline.stop();
            if(!r)return;
            if(r.exact!==look.media){look.start();return;}
            let p=null;try{if(code===0)p=JSON.parse(reply.text);}catch(_){}
            if(SourceReturn.matches(r.spec,p)&&Photo.validLook(p?.photo,look.media.name,look.media.shelfFile?.photo)){
                look.largePhoto=p.photo;look.feedback="";
            }else look.feedback="ORIGINAL PHOTO UNAVAILABLE // THUMBNAIL ONLY";
        }
    }
    Rectangle {anchors.fill:parent;color:"#16051f";opacity:.63}
    PhysicalPhotoPrint {
        objectName:"mediaDeckMagnifiedPhoto"
        anchors.centerIn:parent
        width:Math.max(0,Math.min(look.width*.78,look.height*.78,1050));height:width
        rotation:-13
        fileName:look.media?.name??""
        photo:look.media?.shelfFile?.photo??null
        lookPhoto:look.largePhoto
        elevation:.55
    }
    Text {
        anchors.bottom:parent.bottom;anchors.horizontalCenter:parent.horizontalCenter;anchors.bottomMargin:14
        text:(look.feedback?look.feedback+" · ":"")+"CLICK TO RETURN PRINT"
        color:"#FFF4DC";font.pixelSize:13;textFormat:Text.PlainText
    }
    MouseArea {
        anchors.fill:parent;acceptedButtons:Qt.LeftButton|Qt.RightButton
        cursorShape:Qt.PointingHandCursor
        onClicked:look.closeRequested()
    }
}
