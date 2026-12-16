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
        fillColor: "#0B0410"
        borderColor: Colors.white
        glowColor: Colors.blue
        borderWidth: 1
        clipContent: true
        managed: true
        widgetName: "SHELF"
        managedHeadingColor: Colors.blue
        managedHeaderTitle: ShelfEngravedText {
            text: panel.widgetHeading
            ink: panel.managedHeadingColor
            recess: panel.shelfMaterial.recess
            highlight: panel.shelfMaterial.highlight
            pixelSize: 17
            luminousCut: true
        }
        managedHeaderPlasticMaterial: shelfMaterial
        managedDividerColor: "transparent"
        managedDividerDecoration: Item {
            id: shelfDivider
            objectName: "shelfEngravedHeaderDivider"
            // The managed divider still occupies one pixel. Paint the
            // engraved depth around that line without changing body spacing.
            Item {
                x: 0
                y: -3
                width: shelfDivider.width
                height: 11
                clip: true

                Rectangle {
                    id: dividerEdge
                    x: 1; y: 4
                    width: Math.max(0, parent.width - 2)
                    height: 1
                    color: Qt.tint(panel.shelfMaterial.recess, Qt.alpha(Colors.blue, 0.87))
                    z: 2
                }
                TextHashGlow {
                    requestedVisible: root.menuOpen
                    safeSource: requestedVisible ? dividerEdge : null
                    foregroundColor: Colors.blue
                    opacity: 0.46
                    verticalOffset: 0
                    z: 0
                }
                Rectangle {
                    width: parent.width
                    y: 1
                    height: 2
                    gradient: Gradient {
                        GradientStop { position: 0; color: Qt.tint(panel.shelfMaterial.base, Qt.alpha(panel.shelfMaterial.recess, 0.28)) }
                        GradientStop { position: 1; color: Qt.tint(panel.shelfMaterial.base, Qt.alpha(panel.shelfMaterial.recess, 0.52)) }
                    }
                    z: 1
                }
                Rectangle {
                    width: parent.width
                    y: 3
                    height: 1
                    color: Qt.tint(panel.shelfMaterial.base, Qt.alpha(panel.shelfMaterial.recess, 0.66))
                    z: 1
                }
                Rectangle {
                    width: parent.width
                    y: 5
                    height: 3
                    gradient: Gradient {
                        GradientStop { position: 0; color: Qt.alpha(Colors.blue, 0.26) }
                        GradientStop { position: 1; color: Qt.alpha(Colors.blue, 0) }
                    }
                    z: 1
                }
            }
        }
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
        readonly property var shelfMaterial: ({base:"#301C3A", edge:"#584363", highlight:"#907B9D", recess:"#0B0610"})
        PlasticTopDeck {
            id: topHousing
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
            id: bottomHousing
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
        // Bevels belong only to the two physical screen/housing junctions.
        Rectangle {
            parent: panel.contentItem
            x: 0; y: Math.max(0, topHousing.height - 4)
            width: parent.width; height: 4
            color: panel.shelfMaterial.recess
            visible: topHousing.visible
            z: -1
            Rectangle { anchors.top: parent.top; width: parent.width; height: 1; color: panel.shelfMaterial.highlight }
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Colors.blue; opacity: 0.65 }
        }
        Rectangle {
            parent: panel.contentItem
            x: 0; y: bottomHousing.y
            width: parent.width; height: 4
            color: panel.shelfMaterial.recess
            visible: bottomHousing.visible
            z: -1
            Rectangle { anchors.top: parent.top; width: parent.width; height: 1; color: Colors.blue; opacity: 0.65 }
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: panel.shelfMaterial.highlight }
        }
        managedBodyItem: shelfBody
        ShelfExplorerLayout {
            id: shelfBody
            material: panel.shelfMaterial
            screenColor: panel.fillColor
            outerBottomInset: panel.managedBodyHost ? Math.max(0, panel.height - panel.managedBodyTop - panel.managedBodyHost.height) : 12
            parent: panel.managedBodyHost
            anchors.fill: parent
            visible: root.menuOpen && !!panel.managedBodyHost
        }
    }
}
