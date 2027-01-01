import QtQuick
import "../widgets" as Deck
import "PhysicalPhotoPrintPolicy.js" as Photo
Item {
    id: photoPrint
    required property string fileName
    property var photo:null
    property real elevation:0
    readonly property string format:Photo.kind(fileName)
    readonly property bool coolPaper:Photo.valid(photo,fileName)&&photo.palette==="cool"
    readonly property color paperInk:coolPaper?Colors.white:"#FFF4DC"
    readonly property bool imageReady:Photo.valid(photo,fileName)&&image.status===Image.Ready
    readonly property var face:Photo.geometry(width,height,format,Photo.valid(photo,fileName)?photo:null)
    Accessible.ignored:true
    Deck.MediaDeckLooseMediaShadow {
        x:photoPrint.face.x;y:photoPrint.face.y
        width:photoPrint.face.width;height:photoPrint.face.height+photoPrint.face.depth
        round:false;elevation:photoPrint.elevation
    }
    Rectangle {
        objectName:"photoPaperUnderside"
        x:photoPrint.face.x;y:photoPrint.face.y+photoPrint.face.depth
        width:photoPrint.face.width;height:photoPrint.face.height
        color:photoPrint.coolPaper?"#bacbd3":"#c9b89f";border.color:photoPrint.coolPaper?"#8599a4":"#9b8f80";border.width:Math.min(.75,photoPrint.face.depth*.5)
    }
    Rectangle {
        id:paper
        objectName:"physicalPhotoPaper"
        x:photoPrint.face.x;y:photoPrint.face.y;width:photoPrint.face.width;height:photoPrint.face.height
        color:photoPrint.paperInk;border.color:photoPrint.coolPaper?"#c4d9e0":"#e6d9c4";border.width:Math.min(1,photoPrint.face.depth*.55)
        Rectangle {anchors.left:parent.left;anchors.right:parent.right;anchors.top:parent.top;height:Math.min(1,photoPrint.face.depth*.5);color:"#ffffff"}
        Rectangle {anchors.right:parent.right;anchors.top:parent.top;anchors.bottom:parent.bottom;width:Math.min(1,photoPrint.face.depth*.5);color:photoPrint.coolPaper?"#c5d9df":"#e4d7c1"}
        Rectangle {
            objectName:"physicalPhotoAperture"
            x:photoPrint.face.apertureX;y:photoPrint.face.apertureY
            width:photoPrint.face.apertureWidth;height:photoPrint.face.apertureHeight
            color:"#302b34";clip:true
            Image {
                id:image
                objectName:"physicalPhotoImage"
                anchors.fill:parent;anchors.margins:Math.min(.8,photoPrint.face.depth*.3)
                source:Photo.valid(photoPrint.photo,photoPrint.fileName)?"data:image/png;base64,"+photoPrint.photo.png:""
                sourceSize:Qt.size(192,192)
                asynchronous:true;cache:false;smooth:true
                fillMode:Image.PreserveAspectFit
                visible:status===Image.Ready
            }
            Text {
                anchors.centerIn:parent;width:parent.width-4
                visible:!photoPrint.imageReady;text:photoPrint.fileName;textFormat:Text.PlainText
                color:"#e5dee7";font.pixelSize:Math.max(6,Math.min(11,parent.width*.1))
                horizontalAlignment:Text.AlignHCenter;elide:Text.ElideMiddle
            }
        }
        // Instant-film lower laminate catches the light on the cream strip
        // only. The photographic pixels are never washed by this finish.
        Rectangle {
            objectName:"photoInstantGloss"
            visible:photoPrint.format==="png"
            x:Math.min(1,photoPrint.face.depth*.5)
            y:photoPrint.face.apertureY+photoPrint.face.apertureHeight+photoPrint.face.margin
            width:Math.max(0,parent.width-2*x);height:Math.max(0,parent.height-y-1)
            gradient:Gradient {
                GradientStop {position:0;color:photoPrint.paperInk}
                GradientStop {position:.24;color:photoPrint.coolPaper?"#eefaff":"#FFF9E9"}
                GradientStop {position:.48;color:photoPrint.paperInk}
                GradientStop {position:.84;color:photoPrint.coolPaper?"#ccE4eb":"#F5E8D1"}
                GradientStop {position:1;color:photoPrint.coolPaper?"#ecfaff":"#FFF9E8"}
            }
        }
        // Crease at the end of the normal narrow bottom margin, where the
        // extra instant-film laminate begins. Never over the image.
        Rectangle {
            objectName:"photoInstantSeam"
            visible:photoPrint.format==="png"
            x:Math.min(1,photoPrint.face.depth*.5)
            y:photoPrint.face.apertureY+photoPrint.face.apertureHeight+photoPrint.face.margin
            width:Math.max(0,parent.width-2*x)
            height:Math.min(.85,photoPrint.face.depth*.43)
            color:photoPrint.coolPaper?"#becfd7":"#ded0b8"
            Rectangle {
                anchors.left:parent.left;anchors.right:parent.right
                y:parent.height;height:Math.min(.8,photoPrint.face.depth*.4)
                color:photoPrint.coolPaper?"#eefaff":"#fff9ea"
            }
        }
        // Matte edge catch; no wash across the actual photograph.
        Rectangle {
            x:photoPrint.face.apertureX;y:photoPrint.face.apertureY+photoPrint.face.apertureHeight
            width:photoPrint.face.apertureWidth;height:Math.min(.75,photoPrint.face.depth*.5)
            color:"#ffffff"
        }
    }
}
