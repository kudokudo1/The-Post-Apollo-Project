import QtQuick
import Quickshell
import Quickshell.Wayland

// Standalone mic/speaker parking; both kinds of cord have their own shared
// stock/loose controller and are intentionally not rendered here.
PanelWindow {
    id: gear
    required property var unit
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
        width: gear.unit.head === "speaker" ? 38 : 24
        height: gear.unit.head === "speaker" ? 56 : 51
        property point before
        pointerSpace: gear.contentItem
        Accessible.name: gear.unit.label + " loose module (visual only)"
        onPullArmed: before = Qt.point(x, y)
        onPullMoved: delta => {
            x = Math.max(0, Math.min(gear.width - width, before.x + delta.x));
            y = Math.max(0, Math.min(gear.height - height, before.y + delta.y));
        }
        MediaDeckJackContactPin { anchors.horizontalCenter: parent.horizontalCenter }
        MediaDeckDetachableSpeakerHousing {
            anchors.fill: parent; anchors.topMargin: 13
            visible: gear.unit.head === "speaker"
        }
        MediaDeckDetachableMicHousing {
            anchors.fill: parent; anchors.topMargin: 13
            held: grip.pressed
            visible: gear.unit.head === "microphone"
        }
    }
}
