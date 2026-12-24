import QtQuick
import QtQuick.Shapes
import "MediaDeckSerialGeometry.js" as Serial
import "MediaDeckCordGeometry.js" as Cord

// Reusable passive female DE-9 panel receptacle. The nine circular
// contact recesses and two threaded receivers have no signal semantics.
// An explicitly supplied visual owner may register its exact mounted row.
Item {
    id:socket
    objectName:"mediaDeckSerialSocket"
    property real portScale:.8
    property bool fitted:false
    readonly property string connectorKind:Serial.connectorKind
    readonly property string serialGeometry:Serial.signature
    readonly property real artworkWidth:Serial.socketWidth
    readonly property real artworkHeight:Serial.socketHeight
    implicitWidth:artworkWidth*portScale
    implicitHeight:artworkHeight*portScale
    width:implicitWidth
    height:implicitHeight
    readonly property real paintScale:Math.min(width/artworkWidth,height/artworkHeight)
    readonly property real xInset:(width-artworkWidth*paintScale)/2
    readonly property real yInset:(height-artworkHeight*paintScale)/2
    readonly property point contactCenter:Qt.point(width/2,yInset+Serial.mouthTop*paintScale)
    readonly property point seatPoint:contactCenter
    readonly property point contactOutward:Qt.point(0,-1)
    Accessible.role:Accessible.Graphic
    Accessible.name:"RS232 DE-9 female socket (physical visual only)"
    function poseIn(item,origin) {
        const pose=Cord.mountedSocketFrame(socket,contactCenter,
            (source,x,y)=>Cord.mountedPoint(source,item,x,y));
        if(!pose||!origin||![origin.x,origin.y].every(Number.isFinite))return null;
        return {point:Qt.point(origin.x+pose.point.x,origin.y+pose.point.y),angle:pose.angle};
    }
    function visualRow(key,item,origin) {
        const pose=poseIn(item,origin);
        if(!key||!pose||!visible||!(paintScale>0))return null;
        return Object.freeze({key,kind:connectorKind,serialGeometry,visible:true,role:"",
            visualOnly:true,sessionOnly:true,portScale:paintScale,
            seat:pose.point,angle:pose.angle});
    }
    Item {
        id:face
        x:socket.xInset;y:socket.yInset
        width:socket.artworkWidth*socket.paintScale;height:socket.artworkHeight*socket.paintScale
        // Thin cyan collar and compact metal backing, like a panel-mounted
        // Ethernet receptacle rather than another protruding plug housing.
        Rectangle {
            anchors.fill:parent
            radius:1.7*socket.paintScale; color:"#286a79"
            border.color:"#203e49";border.width:.55*socket.paintScale
        }
        Rectangle {
            x:1.1*socket.paintScale;y:.9*socket.paintScale
            width:parent.width-2.2*socket.paintScale;height:parent.height-1.8*socket.paintScale
            radius:1.2*socket.paintScale
            border.color:"#687a81";border.width:.5*socket.paintScale
            gradient:Gradient {
                GradientStop {position:0;color:"#8da2ad"}
                GradientStop {position:.20;color:"#d5e2e5"}
                GradientStop {position:.62;color:"#889aa4"}
                GradientStop {position:1;color:"#b9cbd0"}
            }
        }
        Item {
            id:mouth
            objectName:"serialFemaleMouth"
            x:face.width*Serial.faceXRatio
            y:Serial.mouthTop*socket.paintScale
            width:face.width*Serial.faceWidthRatio
            height:Serial.faceHeight(Serial.headLength)*Serial.perspective*socket.paintScale
            Shape {
                id:shell
                anchors.fill:parent
                ShapePath {
                    strokeColor:"#e3eef0";strokeWidth:.65*socket.paintScale
                    fillGradient:LinearGradient {
                        x1:0;y1:0;x2:0;y2:mouth.height
                        GradientStop {position:0;color:"#556873"}
                        GradientStop {position:.25;color:"#c5d6dc"}
                        GradientStop {position:1;color:"#68808a"}
                    }
                    startX:0;startY:0
                    PathLine {x:mouth.width;y:0}
                    PathLine {x:mouth.width*.84;y:mouth.height}
                    PathLine {x:mouth.width*.16;y:mouth.height}
                    PathLine {x:0;y:0}
                }
            }
            Shape {
                id:recess
                objectName:"serialFemaleRecess"
                x:1.7*socket.paintScale;y:1.15*socket.paintScale
                width:mouth.width-3.4*socket.paintScale;height:mouth.height-2.3*socket.paintScale
                ShapePath {
                    strokeColor:"#1e323e";strokeWidth:.45*socket.paintScale
                    fillColor:socket.fitted?"#354c55":"#20333e"
                    startX:0;startY:0
                    PathLine {x:recess.width;y:0}
                    PathLine {x:recess.width*.83;y:recess.height}
                    PathLine {x:recess.width*.17;y:recess.height}
                    PathLine {x:0;y:0}
                }
            }
            Repeater {
                model:9
                Rectangle {
                    required property int index
                    objectName:"serialFemaleHole"+index
                    visible:!socket.fitted
                    width:2.15*socket.paintScale;height:1.65*socket.paintScale
                    x:mouth.width*Serial.pinX(index)-width/2
                    y:mouth.height*Serial.pinY(index)-height/2
                    radius:height/2;color:"#07151c"
                    border.color:"#b69a67";border.width:.38*socket.paintScale
                }
            }
        }
        Repeater {
            model:2
            Rectangle {
                required property int index
                objectName:"serialFemaleScrewReceiver"+index
                width:5.5*socket.paintScale;height:4.1*socket.paintScale
                x:face.width*Serial.screwX(index)-width/2
                y:mouth.y+mouth.height*Serial.screwY()-height/2
                radius:height*.35;color:"#a9bcc3"
                border.color:"#586b74";border.width:.5*socket.paintScale
                Rectangle {
                    anchors.centerIn:parent
                    width:3.4*socket.paintScale;height:2.65*socket.paintScale
                    radius:height/2;color:socket.fitted?"#90a3ab":"#1c3039"
                    border.color:"#536972";border.width:.5*socket.paintScale
                    Rectangle {anchors.centerIn:parent;width:parent.width*.55;height:.5*socket.paintScale;color:"#748a93"}
                }
            }
        }
    }
}
