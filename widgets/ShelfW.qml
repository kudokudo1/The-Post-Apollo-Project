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
    property string chassisLevel: "compact"
    readonly property int viewportWidth: screen ? screen.width : 560
    readonly property int viewportHeight: screen ? screen.height : 625
    function requestSize(level) {
        if (!menuOpen || ["compact", "expanded", "fullscreen"].indexOf(level) < 0) return;
        chassisLevel = level;
    }
    function toggle() { menuOpen = !menuOpen; }
    function close() { menuOpen = false; }

    anchors { bottom: true; right: true }
    margins { bottom: 73; right: 15 }
    // Keep the same top/bottom reserve and right anchor at all three sizes.
    readonly property int targetWidth: chassisLevel === "compact" ? 560
        : chassisLevel === "expanded" ? 1000 : viewportWidth
    readonly property int targetHeight: chassisLevel === "compact" ? 460
        : chassisLevel === "expanded" ? 720 : viewportHeight
    implicitWidth: Math.max(1, Math.min(targetWidth, viewportWidth - 30))
    implicitHeight: Math.max(1, Math.min(targetHeight, viewportHeight - 165))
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
        // Use the canonical managed header: Soul, Prism, Reload, Cube, Close.
        // Reload is visible but unavailable until the actual file service exists.
        reloadSupported: true
        reloadAvailable: false
        currentSize: root.chassisLevel
        onManagedSizeRequested: level => root.requestSize(level)
        soulExplanation: "Shelf is the independent file manager. The explorer is a visual preview with sample records. File browsing is not connected yet."
        prismExplanation: "Blue identifies Shelf and its storage domain."
        onManagedCloseRequested: root.close()
        // Same passive molded header housing used by Tomograph.
        PlasticTopDeck {
            parent: panel.contentItem
            x: 1
            y: 1
            width: Math.max(0, parent.width - 2)
            height: Math.max(0, panel.managedBodyTop - y)
            plastic: Colors.forestPlastic("post-apollo-black").base
            plasticEdge: Colors.forestPlastic("post-apollo-black").edge
            plasticHighlight: Colors.forestPlastic("post-apollo-black").highlight
            recessShadow: Colors.forestPlastic("post-apollo-black").recess
            visible: root.menuOpen && panel.managedBodyTop > 0
            z: -1
        }
        managedBody: Component {
            ShelfExplorerLayout {}
        }
    }
}
