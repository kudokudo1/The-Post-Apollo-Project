import QtQuick
import "../components"
import "../components/MediaDeckCartridgeGestures.js" as Cartridge
import "../components/PhysicalPhotoPrintPolicy.js" as Photo
import "../components/MediaFormatArtwork.js" as MediaFormats
import "MediaDeckWrittenCdrPolicy.js" as Written

// One underside slot, independent of the top spindle and its player.
// This adapter supplies typed media artwork and delegates every mouth gesture.
Item {
    id: bay
    property var packet: null
    property var stagedPacket: null
    property bool inserting: false
    property bool cycleAvailable: false
    property string mediaStandbyLabel: ""
    readonly property var actionablePacket: stagedPacket ?? packet
    function feedTurns(exact) { return exact?.kind === "tape" ? exact.feedTurns ?? 0 : 0; }
    function feedWidth(exact) {
        return feedTurns(exact)%2 ? exact?.media?.height ?? 0
            : exact?.media?.width ?? exact?.diameter ?? 0;
    }
    function feedHeight(exact) {
        return feedTurns(exact)%2 ? exact?.media?.width ?? 0
            : exact?.media?.height ?? exact?.diameter ?? 0;
    }
    readonly property real stagedWidth: feedWidth(stagedPacket)
    // Tape grips retain half the actual shell below the throat.
    // Other media keep their original, format-specific staged travel.
    readonly property real stagedHeight: Math.max(0,Math.floor(feedHeight(stagedPacket)
        *(stagedPacket?.kind === "tape" ? .50 : .78)))
    component TurnedTapeFace: Item {
        required property var exact
        width: bay.feedWidth(exact)
        height: bay.feedHeight(exact)
        Item {
            id: physicalEnvelope
            objectName: "cartridgeExactTurnedEnvelope"
            readonly property var receipt: parent.exact?.kind === "tape" ? parent.exact.media : null
            width: receipt?.width ?? 0
            height: receipt?.height ?? 0
            anchors.centerIn: parent
            rotation: bay.feedTurns(parent.exact)*90
            // Preserve the shared face's canonical blank-art offset. The
            // physical rectangle, not the SVG margins, owns the rotation.
            MediaCassettePhysicalFace {
                objectName: "cartridgeExactTurnedFace"
                physicalCassette: physicalEnvelope.receipt
                visible: !!physicalCassette
            }
        }
    }
    signal insertRequested(var exact)
    signal cycleRequested(var exact)
    property bool preview: false
    property bool outwardUp: false
    property bool fusedLips: false
    property real sideClearance: 3
    property real bedHeight: 9
    readonly property real openingWidth: rail.openingWidth
    readonly property real openingTop: rail.openingTop
    // Only a host which reserves real room for an outward grip enables it.
    property real seatExposureLimit: 0
    readonly property real seatedExposure: outwardUp && packet
        && acceptsWidth(feedWidth(packet)) ? Cartridge.exposedDepth(feedHeight(packet),seatExposureLimit) : 0
    readonly property bool canStoreCassette: outwardUp && !inserting && !stagedPacket
        && (packet?.kind==="tape" || packet?.returnable===true) && seatedExposure>0
    readonly property real exposedMediaWidth: seatedExposure > 0 ? feedWidth(packet) : 0
    readonly property bool photoPacket:packet?.kind==="cd"&&packet?.media?.kind==="shelf-file"&&!!Photo.kind(packet.media.name)
    readonly property var photoFace:Photo.geometry(feedWidth(packet),feedHeight(packet),Photo.kind(packet?.media?.name),Photo.valid(packet?.media?.shelfFile?.photo,packet?.media?.name)?packet.media.shelfFile.photo:null)
    readonly property real photoSeatAngle:photoPacket?(Number.isFinite(packet.photoGuideAngle)?packet.photoGuideAngle:(Photo.landscape(packet.media.shelfFile?.photo)?90:0)):0
    property real photoDisplayAngle:0
    onPacketChanged:{
        photoGuideMotion.stop();
        const isPhoto=packet?.kind==="cd"&&packet?.media?.kind==="shelf-file"&&!!Photo.kind(packet.media.name);
        const target=isPhoto?(Number.isFinite(packet.photoGuideAngle)?packet.photoGuideAngle:(Photo.landscape(packet.media.shelfFile?.photo)?90:0)):0;
        photoDisplayAngle=isPhoto&&Number.isFinite(packet.photoEntryAngle)?packet.photoEntryAngle:target;
        if(photoDisplayAngle!==target){photoGuideMotion.from=photoDisplayAngle;photoGuideMotion.to=target;photoGuideMotion.start();}
    }
    NumberAnimation{id:photoGuideMotion;target:bay;property:"photoDisplayAngle";duration:130;easing.type:Easing.OutCubic}
    readonly property var photoSeatBounds:Photo.rotatedBounds(photoFace,feedWidth(packet),feedHeight(packet),photoDisplayAngle)
    function exposedBand(index, count) {
        const b=Cartridge.exposedBand(exposedMediaWidth,feedHeight(packet),seatedExposure,packet?.kind==="cd"&&!photoPacket,index,count);
        if(photoPacket){
            const left=Math.ceil(photoSeatBounds.x),right=Math.floor(photoSeatBounds.x+photoSeatBounds.width);
            return Qt.rect((width-exposedMediaWidth)/2+left,openingTop-seatedExposure+b.y,Math.max(0,right-left),b.height);
        }
        return Qt.rect((width-exposedMediaWidth)/2+b.x,openingTop-seatedExposure+b.y,b.width,b.height);
    }
    QtObject {
        id: exposedMediaHit
        function contains(point: point): bool {
            const w=bay.exposedMediaWidth, h=bay.feedHeight(bay.packet);
            if (point.x<0 || point.x>=w || point.y<0 || point.y>=bay.seatedExposure+4) return false;
            if (bay.photoPacket) return point.x>=bay.photoSeatBounds.x&&point.x<bay.photoSeatBounds.x+bay.photoSeatBounds.width;
            if (bay.packet?.kind !== "cd") return true;
            return ((point.x-w/2)/(w/2))**2+((point.y-h/2)/(h/2))**2<=1;
        }
    }
    readonly property point mouthCenter: Qt.point(x+rail.mouthCenter.x,y+rail.mouthCenter.y)
    signal ejectRequested(var exact)
    readonly property real chassisInset: rail.chassisInset
    height: rail.height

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
        width: parent.width
        outwardUp: bay.outwardUp
        exposeDarkOpening: bay.outwardUp
        fusedLips: bay.fusedLips
        sideClearance: bay.sideClearance
        bedHeight: bay.bedHeight
        preview: bay.preview
        actionReceipt: !bay.inserting ? bay.actionablePacket : null
        insertEnabled: (!!bay.stagedPacket && !bay.outwardUp) || bay.canStoreCassette
        ejectEnabled: !!actionReceipt
        cycleEnabled: bay.cycleAvailable && !bay.stagedPacket
        hitLeft: bay.seatedExposure > 0 ? (bay.width-bay.exposedMediaWidth)/2
            : bay.stagedPacket ? (bay.width-bay.stagedWidth)/2 : 0
        hitTop: bay.seatedExposure > 0 ? bay.openingTop-bay.seatedExposure : 0
        hitWidth: bay.seatedExposure > 0 ? bay.exposedMediaWidth
            : bay.stagedPacket ? bay.stagedWidth : bay.width
        hitHeight: bay.seatedExposure > 0 ? bay.seatedExposure+4
            : height+(bay.stagedPacket ? bay.stagedHeight : 0)
        actionHitMask: bay.seatedExposure > 0 ? exposedMediaHit : null
        actionLabel: !actionReceipt ? "" : actionReceipt.label
            + (bay.outwardUp ? (bay.canStoreCassette
                ? " / middle click to return to filesystem; right click to eject"
                : " / right click slot to eject") : insertEnabled
                ? " / middle click to load; right click to eject"
                : cycleEnabled ? " / left click for next; right click to eject"
                    : " / right click to eject")
        onActionRequested: (exact,button) => {
            if (button===Qt.MiddleButton) bay.insertRequested(exact);
            else if (button===Qt.RightButton) bay.ejectRequested(exact);
            else if (button===Qt.LeftButton) bay.cycleRequested(exact);
        }
    }
    Item {
        x: bay.sideClearance; y: bay.openingTop-bay.seatedExposure
        width: bay.openingWidth; height: 4+bay.seatedExposure
        clip: true
        visible: !!bay.packet
        TurnedTapeFace {
            exact: bay.packet
            visible: exact?.kind === "tape"
            // Only the already-loaded sideways tape settles deeper. Keep
            // a thin seated cue at the lip; staged and ejected poses stay put.
            readonly property real settle: !bay.outwardUp && bay.feedTurns(exact)%2 === 1 ? 1.5 : 0
            x: (parent.width-width)/2
            y: bay.outwardUp ? 0 : parent.height-height-settle
        }
        MediaDeckCartridgeFace {
            cartridge: bay.packet?.kind==="dataplay" ? bay.packet.media : null
            visible: !!cartridge
            width: cartridge?.width ?? 0
            height: cartridge?.height ?? 0
            x: (parent.width-width)/2; y: bay.outwardUp ? 0 : parent.height-height
        }
        Item {
            id: seatedDiscFace
            visible: bay.packet?.kind === "cd"
            width: visible ? bay.packet.diameter : 0
            height: width
            x: (parent.width-width)/2; y: bay.outwardUp ? (bay.photoPacket ? -bay.photoSeatBounds.y : 0) : parent.height-height
            MediaFormatIcon {
                id: seatedDiscArt
                readonly property var filePrint: MediaFormats.carrierFilePrint(bay.packet?.media)
                detailed:true
                undersideLipEnabled:false
                fileName:filePrint?.name ?? ""
                fileSizeBytes:filePrint?.bytes ?? -1
                galleryPrintEnabled:!!filePrint && String(source).endsWith("/"+MediaFormats.artworkName(filePrint.format)+".svg")
                coverPng:bay.packet?.media?.coverPng ?? ""
                anchors.fill:parent
                visible: !!bay.packet?.media?.artwork && !Written.metadata(bay.packet?.media)
                source: visible ? bay.packet.media.artwork : ""
                sourceSize: Qt.size(360,360); mipmap: true
            }
            MediaDeckRecordedDiscFace {
                anchors.fill:parent
                visible:!!Written.metadata(bay.packet?.media)
                disc:visible ? bay.packet.media : null
            }
            PassiveFileCarrierFace {
                anchors.fill:parent
                visible:bay.packet?.media?.kind==="shelf-file" && (!seatedDiscArt.visible || seatedDiscArt.status===Image.Error)
                fileName:bay.packet?.media?.name ?? ""
                extension:bay.packet?.media?.extension ?? ""
                fileSizeBytes:MediaFormats.carrierFilePrint(bay.packet?.media)?.bytes ?? -1
                photoPrintEnabled:bay.packet?.media?.kind==="shelf-file"
                photo:bay.packet?.media?.shelfFile?.photo ?? null
                rotation:bay.photoPacket ? bay.photoDisplayAngle : 0
            }
            MediaFormatIcon {
                anchors.fill:parent
                visible:!!bay.packet?.media?.name && !seatedDiscArt.visible && bay.packet.media.kind!=="shelf-file" && !Written.metadata(bay.packet.media)
                detailed:true
                readonly property var filePrint: MediaFormats.carrierFilePrint(bay.packet?.media)
                galleryPrintEnabled:!!filePrint
                fileName:filePrint?.name ?? bay.packet?.media?.name ?? ""
                fileSizeBytes:filePrint?.bytes ?? bay.packet?.media?.fileSizeBytes ?? -1
                coverPng:bay.packet?.media?.coverPng ?? ""
            }
        }
    }
    Item {
        objectName: "cartridgeStagedAperture"
        x:(bay.width-width)/2; y:bay.height
        width:bay.stagedWidth; height:bay.stagedHeight
        visible:!!bay.stagedPacket && !bay.outwardUp
        clip: true
        property real depth: bay.inserting ? 1 : 0
        Behavior on depth { NumberAnimation {duration:165; easing.type:Easing.OutCubic} }
        TurnedTapeFace {
            exact: bay.stagedPacket
            visible: exact?.kind === "tape"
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
}
