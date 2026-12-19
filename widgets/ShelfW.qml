import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"
import "../services/tesseract/ResizeCurve.js" as ResizeCurve

// SHELF // Minimal independent file-manager chassis.
// No file service or background activity is introduced by this milestone.
PanelWindow {
    id: root
    objectName: "shelfWindow"
    property bool menuOpen: false
    property int sizeTick: 0
    readonly property int viewportWidth: screen ? screen.width : 560
    readonly property int viewportHeight: screen ? screen.height : 625
    readonly property int maximumWidth: Math.max(1, viewportWidth - 30)
    readonly property int maximumHeight: Math.max(1, viewportHeight - 165)
    function boundedStop(tick, label, width, height) {
        return {tick: tick, label: label, width: Math.min(width, maximumWidth),
                height: Math.min(height, maximumHeight)};
    }
    // All old safe geometry remains at an explicit stop. MEDIUM is the
    // midpoint between the already supported compact and expanded sizes.
    readonly property var sizeStops: [
        boundedStop(0, "COMPACT", 560, 460),
        boundedStop(33, "MEDIUM", 780, 590),
        boundedStop(67, "EXPANDED", 1000, 720),
        boundedStop(100, "FULL", maximumWidth, maximumHeight)
    ]
    readonly property var shelfGeometry: ResizeCurve.sample(sizeTick, sizeStops) || sizeStops[0]
    readonly property bool canResize: maximumWidth > sizeStops[0].width || maximumHeight > sizeStops[0].height
    function requestSizeTick(tick) {
        if (!menuOpen || !canResize || !ResizeCurve.validTick(tick) || tick === sizeTick
                || (panel.managedManagementOpen && !panel.managedManagementOwnerActive))
            return false;
        sizeTick = tick;
        return true;
    }
    function toggle() { menuOpen = !menuOpen; }
    function close() { menuOpen = false; }

    anchors { bottom: true; right: true }
    margins { bottom: 73; right: 15 }
    // Keep the same top/bottom reserve and anchor throughout the resize curve.
    implicitWidth: shelfGeometry.width
    implicitHeight: shelfGeometry.height
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {
        x: panel.x
        y: panel.y
        width: root.menuOpen ? panel.width : 0
        height: root.menuOpen ? panel.height : 0
    }

    // Digital visual endpoint only. It is not in the analog registry and
    // exposes no file actions or pointer region. Desktop coordinates here
    // are local to this output, like the other deck cable surfaces.
    readonly property var usbCPatchPort: {
        const local = usbCSocket.paintedMouth;
        const shown = !!root.screen && root.visible && root.menuOpen
            && usbCSocket.visible && usbCSocket.status === Image.Ready;
        return {
            id: "shelf:usb-c", connector: "usb-c", screen: root.screen,
            point: shown ? Qt.point(viewportWidth - margins.right - width + local.x,
                viewportHeight - margins.bottom - height + local.y) : Qt.point(-1, -1),
            outward: Qt.point(-1, 0), visible: shown
        };
    }

    // The rotated art mounts over the chassis edge, in the transparent
    // gutter. It does not occupy the Explorer or widen Shelf's hit region.
    Image {
        id: usbCSocket
        objectName: "shelfUsbCPatchSocket"
        width: 33
        height: width * 8 / 34
        x: panel.x - (width + height) / 2 + 1
        y: panel.y + panel.height - Math.max(43, bottomHousing.height / 2) - height / 2
        readonly property point paintedMouth: Qt.point(x + width / 2 - (7.85 / 8 - .5) * height,
            y + height / 2)
        rotation: 90
        z: 1
        source: "../assets/icons/hifi-usbc-receptacle.svg"
        sourceSize: Qt.size(Math.ceil(width * 2), Math.ceil(height * 2))
        visible: root.menuOpen && panel.height >= width + 58 && panel.x >= height
        enabled: false
        Accessible.role: Accessible.Graphic
        Accessible.name: "Shelf USB-C receptacle (visual only)"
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
            pixelSize: 16
            luminousCut: true
        }
        managedHeaderPlasticMaterial: shelfMaterial
        managedDividerColor: "transparent"
        managedDividerDecoration: EngravedPlasticDivider {
            objectName: "shelfEngravedHeaderDivider"
            material: panel.shelfMaterial
            ink: Colors.blue
            glowActive: root.menuOpen
        }
        // Use the canonical managed header: Soul, Prism, Reload, Cube, Close.
        // Reload is visible but unavailable until the actual file service exists.
        reloadSupported: true
        reloadAvailable: false
        currentSize: "fixed"
        sizeOptions: [{ id: "fixed", label: "COMPACT" }]
        tesseractResizeParent: true
        tesseractResizeProgress: root.canResize ? root.sizeTick : -1
        tesseractResizeStops: root.sizeStops
        onManagedResizeProgressRequested: tick => root.requestSizeTick(tick)
        soulExplanation: "Shelf is the independent file manager. The explorer is a visual preview with sample records. File browsing is not connected yet."
        prismExplanation: "Blue identifies Shelf and its storage domain."
        onManagedCloseRequested: root.close()
        // Two continuous physical housings, behind the shared chrome.
        // Only artwork reaches the perimeter; control hitboxes remain inset.
        readonly property var shelfMaterial: Colors.shelfPlastic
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
