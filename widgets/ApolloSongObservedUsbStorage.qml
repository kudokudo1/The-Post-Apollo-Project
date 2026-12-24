pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"

// One real host attachment's passive physical representation. The bus does
// not attest connector shape or a file-access grant; no virtual jack claim.
PanelWindow {
    id: window
    required property var unit
    screen: unit.output
    visible: !!screen
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    focusable: false
    property bool workingMode: false
    property QtObject looseLayerState: MediaDeckPortableLayerState {
        eligible: true
        workingMode: window.workingMode
        grabActive: grip.captureActive
        fallbackTier: "bottom"
        raiseOnAcquire: false
    }
    WlrLayershell.layer: looseLayerState.layer === "bottom" ? WlrLayer.Bottom : WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    readonly property Item deviceGrip: grip
    readonly property string mountCaption: !unit.presentKnown ? "PRESENCE UNKNOWN" : unit.mountState === "mounted" ? "MOUNTED"
        : unit.mountState === "unmounted" ? "NOT MOUNTED" : "MOUNT UNKNOWN"
    function clampPosition(p) {
        return Qt.point(Math.max(0,Math.min(width-grip.width,p.x)),
            Math.max(0,Math.min(height-grip.height-28,p.y)));
    }
    mask: Region {
        x: Math.floor(grip.x); y: Math.floor(grip.y)
        width: Math.ceil(grip.width); height: Math.ceil(grip.height)
    }
    MediaDeckJackPullArea {
        id: grip
        objectName: "apolloSongObservedUsbStorageGrip"
        width: 33; height: 62
        readonly property point bounded: window.clampPosition(window.unit.position)
        x: bounded.x; y: bounded.y
        pointerSpace: window.contentItem
        pickerAvailable: false
        property point before
        property bool captureActive: false
        Accessible.name: "Observed USB storage. " + window.mountCaption + ". Drag to move representation."
        onPullArmed: { before=Qt.point(x,y); captureActive=true }
        onPullMoved: delta=>window.unit.position=window.clampPosition(Qt.point(before.x+delta.x,before.y+delta.y))
        onPullEnded: (position,dropped)=>captureActive=false
        // Only the representation moves. There is no action on the host
        // drive, auto-mount, virtual insertion, eject, or file access.
        Image {
            anchors.fill: parent
            source: "../assets/icons/apollosong-captive-storage.svg"
            sourceSize: Qt.size(99,186)
        }
        Rectangle {
            x: 5; y: 22; width: 23; height: 8; radius: 1.5
            color: grip.pressed ? "#a034a3" : grip.containsMouse ? "#765786" : "#4e3263"
            border.color: "#8c6d9b"
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 64; text: "USB STORAGE"; color: "#dcf3fa"
            font.pixelSize: 10; style: Text.Outline; styleColor: "#1c122e"
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 77; text: window.mountCaption; color: "#dcf3fa"
            font.pixelSize: 9; style: Text.Outline; styleColor: "#1c122e"
        }
    }
}
