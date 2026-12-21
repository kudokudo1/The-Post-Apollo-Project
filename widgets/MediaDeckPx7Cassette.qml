import QtQuick
import "../components"

Item {
    id: slot
    required property string libraryFolder
    required property real bayFitScale
    property bool accessReady: true
    property real connectorOffset: 0
    readonly property int connectorWidth: 46
    readonly property int connectorHeight: 3
    readonly property rect sourceBounds: tapeArt.frontPaintBounds
    property string folder: ""
    property int stage: 0 // loose, ejected, or seated
    property real insertion: 0
    property real startY: 0
    property real startInsertion: 0
    property bool snapPreview: false
    property int looseGap: 10
    readonly property real tapeHeight: sourceBounds.height * bayFitScale
    readonly property real tapeWidth: sourceBounds.width * bayFitScale
    readonly property real popLip: Math.max(14,tapeHeight * .22)
    readonly property real catchDepth: looseGap + tapeHeight - popLip
    readonly property real seatDepth: looseGap + tapeHeight - 7
    readonly property real catchTolerance: Math.min(9,Math.max(5,tapeHeight * .06))
    readonly property bool available: libraryFolder !== "" || folder !== ""
    readonly property string representedFolder: folder || libraryFolder
    readonly property rect grip: Qt.rect(tape.x, Math.max(0,tape.y), tape.width,
        Math.max(0,Math.min(height,tape.y + tape.height) - Math.max(0,tape.y)))
    width: tapeWidth
    height: looseGap + tapeHeight
    visible: available
    clip: true

    function place(depth, state) {
        insertion = depth;
        stage = state;
        snapPreview = false;
    }

    // The original unobtrusive connector stays put; the opening continues
    // along the case seam, without giving the mechanism a larger port block.
    Rectangle {
        x: 0; width: parent.width; height: 1
        color: slot.snapPreview ? "#bb579f" : "#100b15"
    }
    Rectangle {
        x: slot.connectorOffset; width: slot.connectorWidth; height: slot.connectorHeight; radius: 1
        color: "#0c090f"; border.color: "#5b505e"
    }

    Item {
        id: tape
        objectName: "mediaDeckPx7FolderCassette"
        x: 0; width: slot.tapeWidth; height: slot.tapeHeight
        visible: slot.accessReady
        y: slot.looseGap - slot.insertion
        Accessible.name: slot.stage === 2 ? "Seated folder cassette. Right-click to eject."
            : slot.stage === 1 ? "Ejected folder cassette. Slide up and release to seat."
            : "Slide the current Library folder cassette up into PX-7."
        Accessible.description: slot.representedFolder
        MediaCassetteArtwork {
            id: tapeArt
            objectName: "mediaDeckPx7FullCassetteArt"
            x: -slot.sourceBounds.x * slot.bayFitScale
            y: -slot.sourceBounds.y * slot.bayFitScale
            width: implicitWidth * slot.bayFitScale
            height: implicitHeight * slot.bayFitScale
            frontOn: true
            cassettePalette: "apollo"
            mediaIdentity: slot.representedFolder
            playing: false
        }
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            preventStealing: true
            cursorShape: pressed ? Qt.ClosedHandCursor
                : slot.stage === 2 ? Qt.PointingHandCursor : Qt.OpenHandCursor
            onPressed: mouse => {
                if (mouse.button === Qt.RightButton) return;
                slot.startY = mapToItem(slot,mouse.x,mouse.y).y;
                slot.startInsertion = slot.insertion;
                if (!slot.folder) slot.folder = slot.libraryFolder;
            }
            onPositionChanged: mouse => {
                if (!(pressedButtons & Qt.LeftButton) || slot.stage === 2) return;
                const p = mapToItem(slot,mouse.x,mouse.y);
                const travel = slot.startY - p.y;
                const depth = slot.startInsertion + travel;
                slot.snapPreview = depth >= slot.catchDepth - slot.catchTolerance && travel >= 4
                    && p.x >= 1 && p.x <= slot.width - 1;
                slot.insertion = Math.max(0,Math.min(slot.catchDepth,depth));
            }
            onReleased: mouse => {
                if (mouse.button === Qt.RightButton) {
                    if (slot.stage === 2) slot.place(slot.catchDepth,1);
                    return;
                }
                if (slot.stage === 2) return;
                const p = mapToItem(slot,mouse.x,mouse.y);
                const travel = slot.startY - p.y;
                if (slot.startInsertion + travel >= slot.catchDepth - slot.catchTolerance && travel >= 4
                        && p.x >= 1 && p.x <= slot.width - 1)
                    slot.place(slot.seatDepth,2);
                else slot.place(0,0);
            }
            onCanceled: slot.place(slot.stage === 2 ? slot.seatDepth
                : slot.stage === 1 ? slot.catchDepth : 0,slot.stage)
        }
    }
}
