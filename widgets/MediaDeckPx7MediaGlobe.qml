import QtQuick
import "../components"
import "MediaDeckPx7OrbGeometry.js" as Orb

// Only a view. The two receipts still belong to the recorder and cassette rack.
Item {
    id: globe
    required property real apertureRadius
    required property var orientation
    property var disc: null
    property var cassette: null
    readonly property var front: Orb.mediaPlane(orientation,1,apertureRadius)
    readonly property var reverse: Orb.mediaPlane(orientation,-1,apertureRadius)

    Canvas {
        id: shellPaint
        anchors.fill: parent
        onAvailableChanged: if (available) requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Connections {
            target:globe
            function onOrientationChanged() { shellPaint.requestPaint(); }
            function onApertureRadiusChanged() { shellPaint.requestPaint(); }
        }
        onPaint: {
            const c=getContext("2d"),r=globe.apertureRadius, q=globe.orientation;
            c.reset();
            if (r<5) return;
            c.translate(width/2,height/2);
            // One rounded shell and one dark rotating divider, not two backgrounds.
            const body=c.createRadialGradient(-r*.29,-r*.39,r*.06,0,0,r);
            body.addColorStop(0,"#4d3d60");body.addColorStop(.66,"#292034");body.addColorStop(1,"#100a18");
            c.beginPath();c.arc(0,0,r*.99,0,Math.PI*2);c.fillStyle=body;c.fill();
            const segments=48;
            for(let side=0;side<2;side++) {
                const z=(side===0 ? -.035 : .035)*r;
                c.beginPath();
                for(let i=0;i<=segments;i++) {
                    const a=i/segments*Math.PI*2;
                    const p=Orb.point(q,Math.cos(a)*r*.94,Math.sin(a)*r*.94,z);
                    if(i===0)c.moveTo(p.x,p.y);else c.lineTo(p.x,p.y);
                }
                c.closePath();
                c.fillStyle=side===0 ? "#241b2d" : "#201726";
                c.fill();c.strokeStyle="#7b698c";c.lineWidth=Math.max(.7,r*.012);c.stroke();
            }
        }
    }

    component ShelfPlane: Item {
        id: plane
        required property var pose
        anchors.fill: parent
        opacity: pose.alpha
        visible: opacity>0
        transform: Matrix4x4 {
            matrix: {
                const p=plane.pose,cx=plane.width/2,cy=plane.height/2;
                return Qt.matrix4x4(p.x.x,p.y.x,0,cx+p.origin.x-p.x.x*cx-p.y.x*cy,
                    p.x.y,p.y.y,0,cy+p.origin.y-p.x.y*cx-p.y.y*cy,
                    0,0,1,0, 0,0,0,1);
            }
        }
    }
    ShelfPlane {
        pose:globe.front
        readonly property real diameter: Math.min(globe.disc?.diameter ?? 0,globe.apertureRadius*1.57)
        Rectangle {
            anchors.centerIn:parent
            width:Math.min(parent.width,globe.apertureRadius*1.69);height:width;radius:width/2
            color:"#292636";border.color:"#685c78"
        }
        Image {
            anchors.centerIn:parent
            width:parent.diameter;height:width
            source:globe.disc?.artwork ?? ""
            fillMode:Image.PreserveAspectFit
            smooth:true
        }
        Rectangle {
            anchors.centerIn:parent
            width:Math.max(2,parent.diameter*.08);height:width;radius:width/2
            color:"#3a3044";border.color:"#a08fa9"
            visible:parent.diameter>0
        }
    }
    ShelfPlane {
        pose:globe.reverse
        readonly property real mediaWidth: globe.apertureRadius*1.39
        Rectangle {
            anchors.centerIn:parent
            width:parent.mediaWidth+8;height:width*.615
            radius:Math.max(2,width*.045)
            color:"#34273b";border.color:"#715c7b"
        }
        Item {
            anchors.centerIn:parent
            width:parent.mediaWidth;height:width*132.5/225.5
            MediaCassettePhysicalFace {
                visible:!!globe.cassette
                physicalCassette: globe.cassette ? Object.assign({},globe.cassette,{scale:parent.width/225.5}) : null
            }
        }
    }

    MediaDeckPx7OrbGlass {
        anchors.fill:parent
        apertureRadius:globe.apertureRadius
        orientation:globe.orientation
        opacity:.54
    }
}
