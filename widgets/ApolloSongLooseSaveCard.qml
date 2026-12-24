pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"

// Singleton, session-only physical SAVE card demonstration. No storage or
// Save action, socket claim, file operation, layout record or data transfer.
PanelWindow {
    id: window
    required property var unit
    property var visualSocket: null
    // This transient receipt is only the placement of the demonstrator.
    // No block device, mount, file, capability or Save action is involved.
    property bool visuallySeated: false
    readonly property int fullCardHeight: 76
    readonly property int exposedCardHeight: Math.min(16,Math.floor(visualSocket?.point?.y ?? 0))
    readonly property bool visualSocketReady: !!visualSocket?.visible && !!visualSocket?.point
        && visualSocket.screen?.name === unit.screen?.name
        && visualSocket.openingWidth >= grip.width && exposedCardHeight >= 10
        && visualSocket.point.x >= grip.width/2 && visualSocket.point.x <= width-grip.width/2
    signal returned()
    onVisualSocketChanged: Qt.callLater(synchronizeVisualSeat)
    onVisualSocketReadyChanged: Qt.callLater(synchronizeVisualSeat)

    function keepOnOutput(x,y,approaching=false) {
        grip.x=Math.max(0,Math.min(width-grip.width,x));
        // At a top-mounted slot the card may need to approach from partly
        // above the output. Permit only this exact aligned, held approach.
        // Release away from the mouth always restores an on-screen card.
        const aligned=approaching && visualSocketReady
            && Math.abs(grip.x+grip.width/2-visualSocket.point.x)<=8;
        const minY=aligned ? Math.min(0,visualSocket.point.y-fullCardHeight-8) : 0;
        grip.y=Math.max(minY,Math.min(height-fullCardHeight,y));
    }
    function synchronizeVisualSeat() {
        if (!visuallySeated) return;
        if (!visualSocketReady) {
            visuallySeated=false;
            keepOnOutput(grip.x,grip.y);
            return;
        }
        grip.x=visualSocket.point.x-grip.width/2;
        grip.y=visualSocket.point.y-exposedCardHeight;
    }
    function tryVisualSeat() {
        if (!visualSocketReady || visuallySeated
                || Math.abs(grip.x+grip.width/2-visualSocket.point.x)>4
                || Math.abs(grip.y+fullCardHeight-visualSocket.point.y)>8) return false;
        visuallySeated=true;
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

    // Register only the solid silhouette, not the full-screen overlay.
    // The slanted top is represented by short stepped bands; cutouts remain
    // click-through except for the shallow physical extrusion.
    component CardBand: Region {
        required property real left
        required property real top
        required property real right
        required property real bottom
        x: Math.floor(grip.x+left); y: Math.floor(grip.y+top)
        width: top < grip.height ? Math.ceil(right-left) : 0
        height: Math.max(0,Math.ceil(Math.min(grip.height,bottom)-top))
        intersection: Intersection.Combine
    }
    mask: Region {
        CardBand { left:3; top:2; right:47; bottom:4 }
        CardBand { left:2; top:4; right:49; bottom:6 }
        CardBand { left:2; top:6; right:51; bottom:8 }
        CardBand { left:2; top:8; right:53; bottom:10 }
        CardBand { left:2; top:10; right:56; bottom:17 }
        CardBand { left:2; top:17; right:57; bottom:20 }
        CardBand { left:5; top:20; right:57; bottom:34 }
        CardBand { left:2; top:34; right:57; bottom:71 }
        CardBand { left:4; top:71; right:57; bottom:74 }
    }

    MediaDeckJackPullArea {
        id: grip
        objectName: "apolloSongLooseSaveCardGrip"
        x: Math.max(0,Math.min(window.width-width, window.unit.position.x))
        y: Math.max(0,Math.min(window.height-height, window.unit.position.y))
        width: 60
        height: window.visuallySeated ? window.exposedCardHeight : window.fullCardHeight
        clip: window.visuallySeated
        property point before
        property bool captureActive: false
        pointerSpace: window.contentItem
        pickerAvailable: true
        Accessible.name: window.visuallySeated
            ? "Visually seated SAVE card. Pull up or right click to release."
            : "Loose SAVE card (visual only). Drag to move, right click to return."
        onPullArmed: { before=Qt.point(x,y); captureActive=true }
        onPullMoved: delta => {
            if (window.visuallySeated) {
                // A seated card may only be pulled outward, not dragged
                // deeper through its host's face.
                if (delta.y >= -5) return;
                window.visuallySeated=false;
            }
            window.keepOnOutput(before.x+delta.x,before.y+delta.y,true);
        }
        onPullEnded: (position,dropped) => {
            if (!window.visuallySeated && !(dropped && window.looseLayerState.allowsWorkDrop && window.tryVisualSeat()))
                window.keepOnOutput(x,y);
            captureActive=false;
        }
        onPickOutput: {
            if (!window.ejectVisualSeat()) window.returned();
        }
        SaveCardHardware {
            width: grip.width
            height: window.fullCardHeight
            held: grip.pressed
            hovered: grip.containsMouse
        }
    }
}
