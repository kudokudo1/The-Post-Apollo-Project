import QtQuick

// Common information chassis. Consumers own content, context and authority.
// Body slot supports fixed sections and independent scroll bodies.
Rectangle {
    id: root
    default property alias bodyData: body.data
    property bool open: false
    property bool contextActive: true
    property string title: "SOUL // INFORMATION"
    property int titleFormat: Text.PlainText
    property color titleColor: Colors.yellow
    property string resizeObjectName: "soulPopupTesseract"
    property string closeObjectName: "soulPopupClose"
    property real compactTop: 0
    property real expandedTop: compactTop
    property real fullTop: expandedTop
    property real maximumHeight: 0
    property int sizeLevel: 0
    // Opt-in management for a surface that can itself own a Tesseract menu.
    property bool headerManagementEnabled: false
    property bool headerManagementOpen: false
    signal headerManagementRequested()
    property real naturalHeight: 2 * inset + headerHeight + bodyGap + body.implicitHeight
    property real minimumReadableHeight: 2 * inset + headerHeight + bodyGap
    readonly property int inset: 7
    readonly property int gap: 6
    // Compact equivalent of the 56px widget header: 12px side inset,
    // 2px divider, 8px body clearance; CPU++ supplies the 6px top gap.
    readonly property int dividerInset: Math.max(1, Math.round(header.height * 12 / 56))
    readonly property int dividerTopGap: Math.max(1, Math.round(header.height * 6 / 56))
    readonly property int bodyGap: Math.max(1, Math.round(header.height * 8 / 56))
    readonly property real headerHeight: header.height + dividerTopGap + headerDivider.height
    readonly property real availableHeight: Math.max(0, maximumHeight - Math.max(0, y - fullTop))
    y: sizeLevel === 2 ? fullTop : sizeLevel === 1 ? expandedTop : compactTop
    height: Math.max(0, Math.min(availableHeight,
        sizeLevel === 2 ? availableHeight
        : sizeLevel === 1 ? Math.max(minimumReadableHeight, availableHeight * 0.78)
        : Math.max(minimumReadableHeight, Math.min(naturalHeight, availableHeight * 0.55))))
    visible: contextActive && open && height > 0
    color: Colors.black
    border.color: Colors.yellow
    border.width: 1
    clip: true
    z: 400

    function resizeBy(delta) {
        sizeLevel = Math.max(0, Math.min(2, sizeLevel + delta))
    }
    function cycleSize() { sizeLevel = (sizeLevel + 1) % 3 }
    signal closeRequested()
    // Explicit data slots keep chassis children out of the consumer body.
    data: [
        MouseArea {
            anchors.fill: parent
            onWheel: function(wheel) { wheel.accepted = true }
        },
        Row {
            id: header
            x: root.inset
            y: root.inset
            width: Math.max(0, root.width - 2 * root.inset)
            height: 26
            spacing: 4
            SoulPopupText {
                width: Math.max(0, parent.width - prism.width - cube.width - close.width - 3 * parent.spacing)
                height: parent.height
                text: root.title
                textFormat: root.titleFormat
                color: root.titleColor
                font.pixelSize: 12
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
            }
            PrismButton {
                id: prism
                objectName: "soulPopupPrism"
                width: 26
                height: 26
                available: PrismPopupRoute.hostAvailable
                selected: PrismPopupRoute.menuOpen
                onLeftClicked: PrismPopupRoute.toggleRequested()
            }
            ResizeCubeButton {
                id: cube
                objectName: root.resizeObjectName
                width: 26
                Accessible.name: root.headerManagementEnabled ? "Manage this surface" : "Cycle information size"
                managementEnabled: root.headerManagementEnabled
                selected: root.headerManagementOpen
                onLeftClicked: if (!root.headerManagementEnabled) root.cycleSize()
                onResizeStepRequested: delta => root.resizeBy(delta)
                onMenuRequested: root.headerManagementRequested()
            }
            CloseButton {
                id: close
                objectName: root.closeObjectName
                width: 26
                height: 26
                onCloseRequested: root.closeRequested()
            }
        },
        Rectangle {
            id: headerDivider
            objectName: "soulPopupHeaderDivider"
            x: root.dividerInset
            y: header.y + header.height + root.dividerTopGap
            width: Math.max(0, root.width - 2 * root.dividerInset)
            height: Math.max(1, Math.round(header.height * 2 / 56))
            color: Colors.cyan
            HaloGlow {
                glowEnabled: root.headerManagementEnabled
                color: Colors.cyan
                baseOpacity: 0.45
                spread: 3
            }
        },
        Column {
            id: body
            x: root.inset
            y: headerDivider.y + headerDivider.height + root.bodyGap
            width: Math.max(0, root.width - 2 * root.inset)
            spacing: root.gap
        }
    ]
}
