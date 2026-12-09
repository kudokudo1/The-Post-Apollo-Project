import QtQuick

// DW1: shared presentation and contextual menus, not a window or service owner.
// Consumers supply acknowledged state and handle requests in their own window.
WindowPanelFrame {
    id: root
    objectName: "defaultWidgetFrame"
    default property alias widgetContent: body.data
    property string widgetName: ""
    property string heading: widgetName + " //"
    property color headingColor: borderColor
    property string soulExplanation: ""
    property bool contextActive: visible
    property bool reloadSupported: false
    property bool reloadAvailable: true
    property bool geometryReady: true
    property bool dimensionLocked: false
    property var sizeOptions: [
        { id: "compact", label: "COMPACT" },
        { id: "expanded", label: "EXPANDED" },
        { id: "fullscreen", label: "FULL" }
    ]
    property string currentSize: "compact"
    property int inset: 12
    property int headerGap: 7
    property int bodyGap: 10
    property bool tesseractOpen: false
    readonly property int sizeIndex: sizeOptions.findIndex(option => option.id === currentSize)
    readonly property Item bodyItem: body
    signal closeRequested()
    signal reloadRequested()
    signal sizeRequested(string level)

    clipContent: true
    function requestSize(level) {
        if (!contextActive || !geometryReady || dimensionLocked
                || !sizeOptions.some(option => option.id === level)) return false;
        sizeRequested(level);
        return true;
    }
    function stepSize(delta) {
        if (!delta || sizeIndex < 0 || tesseract.descendantOpen) return false;
        const next = Math.max(0, Math.min(sizeOptions.length - 1,
                    sizeIndex + (delta > 0 ? 1 : -1)));
        return next !== sizeIndex && requestSize(sizeOptions[next].id);
    }
    function dismissMenus() {
        if (tesseractOpen) {
            if (!tesseract.closeDescendant()) tesseractOpen = false;
            return true;
        }
        if (soul.informationOpen) {
            soul.dismissInformation();
            return true;
        }
        return false;
    }
    onContextActiveChanged: if (!contextActive) {
        tesseractOpen = false;
        soul.dismissInformation();
    }

    // Explicit inherited content slot keeps implementation children out of
    // the public widgetContent alias.
    contentData: [
        Row {
            id: header
            x: root.inset
            y: root.inset
            width: Math.max(0, root.width - 2 * root.inset)
            height: 34
            spacing: root.headerGap
            GohuText {
                width: Math.max(0, header.width - soul.width - cube.width - close.width
                    - (reload.visible ? reload.width : 0)
                    - header.spacing * (reload.visible ? 4 : 3))
                height: header.height
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
                text: root.heading
                color: root.headingColor
                font.pixelSize: 16
            }
            SoulButton {
                id: soul
                width: 32
                contextId: root.widgetName
                available: root.contextActive
                informationEnabled: !root.tesseractOpen
            }
            ReloadButton {
                id: reload
                visible: root.reloadSupported
                available: root.contextActive && root.reloadSupported && root.reloadAvailable
                onReloadRequested: root.reloadRequested()
            }
            ResizeCubeButton {
                id: cube
                managementEnabled: true
                selected: root.tesseractOpen
                available: root.contextActive
                onResizeStepRequested: delta => root.stepSize(delta)
                onMenuRequested: if (root.contextActive) {
                    soul.dismissInformation();
                    root.tesseractOpen = !root.tesseractOpen;
                }
            }
            CrossCloseButton {
                id: close
                Accessible.name: "Close " + root.widgetName
                available: root.contextActive
                onCloseRequested: root.closeRequested()
            }
        },
        Rectangle {
            id: divider
            x: root.inset
            y: header.y + header.height + 6
            width: header.width
            height: 1
            color: root.borderColor
        },
        Item {
            id: body
            x: root.inset
            y: divider.y + divider.height + root.bodyGap
            width: header.width
            height: Math.max(0, root.height - y - root.inset)
        },
        SoulPopup {
            id: information
            open: soul.informationOpen
            contextActive: root.contextActive && !root.tesseractOpen
            title: "SOUL // " + root.widgetName
            width: Math.max(0, Math.min(310, root.width - 2 * root.inset))
            x: Math.max(0, root.width - width - root.inset)
            compactTop: body.y
            expandedTop: root.inset
            maximumHeight: root.height
            onCloseRequested: soul.dismissInformation()
            SoulPopupText {
                width: parent.width
                text: root.soulExplanation || "NO CONTEXT-SPECIFIC INFORMATION YET"
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                color: Colors.white
            }
        },
        TesseractMenu {
            id: tesseract
            open: root.tesseractOpen
            contextActive: root.contextActive
            widgetName: root.widgetName
            hostWidth: root.width
            hostHeight: root.height
            compactTop: body.y
            expandedTop: root.inset
            currentSize: root.currentSize
            sizeOptions: root.sizeOptions
            ownerGeometryReady: root.geometryReady
            dimensionLocked: root.dimensionLocked
            onSizeRequested: level => root.requestSize(level)
            onCloseRequested: root.tesseractOpen = false
        }
    ]
}
