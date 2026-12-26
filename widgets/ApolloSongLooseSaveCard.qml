pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"
import "MediaDeckPortableOrientation.js" as Orientation

// Singleton session card. The mounted deck may grant a scoped read-only
// view of its owned storage. This window never opens or mounts a file.
PanelWindow {
    id: window
    required property var unit
    property var inventory: null
    property var visualSocket: null
    property bool visuallySeated: false
    readonly property real cardAngle: grip.rotation
    // Card's original hit-band geometry, now rotated with the exact art.
    readonly property var cardBands: [[3,2,47,4],[2,4,49,6],[2,6,51,8],
        [2,8,53,10],[2,10,56,17],[2,17,57,20],[5,20,57,34],
        [2,34,57,71],[4,71,57,74]]
    readonly property var inputRows: Orientation.inputRows(cardBands,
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
        && visualSocket.openingWidth >= grip.width && exposedCardHeight >= 10
        && visualSocket.point.x >= grip.width/2 && visualSocket.point.x <= width-grip.width/2
    signal returned()
    onVisualSocketChanged: {
        if (storageHost && storageHost.storageOwner!==visualSocket?.storageOwner) {
            visuallySeated=false;
            keepOnOutput(grip.x,grip.y);
            rememberPose();
        }
        Qt.callLater(synchronizeVisualSeat);
    }
    onVisualSocketReadyChanged: {
        if (!visualSocketReady && visuallySeated) {
            visuallySeated=false;
            keepOnOutput(grip.x,grip.y);
            rememberPose();
        }
        Qt.callLater(synchronizeVisualSeat);
    }

    function rememberPose() {
        inventory?.park(unit,Qt.point(grip.x,grip.y),grip.rotation);
    }
    function keepOnOutput(x,y,approaching=false) {
        // Permit the old top-edge exception only for an upright approach.
        const aligned=approaching && visualSocketReady && Math.abs(grip.rotation)<.1
            && Math.abs(x+grip.width/2-visualSocket.point.x)<=8;
        const minY=aligned ? Math.min(0,visualSocket.point.y-fullCardHeight-8) : null;
        const p=Orientation.clampOrigin(Qt.point(x,y),grip.width,fullCardHeight,
            grip.rotation,width,height,minY);
        grip.x=p.x; grip.y=p.y;
    }
    function moveHeld(delta) {
        const pointer=Qt.point(grip.pullOrigin.x+delta.x,grip.pullOrigin.y+delta.y);
        grip.motion=Orientation.followMotion(grip.motion,delta);
        // Card's feed edge leads the motion (unlike a cord tip at its top).
        let angle=Orientation.shortArc(0,grip.motion.angle-180);
        const upright=Orientation.originAt(pointer,grip.localContact,0);
        const tip=Orientation.worldPoint(upright,{x:grip.width/2,y:fullCardHeight},0);
        if (visualSocketReady && looseLayerState.allowsWorkDrop) {
            const distance=Math.hypot(tip.x-visualSocket.point.x,tip.y-visualSocket.point.y);
            // Correct orientation is guided before release, never inferred
            // from the mouse alone at commit. Exact feed geometry still wins.
            angle=Orientation.guidedAngle(angle,0,distance,40,12);
        }
        grip.rotation=Orientation.shortArc(0,angle);
        const p=Orientation.originAt(pointer,grip.localContact,grip.rotation);
        keepOnOutput(p.x,p.y,true);
    }
    function synchronizeVisualSeat() {
        if (!visuallySeated) return;
        if (!visualSocketReady) {
            visuallySeated=false;
            keepOnOutput(grip.x,grip.y);
            return;
        }
        grip.rotation=0;
        grip.x=visualSocket.point.x-grip.width/2;
        grip.y=visualSocket.point.y-exposedCardHeight;
        rememberPose();
    }
    function tryVisualSeat() {
        if (!visualSocketReady || visuallySeated || Math.abs(grip.rotation)>.1
                || Math.abs(grip.x+grip.width/2-visualSocket.point.x)>4
                || Math.abs(grip.y+fullCardHeight-visualSocket.point.y)>8) return false;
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
        visuallySeated=false;
        if (mouth && mouth.y >= fullCardHeight+4)
            keepOnOutput(mouth.x-grip.width/2,mouth.y-fullCardHeight-5);
        else
            keepOnOutput(grip.x+grip.width+8,grip.y+12);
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
        x: Math.max(0,Math.min(window.width-width, (window.inventory?.poseFor(window.unit)?.x ?? window.unit.position.x)))
        y: Math.max(0,Math.min(window.height-height, (window.inventory?.poseFor(window.unit)?.y ?? window.unit.position.y)))
        width: 60
        height: window.visuallySeated ? window.exposedCardHeight : window.fullCardHeight
        clip: window.visuallySeated
        transformOrigin: Item.TopLeft
        property point before
        property point localContact
        property var motion
        property bool captureActive: false
        pointerSpace: window.contentItem
        pickerAvailable: true
        Accessible.name: window.visuallySeated
            ? (window.storageMounted ? (window.assignedLabel || "Storage") + (storageHost?.allowedOperations?.includes("write") ? " card. Left click to view mounted storage; pull up or right click to eject." : " card. Left click to view read-only storage; pull up or right click to eject.")
                : "Seated SAVE card. Pull up or right click to release.")
            : "Loose SAVE card. Drag to seat, right click to return."
        onPullArmed: {
            before=Qt.point(x,y);
            const contact=Orientation.rotate(pullOrigin.x-x,pullOrigin.y-y,-rotation);
            localContact=Qt.point(contact.x,contact.y);
            motion=Orientation.startingMotion(rotation+180);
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
        onClicked: mouse => { if (mouse.button===Qt.LeftButton && window.visuallySeated) window.openStorageView(); }
        onPickOutput: {
            if (!window.ejectVisualSeat()) window.returned();
        }
        SaveCardHardware {
            width: grip.width
            height: window.fullCardHeight
            assignedLabel: window.assignedLabel
            held: grip.pressed
            hovered: grip.containsMouse
        }
    }
}
