import QtQuick
import "../components"

Item {
    id: slot
    required property string libraryFolder
    property string folder: ""
    property int stage: 0 // loose, ejected, or seated
    property real insertion: 0
    property real startY: 0
    property real startInsertion: 0
    property bool snapPreview: false
    readonly property int looseGap: 10
    readonly property int tapeHeight: 27
    readonly property int catchDepth: 23
    readonly property int seatDepth: 31
    readonly property bool available: libraryFolder !== "" || folder !== ""
    readonly property string representedFolder: folder || libraryFolder
    readonly property rect grip: Qt.rect(tape.x, Math.max(0,tape.y), tape.width,
        Math.max(0,Math.min(height,tape.y + tape.height) - Math.max(0,tape.y)))
    width: 48
    height: 37
    visible: available
    clip: true

    function place(depth, state) {
        insertion = depth;
        stage = state;
        snapPreview = false;
    }

    Rectangle {
        x: 1; width: parent.width - 2; height: 3; radius: 1
        color: "#0c090f"; border.color: "#5b505e"
    }

    Item {
        id: tape
        objectName: "mediaDeckPx7FolderCassette"
        x: 2; width: parent.width - 4; height: slot.tapeHeight
        y: slot.looseGap - slot.insertion
        Accessible.name: slot.stage === 2 ? "Seated folder cassette. Right-click to eject."
            : slot.stage === 1 ? "Ejected folder cassette. Slide up and release to seat."
            : "Slide the current Library folder cassette up into PX-7."
        Accessible.description: slot.representedFolder
        MediaCassetteIcon {
            anchors.fill: parent
            detailed: true
        }
        Rectangle {
            visible: slot.stage > 0 || slot.snapPreview
            x: 3; width: parent.width - 6; height: 5; y: parent.height - 6
            radius: 1
            color: slot.snapPreview ? "#853576" : "#533046"; border.color: slot.snapPreview ? "#df70c9" : "#996980"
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
                slot.snapPreview = depth >= slot.catchDepth - 5 && travel >= 4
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
                if (slot.startInsertion + travel >= slot.catchDepth - 5 && travel >= 4
                        && p.x >= 1 && p.x <= slot.width - 1)
                    slot.place(slot.seatDepth,2);
                else slot.place(0,0);
            }
            onCanceled: slot.place(slot.stage === 2 ? slot.seatDepth
                : slot.stage === 1 ? slot.catchDepth : 0,slot.stage)
        }
    }
}
