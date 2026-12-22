import QtQuick
import QtQuick.Shapes
import "../components"
import "MediaDeckHdmiGeometry.js" as HdmiGeometry

// HDMI cable-end artwork for previews only. No input handler or socket claim.
Item {
    id: art
    implicitWidth: 33
    implicitHeight: 50
    property bool seated: false
    property real mouthDepth: 0
    readonly property var frontLip: seated
        ? HdmiGeometry.seatedFrontLip(height,width/33,mouthDepth) : null
    // Keep the metal pin length at the original scale; the extra length
    // is molded grip and does not appear only when a port is nearby.
    readonly property real gripEnd: height - 6.525 * width / 33

    Item {
        width: art.width
        height: art.frontLip ? art.frontLip.pinLimit : art.height + 1
        clip: !!art.frontLip
        Shape {
            id: contact
            objectName: "hdmiMetalContact"
            visible: !art.seated || !!art.frontLip
            x: art.width * .14
            width: art.width * .72
            y: art.gripEnd - 1.824 * art.width / 33
            height: art.height - y
            ShapePath {
                strokeColor: "#46515e"
                strokeWidth: Math.max(.6, art.width * .023)
                fillGradient: LinearGradient {
                    x1: 0; y1: 0; x2: contact.width; y2: contact.height
                    GradientStop { position: 0; color: "#687381" }
                    GradientStop { position: .44; color: "#e8eaf0" }
                    GradientStop { position: .70; color: "#aeb9c7" }
                    GradientStop { position: 1; color: "#56616f" }
                }
                startX: 0; startY: 0
                PathLine { x: contact.width; y: 0 }
                PathLine { x: contact.width; y: contact.height * .63 }
                PathLine { x: contact.width * .84; y: contact.height }
                PathLine { x: contact.width * .16; y: contact.height }
                PathLine { x: 0; y: contact.height * .63 }
                PathLine { x: 0; y: 0 }
            }
            Rectangle {
                x: parent.width * .19; y: parent.height * .66
                width: parent.width * .62; height: parent.height * .13
                radius: height * .20
                color: "#6d532e"
            }
        }
    }

    // Use the family overmold/ribs/grain; the donor never supplies
    // either the USB-C contact or the USB-C cord policy.
    MediaDeckUsbCPlugHousing {
        objectName: "hdmiMoldedHousing"
        moldingInk: Colors.omnitrix
        anchors.fill: parent
        // Seat by moving the fixed head into the opening, not by growing
        // the molded housing to replace the hidden metal nose.
        contacting: false
        shoulderOverride: HdmiGeometry.pinchDatum * art.width / 33
        freeFaceOverride: art.height - HdmiGeometry.exposedMetal * art.width / 33
        showMetalNose: false
        waistedGrip: true
    }

    // The lower bevel is drawn by the dock SVG under this assembly. The
    // upper line paints last, as if the contact continues into the hole.
    Image {
        objectName: "hdmiSeatedFrontLip"
        visible: !!art.frontLip
        x: (art.width-width)/2
        y: art.frontLip?.y ?? 0
        width: art.frontLip?.width ?? 0
        height: art.frontLip?.height ?? 0
        rotation: 180
        source: "../assets/icons/hifi-hdmi-front-lip.svg"
        sourceSize: Qt.size(Math.ceil(width*3),Math.ceil(height*3))
    }
}
