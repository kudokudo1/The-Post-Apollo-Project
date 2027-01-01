import QtQuick
import "../services/notifications/NotificationAttachmentPreview.js" as Preview

// Same compact local preview instrument for transient popup and retained Hub.
// Native artwork/contact portrait continues to be owned by the app-icon slot.
Item {
    id:stack
    objectName:"notificationAttachmentStack"
    property string previewJson:""
    property string videoPng:""
    property string nativeSource:""
    readonly property bool nativeAvailable:!videoAvailable&&photoCount===0&&nativeSource!==""
    signal nativeArtworkReady(Item artwork)
    readonly property alias nativeArtworkItem:nativeArtwork
    readonly property bool videoAvailable:Preview.png(videoPng)!==""
    property string eventKey:""
    property color accentColor:Colors.cyan
    readonly property var payload:Preview.parse(previewJson,"im.received")
    readonly property var items:payload?.items ?? []
    readonly property int photoCount:payload?.count ?? 0
    property int currentIndex:0
    property real wheelCarry:0
    readonly property int currentPhoto:items.length ? items[currentIndex%items.length].index : 0
    readonly property int visibleCards:Math.min(3,items.length)
    property var frontItem:null
    readonly property bool frontReady:items.length>0&&frontItem?.imageReady===true
    width:videoAvailable||nativeAvailable?104:82
    height:76
    visible:videoAvailable||photoCount>0||nativeAvailable
    property string documentSelectionRole:"exclude"
    function reset(){currentIndex=0;wheelCarry=0;}
    onEventKeyChanged:reset()
    onPreviewJsonChanged:reset()
    function cycle(delta){
        if(items.length<2||!delta)return false;
        if(wheelCarry&&Math.sign(wheelCarry)!==Math.sign(delta))wheelCarry=0;
        wheelCarry+=delta;
        if(Math.abs(wheelCarry)>=60){
            currentIndex=(currentIndex+(wheelCarry>0?-1:1)+items.length)%items.length;
            wheelCarry=0;
        }
        return true;
    }
    Repeater {
        id:cards
        model:stack.videoAvailable?0:stack.visibleCards
        onItemAdded:(index,item)=>{if(index===0)stack.frontItem=item;}
        onItemRemoved:(index,item)=>{if(index===0&&stack.frontItem===item)stack.frontItem=null;}
        delegate:Rectangle {
            required property int index
            readonly property var item:stack.items[(stack.currentIndex+index)%stack.items.length]
            readonly property bool imageReady:photo.status===Image.Ready
            x:index*5;y:index*5
            width:66;height:54
            z:3-index
            color:Colors.black
            border.width:1
            border.color:stack.accentColor
            radius:3
            Image {
                id:photo
                anchors.fill:parent
                anchors.margins:2
                source:parent.item?.png ? "data:image/png;base64,"+parent.item.png : ""
                sourceSize:Qt.size(64,52)
                fillMode:Image.PreserveAspectFit
                asynchronous:true
                cache:false
            }
        }
    }
    GohuText{
        anchors.top:parent.top
        anchors.topMargin:9
        width:parent.width
        height:42
        z:5
        text:"PREVIEW\nUNAVAILABLE"
        visible:!stack.videoAvailable&&!stack.nativeAvailable&&!stack.frontReady
        font.pixelSize:9
        color:Colors.white
        horizontalAlignment:Text.AlignHCenter
        verticalAlignment:Text.AlignVCenter
    }
    GohuText{
        anchors.bottom:parent.bottom
        width:parent.width
        height:14
        visible:!stack.videoAvailable&&!stack.nativeAvailable
        text:stack.frontReady?stack.currentPhoto+" / "+stack.photoCount:stack.photoCount+" "+(stack.photoCount===1?"PHOTO":"PHOTOS")
        font.pixelSize:9
        color:stack.accentColor
        horizontalAlignment:Text.AlignHCenter
    }
    Rectangle {
        objectName:"notificationVideoPreview";visible:stack.videoAvailable
        width:104;height:60;color:Colors.black;border.width:1;border.color:stack.accentColor;radius:3
        Image{id:videoImage;objectName:"notificationVideoThumbnail";anchors.fill:parent;anchors.margins:2;source:stack.videoAvailable?"data:image/png;base64,"+stack.videoPng:"";fillMode:Image.PreserveAspectFit;cache:false;asynchronous:true}
        GohuText{anchors.centerIn:parent;text:"PREVIEW UNAVAILABLE";font.pixelSize:8;color:Colors.white;visible:stack.videoAvailable&&videoImage.status===Image.Error}
    }
    Rectangle {
        objectName:"notificationNativeBodyPreview";visible:stack.nativeAvailable
        width:104;height:60;color:Colors.black;border.width:1;border.color:stack.accentColor;radius:3
        Image {
            id:nativeArtwork;objectName:"notificationNativeBodyThumbnail";anchors.fill:parent;anchors.margins:2
            source:stack.nativeAvailable?stack.nativeSource:"";sourceSize:Qt.size(100,56)
            fillMode:Image.PreserveAspectFit;cache:false;asynchronous:true
            onStatusChanged:if(status===Image.Ready&&stack.nativeAvailable)stack.nativeArtworkReady(nativeArtwork)
        }
        GohuText{anchors.centerIn:parent;text:"PREVIEW UNAVAILABLE";font.pixelSize:8;color:Colors.white;visible:nativeArtwork.status===Image.Error}
    }
    WheelHandler {
        target:null
        enabled:stack.visible&&!stack.videoAvailable&&stack.items.length>1
        acceptedDevices:PointerDevice.Mouse|PointerDevice.TouchPad
        onWheel:event=>{
            const delta=event.angleDelta.y || event.pixelDelta.y;
            if(stack.cycle(delta))event.accepted=true;
        }
    }
}
