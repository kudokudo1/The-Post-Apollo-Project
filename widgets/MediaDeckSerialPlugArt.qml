import QtQuick
import QtQuick.Shapes
import "MediaDeckSerialGeometry.js" as Serial

// Reference-shaped transparent cyan converter plug. The artwork has no
// serial/device capability; the plug datum is the bottom of the metal nose.
Item {
    id: art
    property bool serialEnd: false
    property bool seated:false
    readonly property real s: height/62
    readonly property color silver: "#d3e4e7"

    // A small visible strain-relief and foil beneath the cyan molded grip.
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 0
        width: 10*art.s; height: 17*art.s; radius: 3*art.s
        border.color: "#42767e"; border.width: .65*art.s
        gradient: Gradient {
            GradientStop { position:0; color:"#b3d6d8" }
            GradientStop { position:.5; color:"#449eac" }
            GradientStop { position:1; color:"#245e70" }
        }
        Repeater {
            model: 4
            Rectangle {
                required property int index
                y: (2+index*3)*art.s; x:art.s
                width:parent.width-2*art.s; height:art.s
                color:"#7ecdd2"; opacity:.75; radius:.4*art.s
            }
        }
    }

    // The clear body exposes a restrained circuit/foil silhouette.
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 15*art.s
        width: art.width*(art.serialEnd?.51:.75); height:18*art.s
        radius:2*art.s; color:"#385f60"; opacity:.8
        Repeater {
            model: 3
            Rectangle {
                required property int index
                x:parent.width*(.2+.24*index); y:3*art.s
                width:art.s; height:12*art.s; color:"#b4c7a8"
                opacity:.64
            }
        }
    }
    Shape {
        id: molding
        objectName: art.serialEnd ? "serialCyanMolding" : "serialUsbCCyanMolding"
        anchors.fill: parent
        ShapePath {
            strokeColor:"#367f89"; strokeWidth: .75*art.s
            fillGradient: LinearGradient {
                x1:0; y1:0; x2:art.width; y2:40*art.s
                GradientStop {position:0; color:"#c078dce1"}
                GradientStop {position:.38; color:"#a12bb7c9"}
                GradientStop {position:.75; color:"#b93691a2"}
                GradientStop {position:1; color:"#dd156e84"}
            }
            startX:art.width*.40; startY:10*art.s
            PathLine { x:art.width*.60; y:10*art.s }
            PathQuad { x:art.width*(art.serialEnd?.86:.94); y:21*art.s; controlX:art.width*.72; controlY:10*art.s }
            PathLine { x:art.width*(art.serialEnd?.86:.94); y:art.serialEnd?43*art.s:art.seated?art.height:53.01*art.s }
            PathLine { x:art.width*(art.serialEnd?.14:.06); y:art.serialEnd?43*art.s:art.seated?art.height:53.01*art.s }
            PathLine { x:art.width*(art.serialEnd?.14:.06); y:21*art.s }
            PathQuad { x:art.width*.40; y:10*art.s; controlX:art.width*.28; controlY:10*art.s }
        }
    }
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 23*art.s; width: art.width*(art.serialEnd?.55:.73); height:2*art.s
        color:"#85e1e6"; opacity:.83; radius:height/2
    }

    // Modern reversible USB-C male: same measured 27x62 housing nose,
    // width ratio and rounded silver shell as the shared USB-C connector.
    Item {
        visible: !art.serialEnd && !art.seated
        objectName:"serialUsbCMetalPlug"
        anchors.horizontalCenter:parent.horizontalCenter
        y:art.height*.817; width:art.width*.64; height:art.height*.183
        Rectangle {
            anchors.fill:parent;radius:Math.min(height/2,2.9*art.s)
            border.color:"#53636b";border.width:.7*art.s
            gradient:Gradient {
                orientation:Gradient.Horizontal
                GradientStop {position:0;color:"#818e96"}
                GradientStop {position:.32;color:"#f1f4f3"}
                GradientStop {position:.75;color:"#b7c5cc"}
                GradientStop {position:1;color:"#77868e"}
            }
        }
        Rectangle {
            anchors.horizontalCenter:parent.horizontalCenter
            y:parent.height*.67;width:parent.width*.85;height:parent.height*.24
            radius:height/2;color:"#28353b";border.color:"#a4b3b7";border.width:.45*art.s
        }
    }

    // The connector's broad stamped mounting flange feeds into the
    // translucent housing. Keep the existing three-quarter head pose:
    // the D-shell projects beyond this plate, rather than becoming it.
    // A narrow raised cyan collar frames the pressed metal without
    // increasing the connector's measured envelope.
    Rectangle {
        objectName:"serialDE9CollarRim"
        visible:art.serialEnd
        x:art.width*.012;y:35.8*art.s
        width:art.width*.976;height:22.4*art.s
        radius:2.2*art.s
        border.color:"#316e79";border.width:.7*art.s
        gradient:Gradient {
            GradientStop {position:0;color:"#a8e9eb"}
            GradientStop {position:.32;color:"#50c0ca"}
            GradientStop {position:1;color:"#318997"}
        }
    }
    Item {
        id: flange
        objectName:"serialDE9MountingFlange"
        visible:art.serialEnd
        x:art.width*.035
        y:37*art.s
        width:art.width*.93
        height:20*art.s
        readonly property real bevel:1.7*art.s
        Shape {
            anchors.fill:parent
            ShapePath {
                strokeColor:"#536873";strokeWidth:.8*art.s
                fillGradient:LinearGradient {
                    x1:0;y1:0;x2:flange.width*.3;y2:flange.height
                    GradientStop {position:0;color:"#eff9f8"}
                    GradientStop {position:.2;color:"#b5c7cc"}
                    GradientStop {position:.72;color:"#8198a1"}
                    GradientStop {position:1;color:"#dbe8e9"}
                }
                startX:flange.bevel;startY:0
                PathLine {x:flange.width-flange.bevel;y:0}
                PathLine {x:flange.width;y:flange.bevel}
                PathLine {x:flange.width;y:flange.height-flange.bevel}
                PathLine {x:flange.width-flange.bevel;y:flange.height}
                PathLine {x:flange.bevel;y:flange.height}
                PathLine {x:0;y:flange.height-flange.bevel}
                PathLine {x:0;y:flange.bevel}
                PathLine {x:flange.bevel;y:0}
            }
        }
        Rectangle {
            x:flange.bevel;y:.7*art.s;width:flange.width-2*flange.bevel
            height:1.25*art.s;radius:.5*art.s;color:"#f0fbfa";opacity:.85
        }
        Rectangle {
            x:flange.bevel;y:flange.height-1.6*art.s;width:flange.width-2*flange.bevel
            height:1.1*art.s;radius:.4*art.s;color:"#536a75"
        }
        // Separate collars around each threaded stud, set into the flange,
        // not painted cyan onto the thumbscrew or merged with the D metal.
        Repeater {
            model:art.serialEnd ? 2 : 0
            Rectangle {
                required property int index
                objectName:"serialDE9ScrewMount"+index
                x:flange.width*(index===0?.018:.802)
                y:flange.height*.65
                width:flange.width*.18;height:6.1*art.s
                radius:height*.36
                color:"#c3d5d9";border.color:"#526773";border.width:.65*art.s
                Rectangle {
                    anchors.centerIn:parent
                    width:parent.width*.48;height:parent.height*.62
                    radius:height/2;color:"#526771"
                    border.color:"#edf5f5";border.width:.5*art.s
                }
            }
        }
    }

    // The DE-9 face is drawn as a genuine trapezoid, with five pins over
    // four staggered pins. Its fasteners are independent of the D shell.
    Item {
        visible:art.serialEnd && !art.seated
        objectName:"serialDE9Face"
        x:art.width*Serial.faceXRatio; y:Serial.faceY(art.height); width:art.width*Serial.faceWidthRatio; height:Serial.faceHeight(art.height)
        Shape {
            id:dShell
            objectName:"serialDE9MetalShell"
            anchors.fill:parent
            readonly property real lowerCornerChamfer:1.2*art.s
            ShapePath {
                strokeColor:"#677177"; strokeWidth:.85*art.s
                fillGradient:LinearGradient {
                    x1:0;y1:0;x2:dShell.width;y2:dShell.height
                    GradientStop {position:0;color:"#f4f7f4"}
                    GradientStop {position:.42;color:"#9daeb6"}
                    GradientStop {position:.72;color:"#dae7e8"}
                    GradientStop {position:1;color:"#7a8a96"}
                }
                startX:0;startY:0
                PathLine {x:dShell.width;y:0}
                PathLine {x:dShell.width*(1-.16*(1-dShell.lowerCornerChamfer/dShell.height));y:dShell.height-dShell.lowerCornerChamfer}
                PathLine {x:dShell.width*.84-dShell.lowerCornerChamfer;y:dShell.height}
                PathLine {x:dShell.width*.16+dShell.lowerCornerChamfer;y:dShell.height}
                PathLine {x:dShell.width*.16*(1-dShell.lowerCornerChamfer/dShell.height);y:dShell.height-dShell.lowerCornerChamfer}
                PathLine {x:0;y:0}
            }
        }
        // Short cyan corner returns stop at the tapered metal border,
        // not inside the dark pin insert. Follow the actual D-shell
        // bevel equation, then turn along its lower metal edge.
        Repeater {
            model:2
            Shape {
                id:corner
                required property int index
                objectName:"serialDE9MetalCorner"+index
                anchors.fill:dShell
                readonly property bool leftCorner:index===0
                readonly property real upperY:height*.72-1.8*art.s
                readonly property real lowerY:height-.95*art.s
                readonly property real edgeInset:.8*art.s
                readonly property real inkWidth:1.1*art.s
                function mx(f){return leftCorner?f:width-f}
                function bevelX(y){return width*.16*y/height+edgeInset}
                ShapePath {
                    fillColor:"transparent"
                    strokeColor:"#5ac3cc";strokeWidth:corner.inkWidth
                    joinStyle:ShapePath.MiterJoin
                    capStyle:ShapePath.FlatCap
                    startX:corner.mx(corner.bevelX(corner.upperY));startY:corner.upperY
                    PathLine {x:corner.mx(corner.bevelX(corner.lowerY));y:corner.lowerY}
                    PathLine {x:corner.mx(corner.width*.31);y:corner.lowerY}
                }
            }
        }
        // Recolor the lowest remaining outer metal corner points.
        // The two trimmed tip pixels stay outside the shell, transparent.
        Repeater {
            model:2
            Rectangle {
                required property int index
                objectName:"serialDE9CyanCornerTip"+index
                width:1.3*art.s;height:1.2*art.s
                x:dShell.width*(index===0?.16:.84)-width/2
                y:dShell.height-2.7*art.s
                // Cyan at the original metal-point luminance, replacing
                // the metal pigment rather than blending a brighter overlay.
                color:"#3a7d83"
            }
        }
        Shape {
            id:dInsert
            objectName:"serialDE9DarkInsert"
            x:2*art.s;y:2.4*art.s;width:dShell.width-4*art.s;height:dShell.height-5*art.s
            ShapePath {
                strokeColor:"#293c42";strokeWidth:.6*art.s;fillColor:"#273943"
                startX:0;startY:0
                PathLine {x:dInsert.width;y:0}
                PathLine {x:dInsert.width*.83;y:dInsert.height}
                PathLine {x:dInsert.width*.17;y:dInsert.height}
                PathLine {x:0;y:0}
            }
        }
        Repeater {
            model:9
            Rectangle {
                required property int index
                objectName:"serialDE9Pin"+index
                width:Math.min(2.5*art.s,parent.width/11);height:width;radius:width/2
                x:parent.width*Serial.pinX(index)-width/2
                y:parent.height*Serial.pinY(index)-height/2
                color:"#d6ad61";border.color:"#f4e0a2";border.width:.45*art.s
            }
        }
    }

    Repeater {
        model: art.serialEnd ? 2 : 0
        Item {
            required property int index
            objectName:"serialDE9Thumbscrew"+index
            x:art.width*(index===0?.035:.805)
            y:22*art.s; width:art.width*.16; height:40*art.s
            // Threaded metal stud under translucent ribbed thumb grip.
            Rectangle {
                anchors.horizontalCenter:parent.horizontalCenter
                y:27*art.s;width:parent.width*.48;height:(art.seated?8:13)*art.s
                clip:art.seated
                color:"#c2d2d7";border.color:"#65747b";border.width:.55*art.s
                Repeater {
                    model:6
                    Rectangle {
                        required property int index
                        x:0;y:(1+index*1.8)*art.s
                        width:parent.width;height:.6*art.s;color:"#6b7a82"
                    }
                }
            }
            Rectangle {
                width:parent.width;height:29*art.s;radius:2*art.s
                gradient:Gradient {
                    orientation:Gradient.Horizontal
                    GradientStop {position:0;color:"#388794"}
                    GradientStop {position:.4;color:"#89dbe1"}
                    GradientStop {position:1;color:"#2c778b"}
                }
                border.color:"#376e79";border.width:.7*art.s
                Repeater {
                    model:3
                    Rectangle {
                        required property int index
                        x:parent.width*(.24+.22*index);y:3*art.s
                        width:.65*art.s;height:23*art.s;color:"#3b8997"
                    }
                }
            }
        }
    }
}
