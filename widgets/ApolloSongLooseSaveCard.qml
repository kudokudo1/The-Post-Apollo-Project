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
    signal returned()
    screen: unit.screen
    visible: !!unit.screen
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    focusable: false
    WlrLayershell.layer: WlrLayer.Overlay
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
        width: Math.ceil(right-left); height: Math.ceil(bottom-top)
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
        height: 76
        property point before
        pointerSpace: window.contentItem
        pickerAvailable: true
        Accessible.name: "Loose SAVE card (visual only). Drag to move, right click to return."
        onPullArmed: before=Qt.point(x,y)
        onPullMoved: delta => {
            x=Math.max(0,Math.min(window.width-width,before.x+delta.x));
            y=Math.max(0,Math.min(window.height-height,before.y+delta.y));
        }
        onPickOutput: window.returned()
        SaveCardHardware {
            anchors.fill: parent
            held: grip.pressed
            hovered: grip.containsMouse
        }
    }
}
