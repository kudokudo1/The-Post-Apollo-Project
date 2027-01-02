import QtQuick
import "../components"
import "../components/MediaFormatArtwork.js" as MediaFormats
import "MediaDeckWrittenCdrPolicy.js" as Written

Item {
    id: pickup
    required property var media
    required property Item spindle
    required property bool canSeat
    property var canSeatMedia: receipt => true
    property var commitWaiting: receipt => false
    signal seatTimedOut()
    signal seatAborted(var expected)
    function abortLanding() {
        if (!settlingReceipt) return;
        const exact = settlingReceipt;
        settlingReceipt = null;
        seatAborted(exact);
    }
    property var externalMedia: null
    property bool externalHover: false
    property bool awaitingSeat: false
    property var pendingMedia: null
    readonly property var presentedMedia: landing ? settlingReceipt : awaitingSeat ? (pendingMedia ?? externalMedia) : externalHover ? externalMedia : media
    readonly property real mountedDiameter: (presentedMedia?.kind === "take" || MediaFormats.isBlankDiscKind(presentedMedia?.kind))
        ? presentedMedia.diameter
        : MediaFormats.spindleKind(MediaFormats.formatFor(presentedMedia?.name ?? "")) === "mini-cd"
            ? spindle.miniDiameter : spindle.fullDiameter
    function sameReceipt(a, b) {
        if (a === b) return true;
        return a?.kind === "library" && b?.kind === "library"
            && (a.catalogEpoch && b.catalogEpoch ? a.catalogEpoch === b.catalogEpoch
                : a.epoch === b.epoch && a.route === b.route)
            && a.folder === b.folder && a.ref.source === b.ref.source
            && a.ref.id === b.ref.id;
    }
    function beginLanding(receipt) {
        if (!canSeat || !receipt || !canSeatMedia(receipt) || landing || awaitingSeat) return false;
        depth = 0;
        elapsed = 0;
        waited = 0;
        settlingReceipt = receipt;
        return true;
    }
    signal seatRequested(var expected)
    readonly property point well: Qt.point(spindle.x + spindle.spindleCenter.x,
        spindle.y + spindle.spindleCenter.y)
    readonly property point rest: Qt.point(width * .22,Math.max(65,height * .46))
    readonly property real looseDiameter: Math.max(28,Math.min(58,width * .30))
    readonly property real snapRadius: Math.max(12,spindle.fullDiameter * .17)
    property var heldReceipt: null
    property point finger: rest
    property bool moved: false
    property real depth: 0
    property var settlingReceipt: null
    readonly property bool landing: !!settlingReceipt
    readonly property real lift: awaitingSeat ? 0 : landing ? (1 - depth) * 4 : 4
    property real elapsed: 0
    property real waited: 0
    onCanSeatChanged: if (!canSeat && landing) abortLanding()
    FrameAnimation {
        running: pickup.landing
        onTriggered: {
            // A slow first render must not turn the insertion into a teleport.
            pickup.elapsed = Math.min(.21,pickup.elapsed + Math.min(.034,Math.max(0,frameTime)));
            const t = pickup.elapsed / .21;
            pickup.depth = t * t * (3 - 2 * t);
            if (t < 1) return;
            const receipt = pickup.settlingReceipt;
            if (!pickup.canSeat || !pickup.canSeatMedia(receipt)
                    || (!pickup.sameReceipt(receipt,pickup.media) && receipt !== pickup.externalMedia)) {
                pickup.abortLanding();
                return;
            }
            if (pickup.commitWaiting(receipt)) {
                pickup.waited += Math.max(0,frameTime);
                if (pickup.waited >= .55) {
                    pickup.abortLanding();
                    pickup.seatTimedOut();
                }
                return;
            }
            // Retire the animation before invoking the owner. A successful
            // synchronous seat can itself flip canSeat to false.
            pickup.settlingReceipt = null;
            pickup.seatRequested(receipt);
        }
    }
    readonly property bool preview: externalHover || (grip.pressed && moved && inZone(finger, armed))
    property bool armed: false

    function inZone(p, fromPreview = false) {
        const dx = well.x - p.x, dy = well.y - p.y;
        const radius = snapRadius + (fromPreview ? 4 : 0);
        return canSeat && spindle.visible && heldReceipt && sameReceipt(heldReceipt,media)
            && canSeatMedia(heldReceipt) && dx*dx + dy*dy <= radius * radius;
    }
    function paintPoint(mouse) {
        return grip.mapToItem(pickup,mouse.x,mouse.y);
    }

    Rectangle {
        width: 2 * pickup.snapRadius
        height: width
        x: pickup.well.x - width / 2
        y: pickup.well.y - height / 2
        radius: width / 2
        color: "transparent"
        border.color: "#f277d7"
        opacity: pickup.preview ? 1 : 0
    }
    Rectangle {
        visible: pickup.preview || pickup.landing
        width: looseDisc.width * .98; height: width
        radius: width / 2
        x: pickup.well.x - width / 2; y: pickup.well.y - height / 2 + 3
        color: "transparent"
        border.width: 2
        border.color: Qt.rgba(.06,.025,.08,(.5 - .48 * (pickup.landing ? pickup.depth : 0)))
    }
    Item {
        id: looseDisc
        // The parked selection is a small UI token. Once lifted, use
        // the physical ruler through handoff and lowering without a scale morph.
        readonly property real diameter: (pickup.preview || pickup.landing || pickup.awaitingSeat
            || (grip.pressed && pickup.moved)) ? pickup.mountedDiameter : pickup.looseDiameter
        readonly property point center: (pickup.preview || pickup.landing || pickup.awaitingSeat) ? Qt.point(pickup.well.x,pickup.well.y - pickup.lift)
            : grip.pressed && pickup.moved ? pickup.finger : pickup.rest
        width: diameter; height: diameter
        x: center.x - width / 2; y: center.y - height / 2
        MediaFormatIcon {
            anchors.fill: parent
            visible: pickup.presentedMedia?.kind !== "take" && !Written.metadata(pickup.presentedMedia) && !MediaFormats.isBlankDiscKind(pickup.presentedMedia?.kind)
            detailed: true
            readonly property var filePrint: MediaFormats.carrierFilePrint(pickup.presentedMedia)
            galleryPrintEnabled: !!filePrint
            fileName: filePrint?.name ?? pickup.presentedMedia?.name ?? ""
            fileSizeBytes: filePrint?.bytes ?? pickup.presentedMedia?.fileSizeBytes ?? -1
            coverPng: pickup.presentedMedia?.coverPng ?? ""
        }
        MediaDiscUndersideLip {
            anchors.fill: parent
            visible: takeFace.visible && takeFace.status === Image.Ready
        }
        Image {
            objectName: "mediaDeckOpticalPreviewBlank"
            anchors.fill: parent
            visible: MediaFormats.isBlankDiscKind(pickup.presentedMedia?.kind)
            source: visible ? pickup.presentedMedia.artwork : ""
            sourceSize: Qt.size(360,360)
            mipmap: true
        }
        MediaDeckRecordedDiscFace {
            id: takeFace
            objectName: "mediaDeckOpticalPreviewTakeFace"
            anchors.fill: parent
            visible: (pickup.presentedMedia?.kind === "take" || !!Written.metadata(pickup.presentedMedia))
            disc: visible ? pickup.presentedMedia : null
        }
    }
    MouseArea {
        id: grip
        objectName: "mediaDeckOpticalLooseDvdGrip"
        width: pickup.looseDiameter; height: width
        x: pickup.rest.x - width / 2; y: pickup.rest.y - height / 2
        enabled: !!pickup.media && !pickup.landing && !pickup.awaitingSeat
        acceptedButtons: Qt.LeftButton
        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        preventStealing: true
        Accessible.name: "Drag the selected disc into the Optical spindle"
        onPressed: mouse => {
            pickup.heldReceipt = pickup.media;
            pickup.finger = pickup.paintPoint(mouse);
            pickup.moved = false;
            pickup.armed = false;
        }
        onPositionChanged: mouse => {
            if (!pressed) return;
            pickup.finger = pickup.paintPoint(mouse);
            pickup.moved = true;
            pickup.armed = pickup.inZone(pickup.finger, pickup.armed);
        }
        onReleased: mouse => {
            const p = pickup.paintPoint(mouse);
            if (pickup.moved && pickup.inZone(p, pickup.armed)) {
                pickup.beginLanding(pickup.heldReceipt);
            }
            pickup.heldReceipt = null;
            pickup.moved = false;
            pickup.armed = false;
        }
        onCanceled: {
            pickup.heldReceipt = null;
            pickup.moved = false;
            pickup.armed = false;
        }
    }
}
