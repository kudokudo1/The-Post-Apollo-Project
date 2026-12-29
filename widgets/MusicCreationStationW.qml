import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"

PanelWindow {
    id: root
    objectName: "musicCreationStationWindow"
    property bool menuOpen: false
    property color frameColor: Colors.white
    function toggle() { menuOpen = !menuOpen; }
    readonly property int gutter: 10
    // Mirrored horizontal instrument. The compact Cherry footprint remains
    // reserved even when closed; wider/fullscreen layouts may cover it.
    property real reservedRight: 643
    readonly property real outputWidth: screen ? screen.width : 1440
    readonly property real rightOffset: Math.max(0, Math.min(reservedRight, Math.max(12, outputWidth - 332)))
    readonly property real availableWidth: Math.max(1, outputWidth - rightOffset - 12)
    implicitWidth: Math.max(1, Math.min(880, availableWidth))
    implicitHeight: Math.max(1, Math.min(260, screen ? screen.height - 165 : 260))
    anchors { bottom: true; right: true }
    margins { bottom: 80; right: root.rightOffset }
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: menuOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    focusable: menuOpen
    color: "transparent"
    surfaceFormat.opaque: false
    visible: true
    mask: Region {
        x: panel.x
        y: panel.y
        width: root.menuOpen ? panel.width : 0
        height: root.menuOpen ? panel.height : 0
    }
    MusicCreationStationSurface {
        id: panel
        anchors.fill: parent
        anchors.margins: root.gutter
        menuOpen: root.menuOpen
        borderColor: root.frameColor
        onCloseRequested: root.menuOpen = false
    }
}
