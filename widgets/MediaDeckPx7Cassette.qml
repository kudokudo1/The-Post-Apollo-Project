import QtQuick
import "../components"
import "../components/MediaCassettePhysical.js" as Physical

Item {
    id: slot
    required property string libraryFolder
    required property real bayFitScale
    property bool accessReady: true
    property bool transferred: false
    property bool awaitingFeed: false
    signal stageRequested(var exact)
    property bool transferGrab: false
    property rect projection: Qt.rect(0,0,0,0)
    property bool projectionActive: false
    property bool projectionAtMouth: false
    property var projectedTape: null
    property real startX: 0
    signal takeAway(point pointer, point tapeOrigin, var cassette)
    signal moveAway(point pointer)
    signal finishAway(bool commit)
    property real connectorOffset: 0
    readonly property int connectorWidth: 46
    readonly property int connectorHeight: 3
    readonly property rect sourceBounds: tapeArt.frontPaintBounds
    property var physicalTape: null
    readonly property string folder: physicalTape?.folder ?? ""
    readonly property var faceReceipt: physicalTape ?? Physical.preview(libraryFolder,bayFitScale)
    property int stage: 0 // loose, ejected, or seated
    property real insertion: 0
    property real startY: 0
    property real startInsertion: 0
    property bool snapPreview: false
    property int looseGap: 10
    readonly property real tapeScale: faceReceipt?.scale ?? 0
    readonly property real tapeHeight: faceReceipt?.height ?? 0
    readonly property real tapeWidth: faceReceipt?.width ?? 0
    readonly property real mouthCover: 4  // front rail's visible overlap below the case
    // The print's bottom trapezoid starts at y=121.5 and ends at
    // the front outline's base. Keep the complete grip beyond the rail.
    readonly property real seatedLip: (sourceBounds.y+sourceBounds.height-121.5)*tapeScale
    readonly property real popLip: Math.max(seatedLip+mouthCover+10,tapeHeight*.43)
    readonly property real catchDepth: looseGap + tapeHeight - popLip
    readonly property real seatDepth: looseGap + tapeHeight - (seatedLip+mouthCover)
    readonly property real catchTolerance: Math.min(9,Math.max(5,tapeHeight * .06))
    readonly property bool available: libraryFolder !== "" || folder !== ""
    readonly property string representedFolder: folder || libraryFolder
    readonly property rect grip: Qt.rect(tape.x, Math.max(mouthCover,tape.y), tape.width,
        Math.max(0,Math.min(height,tape.y + tape.height) - Math.max(mouthCover,tape.y)))
    width: tapeWidth
    height: looseGap + tapeHeight
    visible: available
    clip: false

    function acceptReturned(expected) {
        if (!transferred || !Physical.valid(expected) || expected !== physicalTape) return false;
        transferred = false;
        transferGrab = false;
        place(seatDepth,2);
        return true;
    }

    function place(depth, state) {
        insertion = depth;
        stage = state;
        snapPreview = false;
    }

    // The original unobtrusive connector stays put; the opening continues
    // along the case seam, without giving the mechanism a larger port block.
    Rectangle {
        x: 0; width: parent.width; height: 1
        color: slot.snapPreview || slot.projectionAtMouth ? "#bb579f" : "#100b15"
    }
    Rectangle {
        x: slot.connectorOffset; width: slot.connectorWidth; height: slot.connectorHeight; radius: 1
        color: "#0c090f"; border.color: "#5b505e"
    }

    Item {
        id: tape
        objectName: "mediaDeckPx7FolderCassette"
        x: slot.projectionActive ? slot.projection.x : 0
        width: slot.projectionActive ? slot.projection.width : slot.tapeWidth
        height: slot.projectionActive ? slot.projection.height : slot.tapeHeight
        visible: slot.transferGrab || slot.projectionActive || (slot.accessReady && !slot.transferred)
        opacity: slot.transferred && !slot.projectionActive ? 0 : 1
        y: slot.projectionActive ? slot.projection.y : slot.looseGap - slot.insertion
        Accessible.name: slot.awaitingFeed ? "Staged folder cassette. Middle-click to feed, or right-click to return."
            : slot.stage === 2 ? "Seated folder cassette. Pull down to remove, or right-click to pop."
            : slot.stage === 1 ? "Ejected folder cassette. Middle-click to return to its seat."
            : "Slide the current Library folder cassette up to stage it at PX-7."
        Accessible.description: slot.representedFolder
        MediaCassettePhysicalFace {
            id: tapeArt
            objectName: "mediaDeckPx7FullCassetteArt"
            physicalCassette: slot.projectionActive && slot.projectedTape ? slot.projectedTape : slot.faceReceipt
        }
    }

    function pressAt(p,button) {
        if (button !== Qt.LeftButton) return;
        startX = p.x;
        startY = p.y;
        startInsertion = insertion;
        if (!physicalTape) physicalTape = Physical.issue(libraryFolder,bayFitScale);
    }
    function moveAt(p) {
        if (transferGrab) { moveAway(p); return; }
        const travel = startY - p.y;
        if (stage === 2) {
            // Pull the exposed lip straight out of its rail before the
            // existing desktop handoff takes over. Releasing a slight
            // tug leaves the original cassette seated.
            insertion = Math.max(catchDepth, Math.min(seatDepth, startInsertion + travel));
            if (startInsertion + travel < catchDepth - catchTolerance && physicalTape)
                takeAway(p,Qt.point(tape.x,tape.y),physicalTape);
            return;
        }
        if (travel < -12 || Math.abs(p.x-startX) > 24) {
            if (physicalTape) takeAway(p,Qt.point(tape.x,tape.y),physicalTape);
            return;
        }
        const depth = startInsertion + travel;
        snapPreview = depth >= catchDepth - catchTolerance && travel >= 4
            && p.x >= 1 && p.x <= width - 1;
        insertion = Math.max(0,Math.min(catchDepth,depth));
    }
    function releaseAt(p,button) {
        if (button === Qt.RightButton) {
            if (stage === 2) place(catchDepth,1);
            return;
        }
        if (transferGrab) {
            moveAway(p);
            transferGrab = false;
            finishAway(true);
            return;
        }
        if (stage === 2) {
            place(seatDepth,2);
            return;
        }
        const travel = startY - p.y;
        if (stage===1 && !awaitingFeed) { place(catchDepth,1); return; }
        if (startInsertion + travel >= catchDepth - catchTolerance && travel >= 4
                && p.x >= 1 && p.x <= width - 1) {
            awaitingFeed=true;
            place(catchDepth,1);
            stageRequested(physicalTape);
        } else {
            awaitingFeed=false;
            place(0,0);
        }
    }
    function cancelGrab() {
        if (transferGrab) {
            transferGrab = false;
            finishAway(false);
        } else place(stage === 2 ? seatDepth : stage === 1 ? catchDepth : 0,stage);
    }
}
