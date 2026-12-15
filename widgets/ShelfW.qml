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
        fillColor: Colors.dark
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
        // Two continuous physical housings, behind the shared chrome.
        // Only artwork reaches the perimeter; control hitboxes remain inset.
        readonly property var shelfMaterial: Colors.forestPlastic("post-apollo-black")
        PlasticTopDeck {
            objectName: "shelfTopHousing"
            parent: panel.contentItem
            x: 0
            y: 0
            width: parent.width
            height: Math.max(0, Math.min(parent.height,
                panel.managedBodyTop + shelfBody.topDeckHeight))
            plastic: panel.shelfMaterial.base
            plasticEdge: panel.shelfMaterial.edge
            plasticHighlight: panel.shelfMaterial.highlight
            recessShadow: panel.shelfMaterial.recess
            visible: root.menuOpen && !!panel.managedBodyHost
            z: -1
        }
        PlasticTopDeck {
            objectName: "shelfBottomHousing"
            parent: panel.contentItem
            x: 0
            y: Math.max(0, Math.min(parent.height,
                panel.managedBodyTop + shelfBody.bottomDeckTop))
            width: parent.width
            height: Math.max(0, parent.height - y)
            plastic: panel.shelfMaterial.base
            plasticEdge: panel.shelfMaterial.edge
            plasticHighlight: panel.shelfMaterial.highlight
            recessShadow: panel.shelfMaterial.recess
            visible: root.menuOpen && !!panel.managedBodyHost
            z: -1
        }
        managedBodyItem: shelfBody
        ShelfExplorerLayout {
            id: shelfBody
            parent: panel.managedBodyHost
            anchors.fill: parent
            visible: root.menuOpen && !!panel.managedBodyHost
        }
    }
}
