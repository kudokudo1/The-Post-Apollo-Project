import QtQuick
import "../../widgets"
import "../../widgets/MediaDeckCordGeometry.js" as Cord
import "../../widgets/MediaDeckCordNativeFrame.js" as Native
import "../../widgets/MediaDeckRubberProfile.js" as Rubber

// Disposable fixture actor placement matches the SwayPX #246 CI actor.
// This renderer only proposes pixels; it cannot submit or present a surface.
Item {
    id: root
    width: 224; height: 133
    property int fixtureStep: 0
    property int paintedStep: -1
    readonly property color rubberEdge: "#153f43"
    readonly property color rubberLight: "#54d3d5"
    readonly property var output: ({name:"HEADLESS-1",width,height})
    readonly property var oldPose: ({x:60,y:50,width:50,height:24})
    readonly property var newPose: ({x:60,y:100,width:50,height:24})
    readonly property var frame: Native.compose(Native.request(output,
        {serial:fixtureStep+1,output:output.name,from:oldPose,to:fixtureStep===1 ? newPose : oldPose}),
        {front:{x:103,y:62},junction:{x:123.28,y:62},angle:-90,axis:{x:1,y:0},scale:.52,seated:true},
        {front:{x:208,y:132},junction:{x:208,y:111.72},angle:180,axis:{x:0,y:-1},scale:.52,seated:true},
        true, 123, 1)
    MediaDeckRubberLead {
        anchors.fill: parent
        run: frame ? Cord.svg(frame.route,0,0) : ""
        startScale: .52; endScale: .52
        startGrip: frame?.first; endGrip: frame?.second
        cordRubberEdge: root.rubberEdge
        cordRubberLight: root.rubberLight
        cordRoundJacket: Rubber.rounded(root.rubberEdge,root.rubberLight)
        onPainted: root.paintedStep = root.fixtureStep
    }
    component FittedPlug: Item {
        required property var frame
        readonly property real connectorScale: frame.scale
        readonly property bool pinSeated: true
        x: frame.front.x; y: frame.front.y
        transformOrigin: Item.TopLeft
        rotation: frame.angle
        MediaDeckEthernetPlugArt { x: -15 * parent.connectorScale }
    }
    FittedPlug { frame: root.frame.first }
    FittedPlug { frame: root.frame.second }
    MediaDeckEthernetSocket {
        portScale: .52
        x: 109.4-width/2; y: root.frame.first.front.y-height/2
        rotation: -90
    }
    MediaDeckEthernetSocket {
        portScale: .52
        x: 208-width/2; y: 125.6-height/2
        rotation: 180
    }
}
