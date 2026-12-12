import QtQuick
import "../services/prism/PrismContext.js" as PrismContext

// Common information chassis. Consumers own content, context and authority.
// Body slot supports fixed sections and independent scroll bodies.
Rectangle {
    id: root
    default property alias bodyData: body.data
    property bool open: false
    property bool contextActive: true
    // Prism is contextual help owned by this immediate information surface.
    // It never opens or controls the global Projector window.
    property bool prismHelpOpen: false
    property string prismContextLabel: titleFormat === Text.PlainText ? title : "CURRENT INFORMATION"
    property string prismContextExplanation: ""
    // Consumers may register actual local color roles; never infer widget
    // semantics from its hue alone.
    property var prismContextRows: []
    function closePrismHelp() {
        if (!prismHelpOpen) return false;
        if (visible && prismHelpLoader.item && prismHelpLoader.item.back()) return true;
        prismHelpOpen = false;
        return true;
    }
    onVisibleChanged: if (!visible) closePrismHelp()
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
    readonly property real managementButtonCenterX: header.x + cube.x + cube.width / 2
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
            height: root.headerManagementEnabled ? 36 : 26
            spacing: 4
            SoulPopupText {
                width: Math.max(0, parent.width - prism.width - cube.width - close.width - 3 * parent.spacing)
                height: parent.height
                text: root.prismHelpOpen ? "PRISM // VISUAL LANGUAGE" : root.title
                textFormat: root.prismHelpOpen ? Text.PlainText : root.titleFormat
                color: root.titleColor
                font.pixelSize: 12
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
            }
            PrismButton {
                id: prism
                objectName: "soulPopupPrism"
                anchors.verticalCenter: parent.verticalCenter
                width: 26
                height: 26
                available: root.visible
                selected: root.prismHelpOpen
                onLeftClicked: root.prismHelpOpen = !root.prismHelpOpen
            }
            ResizeCubeButton {
                id: cube
                objectName: root.resizeObjectName
                width: root.headerManagementEnabled ? 36 : 26
                anchors.verticalCenter: parent.verticalCenter
                Accessible.name: root.headerManagementEnabled ? "Manage this surface" : "Cycle information size"
                managementEnabled: root.headerManagementEnabled
                selected: root.headerManagementOpen
                selectedFillColor: root.headerManagementEnabled ? Colors.black : Colors.yellow
                onLeftClicked: if (!root.headerManagementEnabled) root.cycleSize()
                onResizeStepRequested: delta => root.resizeBy(delta)
                onMenuRequested: root.headerManagementRequested()
            }
            CrossCloseButton {
                id: close
                // Tesseract close retains its white-on-black idle face but
                // uses the perimeter-only halo, not the broad red wash.
                washSafePerimeter: root.headerManagementEnabled || normalFace || (!redActionFace && !wideGlowEnabled)
                wideGlowEnabled: !root.headerManagementEnabled && redActionFace
                objectName: root.closeObjectName
                anchors.verticalCenter: parent.verticalCenter
                width: 26
                height: 26
                onCloseRequested: if (!root.closePrismHelp()) root.closeRequested()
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
            visible: !root.prismHelpOpen
            enabled: visible
        },
        Loader {
            id: prismHelpLoader
            objectName: "contextualPrismHelp"
            x: root.inset
            y: headerDivider.y + headerDivider.height + root.bodyGap
            width: Math.max(0, root.width - 2 * root.inset)
            height: Math.max(0, root.height - y - root.inset)
            active: root.visible && root.prismHelpOpen
            sourceComponent: Component {
                Item {
                    id: reader
                    // The path grows only on an explicit click. Reuse one
                    // viewport instead of allocating another overlapping popup.
                    property var frames: []
                    readonly property var firstPage: PrismContext.initial(
                        root.prismContextLabel, root.prismContextExplanation,
                        root.headerManagementEnabled, root.prismContextRows)
                    readonly property var page: frames.length ? frames[frames.length - 1] : firstPage
                    function deeper() {
                        frames = PrismContext.push(frames, firstPage);
                        reading.contentY = 0;
                    }
                    function back() {
                        if (!frames.length) return false;
                        frames = PrismContext.pop(frames);
                        reading.contentY = 0;
                        return true;
                    }

                    Row {
                        id: contextHeader
                        width: parent.width
                        height: 34
                        spacing: 4
                        SoulPopupText {
                            width: Math.max(0, parent.width - contextPrism.width - contextBack.width - 2 * parent.spacing)
                            height: parent.height
                            text: "PRISM // " + (reader.frames.length + 1)
                            color: Colors.cyan
                            verticalAlignment: Text.AlignVCenter
                            elide: Text.ElideRight
                        }
                        PrismButton {
                            id: contextPrism
                            objectName: "recursiveContextPrism"
                            width: 32
                            height: 32
                            Accessible.name: "Explain the colors of this Prism layer"
                            onLeftClicked: reader.deeper()
                        }
                        CrossCloseButton {
                            id: contextBack
                            objectName: "recursiveContextBack"
                            width: 32
                            available: reader.frames.length > 0
                            Accessible.name: "Return to previous Prism explanation"
                            onCloseRequested: reader.back()
                        }
                    }
                    Rectangle {
                        id: contextDivider
                        anchors.top: contextHeader.bottom
                        width: parent.width
                        height: 1
                        color: Colors.cyan
                    }
                    Flickable {
                        id: reading
                        anchors.top: contextDivider.bottom
                        anchors.topMargin: root.gap
                        anchors.bottom: parent.bottom
                        width: parent.width
                        clip: true
                        contentWidth: width
                        contentHeight: helpColumn.implicitHeight
                        boundsBehavior: Flickable.StopAtBounds
                        flickableDirection: Flickable.VerticalFlick
                        Column {
                            id: helpColumn
                            width: reading.width
                            spacing: root.gap
                            SoulPopupText {
                                width: parent.width
                                text: reader.page.title
                                color: Colors.cyan
                                font.pixelSize: 12
                                wrapMode: Text.Wrap
                            }
                            SoulPopupText {
                                width: parent.width
                                text: reader.page.text
                                textFormat: Text.PlainText
                                color: Colors.white
                                font.pixelSize: 11
                                wrapMode: Text.Wrap
                            }
                            Repeater {
                                model: reader.page.rows
                                delegate: Column {
                                    required property var modelData
                                    width: helpColumn.width
                                    spacing: 3
                                    Row {
                                        width: parent.width
                                        spacing: 6
                                        Rectangle {
                                            width: 12
                                            height: 12
                                            color: Colors[modelData.token]
                                            border.color: Colors.white
                                            border.width: 1
                                        }
                                        SoulPopupText {
                                            width: Math.max(0, parent.width - 18)
                                            text: modelData.token.toUpperCase() + " // " + modelData.role
                                            color: modelData.token === "black" ? Colors.white : Colors[modelData.token]
                                            wrapMode: Text.Wrap
                                        }
                                    }
                                    SoulPopupText {
                                        width: parent.width
                                        text: modelData.detail
                                        color: Colors.white
                                        wrapMode: Text.Wrap
                                    }
                                }
                            }
                            SoulPopupText {
                                width: parent.width
                                text: reader.page.note
                                color: Colors.white
                                wrapMode: Text.Wrap
                            }
                        }
                    }
                }
            }
        }
    ]
}
