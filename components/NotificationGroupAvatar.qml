import QtQuick

// Shared square avatar presentation for a declared group. A group photo
// wins, then up to four explicitly admitted member bubbles, then neutral
// group silhouettes. No lookup or path/URL admission occurs here.
Item {
    id: root
    property var groupInfo:null
    readonly property var media:groupInfo?.media??null
    readonly property var members:media?.members??[]
    readonly property bool hasGroupPhoto:!!media?.avatarPng&&custom.status===Image.Ready
    Image { id:custom; anchors.fill:parent; source:root.visible&&root.media?.avatarPng?"data:image/png;base64,"+root.media.avatarPng:"";fillMode:Image.PreserveAspectFit;visible:status===Image.Ready }
    Item {
        anchors.fill:parent;visible:!root.hasGroupPhoto&&root.members.length>0
        Repeater {
            model:parent.visible?root.members:[]
            Item {
                required property var modelData
                required property int index
                width:Math.min(root.width,root.height)*(root.members.length===1?.54:.49)
                height:width
                x:root.members.length===1?(root.width-width)/2:root.members.length===2?(index===0?0:root.width-width):index%2===0?0:root.width-width
                y:root.members.length<=2?(root.height-height)/2:Math.floor(index/2)===0?0:root.height-height
                Rectangle {anchors.fill:parent;radius:width/2;color:Colors.dark;border.color:Colors.cyan;border.width:1}
                Text {anchors.centerIn:parent;visible:!photo.ready;text:modelData.name?modelData.name.charAt(0).toUpperCase():"?";font.pixelSize:parent.width*.48;color:Colors.white;textFormat:Text.PlainText}
                Canvas {
                    id:photo;anchors.fill:parent;anchors.margins:1
                    readonly property string url:modelData.avatarPng?"data:image/png;base64,"+modelData.avatarPng:""
                    property bool ready:false
                    onUrlChanged:{ready=false;if(url)loadImage(url);requestPaint()}
                    Component.onCompleted:if(url)loadImage(url)
                    onImageLoaded:{ready=!!url&&isImageLoaded(url);requestPaint()}
                    onPaint:{const c=getContext("2d");c.reset();c.clearRect(0,0,width,height);if(!ready)return;c.save();c.beginPath();c.arc(width/2,height/2,Math.min(width,height)/2,0,2*Math.PI);c.clip();c.drawImage(url,0,0,width,height);c.restore();}
                }
            }
        }
        Text {anchors.right:parent.right;anchors.bottom:parent.bottom;visible:(root.media?.memberCount??0)>root.members.length;text:"+"+Math.min(99,(root.media?.memberCount??0)-root.members.length);font.pixelSize:Math.max(7,root.width*.24);font.bold:true;color:Colors.cyan;style:Text.Outline;styleColor:Colors.black}
    }
    Canvas {
        anchors.fill:parent;visible:!root.hasGroupPhoto&&root.members.length===0
        onWidthChanged:requestPaint();onHeightChanged:requestPaint()
        onPaint:{const c=getContext("2d");c.reset();c.scale(width/40,height/40);c.strokeStyle=Colors.cyan;c.lineWidth=1.7;c.lineCap="round";
            for(const x of [11,29]){c.beginPath();c.arc(x,15,4,0,2*Math.PI);c.stroke();c.beginPath();c.arc(x,27,6,Math.PI,2*Math.PI);c.stroke();}
            c.beginPath();c.arc(20,12,5,0,2*Math.PI);c.stroke();c.beginPath();c.arc(20,27,8,Math.PI,2*Math.PI);c.stroke();}
    }
}
