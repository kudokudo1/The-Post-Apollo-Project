import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"

// SHELF // Minimal independent file-manager chassis.
// No file service or background activity is introduced by this milestone.
PanelWindow {
    id: root
    objectName: "shelfWindow"
    property bool menuOpen: false
    function toggle() { menuOpen = !menuOpen; }
    function close() { menuOpen = false; }

    anchors { bottom: true; right: true }
    margins { bottom: 73; right: 15 }
    implicitWidth: Math.max(1, Math.min(560, screen ? screen.width - 30 : 560))
    implicitHeight: Math.max(1, Math.min(460, screen ? screen.height - 165 : 460))
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {
        x: panel.x
        y: panel.y
        width: root.menuOpen ? panel.width : 0
        height: root.menuOpen ? panel.height : 0
    }

    WindowPanelFrame {
        id: panel
        objectName: "shelfPanel"
        anchors.fill: parent
        anchors.margins: 10
        visible: root.menuOpen
        fillColor: Colors.black
        borderColor: Colors.white
        glowColor: Colors.blue
        borderWidth: 1
        clipContent: true
        managed: true
        widgetName: "SHELF"
        managedHeadingColor: Colors.blue
        managedDividerColor: Colors.blue
        sizeOptions: [{ id: "compact", label: "COMPACT" }]
        currentSize: "compact"
        soulExplanation: "Shelf is the independent file manager. File browsing is not connected yet."
        prismExplanation: "Blue identifies Shelf and its storage domain."
        onManagedCloseRequested: root.close()
        managedBody: Component {
            Item {
                // Intentionally empty until the file browsing milestone.
            }
        }
    }
}
