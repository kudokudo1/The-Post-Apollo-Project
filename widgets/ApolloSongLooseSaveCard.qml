pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"
import "MediaDeckPortableOrientation.js" as Orientation
import "MediaDeckRigidCarrierRotation.js" as RigidRotation

// Singleton session card. The mounted deck may grant a scoped read-only
// view of its owned storage. This window never opens or mounts a file.
PanelWindow {
    id: window
    required property var unit
    property var inventory: null
    property var visualSocket: null
    property bool visuallySeated: false
    property bool desktopParked:false
    property bool desktopSaveEnabled:false
    property bool desktopSavePending:false
    signal desktopSaveRequested()
    // A saved desktop location is a passive home pose, not a mounted grant.
    onDesktopParkedChanged: if (desktopParked && grip && looseLayerState && !grip.captureActive) looseLayerState.raisedForWork=false
    readonly property var initialPose: inventory?.poseFor(unit) ?? {x:unit.position.x,y:unit.position.y,angle:0}
    readonly property var initialOrigin: Orientation.clampOrigin(initialPose,60,76,initialPose.angle,width,height)
    readonly property int exposureOffset: 0
    // The unchamfered, flat lower edge feeds downward into the upper mouth.
    readonly property int flatEdgeY: 74
    readonly property real feedAngle: 0
    function atFeedAngle(angle) { return Math.abs(Orientation.shortArc(feedAngle,angle))<.1 }
    function feedPoint(origin,angle) {
        return Orientation.worldPoint(origin,{x:grip.width/2,y:flatEdgeY},angle);
    }
    function exposureBands() {
        return cardBands;
    }
    readonly property real cardAngle: grip.rotation
    // Card's original hit-band geometry, now rotated with the exact art.
    readonly property var cardBands: [[3,2,47,4],[2,4,49,6],[2,6,51,8],
        [2,8,53,10],[2,10,56,17],[2,17,57,20],[5,20,57,34],
        [2,34,57,71],[4,71,57,74]]
    readonly property var inputRows: Orientation.inputRows(exposureBands(),
        Qt.point(grip.x,grip.y),grip.rotation,grip.height)
    // Retain the exact grant endpoint that admitted this card even if a
    // later layout or workspace replacement rebuilds the visual socket.
    property var storageHost: null
    // This is the last explicitly assigned display label, not a storage
    // grant. Eject and host closure retain it with the same singleton.
    property var assignedLabelReceipt: null
    readonly property string assignedLabel: inventory
        ? inventory.association(unit)?.label ?? ""
        : assignedLabelReceipt?.unit===unit ? assignedLabelReceipt.text : ""
    readonly property bool storageMounted: visuallySeated && !!storageHost
        && storageHost.storageOwner?.saveCardStorageLease?.card===window
        && storageHost.storageOwner?.saveCardStorageMounted===true
    function releaseStorage() {
        const host=storageHost;
        storageHost=null;
        if (host) host.releaseStorage?.(window);
    }
    function openStorageView() {
        return storageMounted && storageHost.openStorageView?.(window) === true;
    }
    onVisuallySeatedChanged: if (!visuallySeated) releaseStorage()
    Component.onDestruction: releaseStorage()
    readonly property int fullCardHeight: 76
    readonly property int exposedCardHeight: Math.min(16,Math.floor(visualSocket?.point?.y ?? 0))
    readonly property bool visualSocketReady: !!visualSocket?.visible && !!visualSocket?.point
        && visualSocket.screen===unit.screen
        && visualSocket.openingWidth >= grip.width && exposedCardHeight > 2
        && visualSocket.point.x >= grip.width/2 && visualSocket.point.x <= width-grip.width/2
    signal returned()
    onVisualSocketChanged: {
        if (storageHost && storageHost.storageOwner!==visualSocket?.storageOwner) {
            ejectVisualSeat();
        }
        Qt.callLater(synchronizeVisualSeat);
    }
    onVisualSocketReadyChanged: {
        if (!visualSocketReady && visuallySeated) {
            ejectVisualSeat();
        }
        Qt.callLater(synchronizeVisualSeat);
    }

    function rememberPose() {
        if (!visuallySeated) inventory?.park(unit,Qt.point(grip.x,grip.y),grip.rotation);
    }
    function keepOnOutput(x,y,approaching=false) {
        const tip=feedPoint({x,y},grip.rotation);
        // Permit a real shallow-slot approach while holding a correctly
        // oriented card. On an unsuccessful release, clamp the whole card.
        const aligned=approaching && visualSocketReady && atFeedAngle(grip.rotation)
            && Math.abs(tip.x-visualSocket.point.x)<=8;
        const minY=aligned ? visualSocket.point.y-flatEdgeY-8 : null;
        const p=Orientation.clampOrigin(Qt.point(x,y),grip.width,fullCardHeight,
            grip.rotation,width,height,minY);
        grip.x=p.x; grip.y=p.y;
    }
    function moveHeld(delta) {
        const pointer=Qt.point(grip.pullOrigin.x+delta.x,grip.pullOrigin.y+delta.y);
        // Translation must never infer or snap the orientation from motion.
        const p=Orientation.originAt(pointer,grip.localContact,grip.rotation);
        keepOnOutput(p.x,p.y,true);
    }
    function rotateLoose(step) {
        if (visuallySeated || desktopSavePending || grip.captureActive || !step) return false;
        const next=RigidRotation.next(grip.rotation,step);
        if (!next) return false;
        const angle=Orientation.shortArc(0,next.quarterTurns*90+next.offset);
        const extent=RigidRotation.extent(grip.width,fullCardHeight,angle);
        if (extent.width>width || extent.height>height) return false;
        const center=Orientation.worldPoint({x:grip.x,y:grip.y},
            {x:grip.width/2,y:fullCardHeight/2},grip.rotation);
        const p=Orientation.originAt(center,{x:grip.width/2,y:fullCardHeight/2},angle);
        grip.rotation=angle;
        keepOnOutput(p.x,p.y);
        rememberPose();
        return true;
    }
    function synchronizeVisualSeat() {
        if (!visuallySeated) return;
        if (!visualSocketReady) {
            ejectVisualSeat();
            return;
        }
        grip.x=visualSocket.point.x-grip.width/2;
        grip.y=visualSocket.point.y-exposedCardHeight;
    }
    function tryVisualSeat() {
        const tip=feedPoint({x:grip.x,y:grip.y},grip.rotation);
        if (!visualSocketReady || visuallySeated || desktopSavePending || !atFeedAngle(grip.rotation)
                || Math.abs(tip.x-visualSocket.point.x)>4
                || Math.abs(tip.y-visualSocket.point.y)>8) return false;
        visuallySeated=true;
        const host=visualSocket;
        if (host?.admitStorage) {
            if (!host.admitStorage(window)) { visuallySeated=false; return false; }
            storageHost=host;
            if (!inventory && storageMounted && typeof host.storageLabel==="string" && host.storageLabel)
                assignedLabelReceipt=Object.freeze({unit:unit,text:host.storageLabel});
        }
        synchronizeVisualSeat();
        return true;
    }
    function ejectVisualSeat() {
        if (!visuallySeated) return false;
        const mouth=visualSocket?.point;
        const oldX=grip.x,oldY=grip.y;
        visuallySeated=false;
        if (mouth && mouth.y >= fullCardHeight+4)
            keepOnOutput(mouth.x-grip.width/2,mouth.y-fullCardHeight-5);
        else
            keepOnOutput(oldX-grip.width-8,oldY+12);
        rememberPose();
        return true;
    }
    screen: unit.screen
    visible: !!unit.screen
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    focusable: false
    property bool workingMode: true
    property QtObject looseLayerState: MediaDeckPortableLayerState {
        eligible: !window.visuallySeated
        raiseOnAcquire: !window.desktopParked
        workingMode: window.workingMode
        grabActive: grip.captureActive
    }
    WlrLayershell.layer: looseLayerState.layer === "bottom" ? WlrLayer.Bottom : WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    readonly property point cardPosition: Qt.point(grip.x,grip.y)
    readonly property Item cardGrip: grip

    // One reusable transformed silhouette; no bounding-box interception.
    // Fixed delegate count avoids allocating native regions on every drag.
    // The 60x76 card has at most 97 scanlines and two spans per scanline.
    Instantiator {
        model: 200
        delegate: Region {
            required property int index
            readonly property var row: window.inputRows[index]
            x: row?.x ?? 0; y: row?.y ?? 0
            width: row?.width ?? 0; height: row?.height ?? 0
            intersection: Intersection.Combine
        }
        onObjectAdded: (index,object)=>inputMask.regions.push(object)
        onObjectRemoved: (index,object)=>{
            inputMask.regions=Array.from(inputMask.regions).filter(region=>region!==object);
        }
    }
    mask: Region { id:inputMask }

    MediaDeckJackPullArea {
        id: grip
        objectName: "apolloSongLooseSaveCardGrip"
        x: window.initialOrigin.x
        y: window.initialOrigin.y
        width: 60
        height: window.visuallySeated ? window.exposedCardHeight : window.fullCardHeight
        clip: window.visuallySeated
        transformOrigin: Item.TopLeft
        rotation: window.initialPose.angle
        property point before
        property point localContact
        property bool captureActive: false
        pointerSpace: window.contentItem
        pickerAvailable: !window.desktopSavePending
        pickupAllowed: !window.desktopSavePending
        desktopSaveAvailable: window.desktopSaveEnabled
        onDesktopSave: window.desktopSaveRequested()
        Accessible.name: window.visuallySeated
            ? (window.storageMounted ? (window.assignedLabel || "Storage") + (storageHost?.allowedOperations?.includes("write") ? " card. Left click to view mounted storage; pull up or right click to eject." : " card. Left click to view read-only storage; pull up or right click to eject.")
                : "Seated SAVE card. Pull up or right click to release.")
            : "Loose SAVE card. Drag flat edge first to seat. Scroll to rotate; right click to return."
        onPullArmed: {
            before=Qt.point(x,y);
            const contact=Orientation.rotate(pullOrigin.x-x,pullOrigin.y-y,-rotation);
            localContact=Qt.point(contact.x,contact.y);
            captureActive=true;
        }
        onPullMoved: delta => {
            if (window.visuallySeated) {
                // A seated card may only be pulled outward, not dragged
                // deeper through its host's face.
                if (delta.y >= -5) return;
                window.visuallySeated=false;
            }
            window.moveHeld(delta);
        }
        onPullEnded: (position,dropped) => {
            if (!window.visuallySeated && !(dropped && window.looseLayerState.allowsWorkDrop && window.tryVisualSeat()))
                window.keepOnOutput(x,y);
            captureActive=false;
            window.rememberPose();
        }
        onWheel: wheel => { wheel.accepted=wheel.angleDelta.y!==0 && window.rotateLoose(wheel.angleDelta.y); }
        onClicked: mouse => { if (mouse.button===Qt.LeftButton && window.visuallySeated) window.openStorageView(); }
        onPickOutput: {
            if (!window.ejectVisualSeat()) window.returned();
        }
        HoverHandler { id: desktopSaveHover }
        MediaDeckDesktopSaveKey {
            objectName:"saveCardDesktopSave"
            anchors.horizontalCenter:parent.horizontalCenter
            y:parent.height*.54
            z:1
            pending:window.desktopSavePending
            visible:!window.visuallySeated && (window.desktopSaveEnabled || pending)
                && (desktopSaveHover.hovered || pending) && !grip.pressed
            onRequested: if (window.desktopSaveEnabled && !pending) window.desktopSaveRequested()
        }
        SaveCardHardware {
            y: -window.exposureOffset
            width: grip.width
            height: window.fullCardHeight
            assignedLabel: window.assignedLabel
            held: grip.pressed
            hovered: grip.containsMouse
        }
    }
}
