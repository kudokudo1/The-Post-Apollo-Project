import QtQuick
import "../../widgets"
import "../../components"
import "../../components/Px9NumericEntry.js" as Px9Numeric

Rectangle {
    width: 289
    height: 260
    color: "#37313e"
    property alias keypad: pad
    property alias pickup: spindle
    property alias digits: pad.digits
    property alias feedback: pad.feedback
    property alias discKind: spindle.discKind

    MediaDeckOpticalNumpad {
        id: pad
        mounted: true
        readonly property var lane: Px9Numeric.mountedLane(parent.width,
            parent.height-34,spindle.pickupLowerEdge,
            spindle.x+spindle.spindleCenter.x,spindle.y+spindle.spindleCenter.y,
            spindle.fullDiameter,spindle.fullDiameter*1.27)
        visible: lane.fits
        x: lane.x ?? 0; y: lane.y ?? 0
        width: lane.width ?? 0; height: lane.height ?? 0
    }
    MediaDeckOpticalSpindle {
        id: spindle
        x: 8; y: 30
        width: parent.width-16; height: parent.height-40
        discKind: "cd"
        portableDiameter: fullDiameter*1.27
        discArtwork: Component { Rectangle { color:"#ad9cba";radius:width/2 } }
    }
}
