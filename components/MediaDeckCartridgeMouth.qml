import QtQuick
import QtQuick.Shapes

// PX-7's real lower mounting rail and support. Host wrappers own receipt,
// staging, clearance and replay; this piece only paints and reports a mouth.
Item {
    id: mouth
    property bool bedOnly: false
    property bool integralBed: false
    property bool outwardUp: false
    property bool preview: false
    property bool showOpening: false
    property real sideClearance: 3
    property real openingInset: 1
    property real openingDepth: 4
    property var actionReceipt: null
    property bool insertEnabled: false
    property bool ejectEnabled: false
    signal actionRequested(var exact, int button)
    readonly property real openingWidth: Math.max(0,width-2*sideClearance)
    readonly property real openingTop: outwardUp ? height-openingInset-openingDepth : openingInset
    readonly property point mouthCenter: Qt.point(x+width/2,y+openingTop+openingDepth/2)

    Item {
        id: hardware
        anchors.fill: parent
        rotation: mouth.outwardUp ? 180 : 0
        Shape {
            id: bed
            visible: mouth.bedOnly || mouth.integralBed
            x: 0
            y: mouth.bedOnly ? 0 : parent.height*.32
            width: parent.width
            height: parent.height-y
            ShapePath {
                strokeWidth: .65
                strokeColor: "#51465b"
                startX: 1; startY: 1.5
                PathLine { x: bed.width-1; y: 1.5 }
                PathLine { x: bed.width-.6; y: bed.height-3 }
                PathLine { x: bed.width-4; y: bed.height-.6 }
                PathLine { x: 4; y: bed.height-.6 }
                PathLine { x: .6; y: bed.height-3 }
                PathLine { x: 1; y: 1.5 }
                fillGradient: LinearGradient {
                    x1: 0; y1: 2
                    x2: 0; y2: bed.height
                    GradientStop { position: 0; color: "#141019" }
                    GradientStop { position: .7; color: "#3b3142" }
                    GradientStop { position: 1; color: "#66546a" }
                }
            }
        }
        Shape {
            id: rail
            anchors.fill: parent
            visible: !mouth.bedOnly
            readonly property real unit: height/9
            ShapePath {
                strokeWidth: .7
                strokeColor: mouth.preview ? "#c36aa9" : "#6c5b70"
                startX: 3; startY: .5*rail.unit
                PathLine { x: rail.width-3; y: .5*rail.unit }
                PathLine { x: rail.width; y: 5*rail.unit }
                PathLine { x: rail.width-1.5; y: 8*rail.unit }
                PathLine { x: 1.5; y: 8*rail.unit }
                PathLine { x: 0; y: 5*rail.unit }
                PathLine { x: 3; y: .5*rail.unit }
                fillGradient: LinearGradient {
                    x1: 0; y1: .5*rail.unit; x2: 0; y2: 8*rail.unit
                    GradientStop { position: 0; color: "#342a3c" }
                    GradientStop { position: .46; color: "#24202c" }
                    GradientStop { position: 1; color: "#100d15" }
                }
            }
            ShapePath {
                strokeWidth: 1
                strokeColor: "#95859b"
                fillColor: "transparent"
                startX: 3; startY: 1.1*rail.unit
                PathLine { x: rail.width-3; y: 1.1*rail.unit }
            }
        }
    }
    Rectangle {
        visible: !mouth.bedOnly && mouth.showOpening
        x: mouth.sideClearance
        y: mouth.openingTop
        width: mouth.openingWidth
        height: mouth.openingDepth
        radius: 1
        color: mouth.preview ? "#552947" : "#09070b"
    }
    MouseArea {
        anchors.fill: parent
        enabled: !!mouth.actionReceipt && (mouth.insertEnabled || mouth.ejectEnabled)
        acceptedButtons: (mouth.insertEnabled ? Qt.MiddleButton : Qt.NoButton)
            | (mouth.ejectEnabled ? Qt.RightButton : Qt.NoButton)
        property var downReceipt: null
        property point downPoint
        property bool moved: false
        Accessible.role: Accessible.Button
        Accessible.name: mouth.insertEnabled ? "Insert staged cassette in PX-7" : "Eject cassette from PX-7"
        Accessible.onPressAction: {
            if (mouth.actionReceipt && enabled)
                mouth.actionRequested(mouth.actionReceipt, mouth.insertEnabled ? Qt.MiddleButton : Qt.RightButton);
        }
        onPressed: mouse => {
            downReceipt=mouth.actionReceipt;
            downPoint=Qt.point(mouse.x,mouse.y);
            moved=false;
        }
        onPositionChanged: mouse => {
            if (pressed && Math.hypot(mouse.x-downPoint.x,mouse.y-downPoint.y)>6) moved=true;
        }
        onCanceled: downReceipt=null
        onClicked: mouse => {
            if (!moved && downReceipt && downReceipt===mouth.actionReceipt)
                mouth.actionRequested(downReceipt,mouse.button);
            downReceipt=null;
        }
    }
}
