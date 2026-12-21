import QtQuick
import Quickshell
import Quickshell.Wayland
import "MediaDeckJackDimensions.js" as JackDimensions

// Standalone mic/speaker parking; both kinds of cord have their own shared
// stock/loose controller and are intentionally not rendered here.
PanelWindow {
    id: gear
    required property var unit
    property var deckWindow: null
    readonly property bool onDeckOutput: !!screen && (screen === deckWindow?.screen
        || (!!screen.name && screen.name === deckWindow?.screen?.name))
    readonly property real moduleWidth: deckWindow?.speakerModuleWidth ?? 38
    readonly property real moduleHeight: deckWindow?.speakerModuleHeight ?? 42
    readonly property real microphonePinScale: onDeckOutput
        ? (deckWindow.sharedJackScale ?? JackDimensions.normalScale) : JackDimensions.normalScale
    screen: unit.screen
    visible: !!screen
    anchors { top: true; left: true; right: true; bottom: true }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    focusable: false
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {
        x: Math.floor(grip.x); y: Math.floor(grip.y)
        width: Math.ceil(grip.width); height: Math.ceil(grip.height)
    }
    MediaDeckJackPullArea {
        id: grip
        objectName: gear.unit.id + "-module"
        x: gear.unit.position.x; y: gear.unit.position.y
        // Body datum matches a pulled-out head in the shared patch bay.
        readonly property int bodyOrigin: 7
        readonly property real pinScale: gear.unit.head === "microphone" ? gear.microphonePinScale : 1
        width: gear.moduleWidth
        height: gear.moduleHeight + bodyOrigin
        property point before
        pointerSpace: gear.contentItem
        Accessible.name: gear.unit.label + " loose module (visual only)"
        onPullArmed: before = Qt.point(x, y)
        onPullMoved: delta => {
            x = Math.max(0, Math.min(gear.width - width, before.x + delta.x));
            y = Math.max(0, Math.min(gear.height - height, before.y + delta.y));
        }
        MediaDeckJackContactPin {
            anchors.horizontalCenter: parent.horizontalCenter
            scale: grip.pinScale
            shoulderY: grip.bodyOrigin + 7 * (gear.unit.head === "microphone" ? grip.pinScale : 1)
        }
        MediaDeckDetachableSpeakerHousing {
            anchors.fill: parent; anchors.topMargin: grip.bodyOrigin
            held: grip.pressed
            hovered: grip.containsMouse
            visible: gear.unit.head === "speaker"
        }
        MediaDeckDetachableMicHousing {
            anchors.fill: parent; anchors.topMargin: grip.bodyOrigin
            collarShoulder: 5.8 * grip.pinScale
            held: grip.pressed
            hovered: grip.containsMouse
            visible: gear.unit.head === "microphone"
        }
    }
}
