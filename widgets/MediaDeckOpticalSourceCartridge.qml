import QtQuick
import QtQuick.Shapes
import "../components"

// One underside slot, independent of the top spindle and its player.
// The host owns real media authority; this item supplies paint and fit only.
Item {
    id: bay
    property var packet: null
    property bool preview: false
    property bool outwardUp: false
    readonly property real openingWidth: Math.max(0, width-6)
    readonly property real openingTop: outwardUp ? height-5 : 1
    readonly property point mouthCenter: Qt.point(x+width/2,y+openingTop+2)
    signal ejectRequested(var exact)
    height: 7

    function acceptsWidth(value) {
        return Number.isFinite(value) && value >= 32 && value <= openingWidth
    }
    function aligns(left,leading,mediaWidth,mouthX,mouthY) {
        if (!acceptsWidth(mediaWidth)) return false;
        const slack=Math.max(2,(width-mediaWidth)/2-3);
        return Math.abs(left+mediaWidth/2-mouthX) <= Math.min(14,slack)
            && Math.abs(leading-mouthY) <= 13;
    }
    Shape {
        anchors.fill: parent
        rotation: bay.outwardUp ? 180 : 0
        ShapePath {
            strokeWidth: .7
            strokeColor: bay.preview ? "#c775ad" : "#66576c"
            fillColor: "#211827"
            startX: 3; startY: .15
            PathLine { x: bay.width-3; y: .15 }
            PathLine { x: bay.width; y: 2.5 }
            PathLine { x: bay.width-3; y: 6.6 }
            PathLine { x: 3; y: 6.6 }
            PathLine { x: 0; y: 2.5 }
            PathLine { x: 3; y: .15 }
        }
    }
    Rectangle {
        x: 3; y: bay.openingTop; width: bay.openingWidth; height: 4; radius: 1
        color: bay.preview ? "#552947" : "#09070b"
    }
    Item {
        x: 3; y: bay.openingTop; width: bay.openingWidth; height: 4
        clip: true
        visible: !!bay.packet
        MediaCassettePhysicalFace {
            physicalCassette: bay.packet?.kind === "tape" ? bay.packet.media : null
            visible: !!physicalCassette
            x: (parent.width-width)/2; y: bay.outwardUp ? 0 : parent.height-height
        }
        MediaDeckCartridgeFace {
            cartridge: bay.packet?.kind==="dataplay" ? bay.packet.media : null
            visible: !!cartridge
            width: cartridge?.width ?? 0
            height: cartridge?.height ?? 0
            x: (parent.width-width)/2; y: bay.outwardUp ? 0 : parent.height-height
        }
        Image {
            visible: bay.packet?.kind === "cd"
            width: visible ? bay.packet.diameter : 0
            height: width
            x: (parent.width-width)/2; y: bay.outwardUp ? 0 : parent.height-height
            source: visible ? bay.packet.media.artwork ?? "" : ""
            sourceSize: Qt.size(360,360); mipmap: true
        }
    }
    MouseArea {
        anchors.fill: parent
        enabled: !!bay.packet
        acceptedButtons: Qt.RightButton
        property var pressedPacket: null
        Accessible.role: Accessible.Button
        Accessible.name: bay.packet ? "Eject " + bay.packet.label + (bay.outwardUp ? " from Shelf top slot" : " from Optical source cartridge") : ""
        Accessible.onPressAction: if (bay.packet) bay.ejectRequested(bay.packet)
        onPressed: pressedPacket=bay.packet
        onClicked: if (pressedPacket && pressedPacket===bay.packet) bay.ejectRequested(pressedPacket)
    }
}
