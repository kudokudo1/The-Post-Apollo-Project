import QtQuick
import "../components"

// One underside slot, independent of the top spindle and its player.
// The host owns real media authority; this item supplies paint and fit only.
Item {
    id: bay
    property var packet: null
    property var stagedPacket: null
    property bool inserting: false
    property bool cycleAvailable: false
    property string mediaStandbyLabel: ""
    readonly property var actionablePacket: stagedPacket ?? packet
    readonly property real stagedWidth: stagedPacket?.media?.width ?? 0
    readonly property real stagedHeight: Math.max(0,Math.floor((stagedPacket?.media?.height ?? 0)*.78))
    signal insertRequested(var exact)
    signal cycleRequested(var exact)
    property bool preview: false
    property bool outwardUp: false
    readonly property real openingWidth: rail.openingWidth
    readonly property real openingTop: rail.openingTop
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
    MediaDeckCartridgeMouth {
        id: rail
        anchors.fill: parent
        outwardUp: bay.outwardUp
        preview: bay.preview
        showOpening: true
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
    Item {
        x:(bay.width-width)/2; y:bay.height
        width:bay.stagedWidth; height:bay.stagedHeight
        visible:!!bay.stagedPacket && !bay.outwardUp
        clip: true
        property real depth: bay.inserting ? 1 : 0
        Behavior on depth { NumberAnimation {duration:165; easing.type:Easing.OutCubic} }
        MediaCassettePhysicalFace {
            physicalCassette: bay.stagedPacket?.kind==="tape" ? bay.stagedPacket.media : null
            visible: !!physicalCassette
            y:parent.height-height-parent.depth*parent.height
        }
        MediaDeckCartridgeFace {
            cartridge:bay.stagedPacket?.kind==="dataplay" ? bay.stagedPacket.media : null
            visible:!!cartridge
            width:cartridge?.width ?? 0
            height:cartridge?.height ?? 0
            y:parent.height-height-parent.depth*parent.height
        }
    }
    Text {
        visible: !!bay.mediaStandbyLabel && !bay.outwardUp
        anchors.left:parent.left; anchors.leftMargin:4; anchors.bottom:parent.top; anchors.bottomMargin:2
        width:Math.max(0,bay.width-8)
        elide:Text.ElideRight
        text:bay.mediaStandbyLabel
        color:"#efe2f1"
        font.pixelSize:9
        style:Text.Outline
        styleColor:"#231729"
    }
    MouseArea {
        x: bay.stagedPacket ? (bay.width-bay.stagedWidth)/2 : 0
        width: bay.stagedPacket ? bay.stagedWidth : bay.width
        height: bay.height+(bay.stagedPacket ? bay.stagedHeight : 0)
        enabled: !!bay.actionablePacket && !bay.inserting
        acceptedButtons: Qt.RightButton
            | (bay.stagedPacket && !bay.outwardUp ? Qt.MiddleButton : Qt.NoButton)
            | (bay.cycleAvailable && !bay.stagedPacket ? Qt.LeftButton : Qt.NoButton)
        property var pressedPacket: null
        Accessible.role: Accessible.Button
        Accessible.name: !bay.actionablePacket ? "" : bay.actionablePacket.label
            + (bay.outwardUp ? " / eject from Shelf top slot" : bay.stagedPacket
                ? " / middle click to load; right click to eject"
                : bay.cycleAvailable ? " / left click for next; right click to eject" : " / right click to eject")
        Accessible.onPressAction: if (bay.actionablePacket && !bay.inserting) {
            if (bay.stagedPacket) bay.insertRequested(bay.stagedPacket);
            else bay.ejectRequested(bay.actionablePacket);
        }
        onPressed: pressedPacket=bay.actionablePacket
        onClicked: mouse => {
            const exact=pressedPacket;
            pressedPacket=null;
            if (!exact || exact!==bay.actionablePacket) return;
            if (mouse.button===Qt.MiddleButton && exact===bay.stagedPacket) bay.insertRequested(exact);
            else if (mouse.button===Qt.RightButton) bay.ejectRequested(exact);
            else if (mouse.button===Qt.LeftButton && bay.cycleAvailable) bay.cycleRequested(exact);
        }
        onCanceled: pressedPacket=null
    }
}
