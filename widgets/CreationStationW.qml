import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"

// Initial horizontal workshop, independent of Projector and Cherry.
// No editor, theme application, storage, or external authority has been added.
PanelWindow {
    id: root
    objectName: "creationStationWindow"
    property bool menuOpen: false
    property color frameColor: Colors.white
    function toggle() { menuOpen = !menuOpen; }
    readonly property int gutter: 10
    // Reserve the portrait Projector footprint even while it is closed, so
    // opening it does not cover or displace this horizontal instrument.
    property real reservedLeft: 189
    readonly property real outputWidth: screen ? screen.width : 1440
    readonly property real leftOffset: Math.max(0, Math.min(reservedLeft, outputWidth - 1))
    readonly property real availableWidth: Math.max(1, outputWidth - leftOffset - 12)
    implicitWidth: Math.max(1, Math.min(880, availableWidth))
    implicitHeight: Math.max(1, Math.min(260, screen ? screen.height - 165 : 260))
    anchors { bottom: true; left: true }
    margins { bottom: 80; left: root.leftOffset }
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
    CreationStationSurface {
        id: panel
        anchors.fill: parent
        anchors.margins: root.gutter
        menuOpen: root.menuOpen
        borderColor: root.frameColor
        onCloseRequested: root.menuOpen = false
    }
}
