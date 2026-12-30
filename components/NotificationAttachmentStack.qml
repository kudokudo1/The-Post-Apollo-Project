import QtQuick
import "../services/notifications/NotificationAttachmentPreview.js" as Preview

// Same compact local preview instrument for transient popup and retained Hub.
// Native artwork/contact portrait continues to be owned by the app-icon slot.
Item {
    id:stack
    objectName:"notificationAttachmentStack"
    property string previewJson:""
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
    width:82
    height:76
    visible:photoCount>0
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
        model:stack.visibleCards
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
        visible:!stack.frontReady
        font.pixelSize:9
        color:Colors.white
        horizontalAlignment:Text.AlignHCenter
        verticalAlignment:Text.AlignVCenter
    }
    GohuText{
        anchors.bottom:parent.bottom
        width:parent.width
        height:14
        text:stack.frontReady?stack.currentPhoto+" / "+stack.photoCount:stack.photoCount+" "+(stack.photoCount===1?"PHOTO":"PHOTOS")
        font.pixelSize:9
        color:stack.accentColor
        horizontalAlignment:Text.AlignHCenter
    }
    WheelHandler {
        target:null
        enabled:stack.visible&&stack.items.length>1
        acceptedDevices:PointerDevice.Mouse|PointerDevice.TouchPad
        onWheel:event=>{
            const delta=event.angleDelta.y || event.pixelDelta.y;
            if(stack.cycle(delta))event.accepted=true;
        }
    }
}
