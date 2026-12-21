import QtQuick
import "PrismContext.js" as PrismContext

// Common information chassis. Consumers own content, context and authority.
// Body slot supports fixed sections and independent scroll bodies.
Rectangle {
    id: root
    default property alias bodyData: body.data
    property bool open: false
    property bool embeddedViewport: false
    property bool trayBackOwnsClose: false
    property bool trayPhysicalManagement: false
    property var trayLocalSoulGuide: null
    // Opt-in clients may navigate real immediate-surface controls. No
    // key event escapes to the widget or another pop-up owner.
    property var trayLocalScroller: null
    property var trayManagementChild: () => null
    property bool trayLocalTextSize: false
    property bool traySoulContextEnabled: false
    property bool trayGuidePage: false
    property Item trayHelpViewport: null
    property bool traySoulHelpOpen: false
    readonly property var traySoulGuide: trayLocalSoulGuide ?? (traySoulContextEnabled ? PrismContext.soulGuide(displayedPrismPage) : null)
    readonly property Item trayChildSurface: (traySoulLoader.item?.visible ? traySoulLoader.item : null)
        || trayManagementChild()
        || (prismHelpLoader.item?.visible ? prismHelpLoader.item : null)
    readonly property Item trayActiveSurface: trayChildSurface?.trayActiveSurface ?? root
    // Store the semantic identity, not a row number that could switch
    // actions when a child opens, an option disappears or controls reorder.
    property string focusedTrayActionKind: ""
    property var trayExtraActions: []
    readonly property int trayActionIndex: trayActions.findIndex(action => action.kind === focusedTrayActionKind)
    readonly property var trayActions: {
        const actions = [];
        if (trayGuidePage) return actions;
        if (!prismHelpOpen && !traySoulHelpOpen && displayedPrismPage?.key !== "limits")
            actions.push({kind:"prism", label:"Prism help", key:prism, invoke: () => { root.prismHelpOpen = true; }});
        if (traySoulGuide && !traySoulHelpOpen)
            actions.push({kind:"soul", label:trayLocalSoulGuide ? "Explain these size controls" : "About this Prism page", invoke: () => { root.traySoulHelpOpen = true; }});
        if (headerManagementEnabled && !headerManagementOpen)
            actions.push({kind:"tesseract", label:"Manage this surface", key:cube, invoke: () => root.headerManagementRequested()});
        else if (trayLocalTextSize && !traySoulHelpOpen)
            actions.push({kind:"tesseract", label:"Cycle Soul text size", key:cube, invoke: () => root.cycleSize()});
        return actions.concat((root.trayExtraActions ?? []).filter(action => action?.enabled === true));
    }
    onTrayActionsChanged: if (focusedTrayActionKind && trayActionIndex < 0) trayClearFocus()
    readonly property var traySelectedAction: trayActions[trayActionIndex] ?? null
    function trayClearFocus() {
        focusedTrayActionKind = "";
    }
    function trayInvokeKind(kind) {
        if (!visible) return false;
        const action = trayActions.find(candidate => candidate.kind === kind);
        if (!action) return false;
        trayClearFocus();
        action.invoke();
        return true;
    }
    function revealTrayAction(action) {
        const item = action?.key;
        const scroll = trayLocalScroller;
        if (!item || !scroll?.visible || !scroll.contentItem) return;
        let ancestor = item.parent;
        while (ancestor && ancestor !== scroll.contentItem) ancestor = ancestor.parent;
        if (!ancestor) return;
        const p = item.mapToItem(scroll.contentItem,0,0);
        const min = p.y - 3;
        const max = p.y + item.height - scroll.height + 3;
        const next = min < scroll.contentY ? min : max > scroll.contentY ? max : scroll.contentY;
        if (next !== scroll.contentY) {
            scroll.cancelFlick();
            scroll.contentY = Math.max(0, Math.min(scroll.contentHeight-scroll.height,next));
        }
    }
    function trayFocus(step) {
        if (!visible || !trayActions.length || !step) return false;
        const index = trayActionIndex < 0
            ? (step > 0 ? 0 : trayActions.length - 1)
            : (trayActionIndex + Math.sign(step) + trayActions.length) % trayActions.length;
        focusedTrayActionKind = trayActions[index].kind;
        revealTrayAction(traySelectedAction);
        return true;
    }
    function trayConfirm() {
        return !!traySelectedAction && trayInvokeKind(traySelectedAction.kind);
    }
    function trayScroll(step) {
        const scroller = prismReadingLoader.item?.visible ? prismReadingLoader.item : trayLocalScroller;
        if (!visible || !scroller?.visible || !step) return false;
        scroller.cancelFlick();
        const old = scroller.contentY;
        scroller.contentY = Math.max(0, Math.min(scroller.contentHeight - scroller.height, old + step * 24));
        return old !== scroller.contentY;
    }
    property bool contextActive: true
    // Prism is contextual help owned by this immediate information surface.
    // It never opens or controls the global Projector window.
    property bool prismHelpOpen: false
    property string prismContextLabel: titleFormat === Text.PlainText ? title : "CURRENT INFORMATION"
    property string prismContextExplanation: ""
    // Consumers may register actual local color roles; never infer widget
    // semantics from its hue alone.
    property var prismContextRows: []
    // A Prism surface presents its own page. Its header Prism owns a
    // separate child, never the visibility of this surface.
    property bool prismContextSurface: false
    property var prismPage: null
    property int prismDepth: prismContextSurface ? 1 : 0
    readonly property var displayedPrismPage: prismPage || (prismContextSurface
        ? PrismContext.initial(prismContextLabel, prismContextExplanation,
                               headerManagementEnabled, prismContextRows) : null)
    property Item prismStackHost: null
    property Item prismStackViewport: null
    property real prismStackLeft: 0
    property real prismStackTop: 0
    readonly property real prismHeaderClearance: inset + headerHeight + bodyGap
    readonly property real prismButtonCenterX: header.x + prism.x + prism.width / 2
    readonly property real prismDescendantExtent: prismHelpLoader.item
        ? Math.max(prismHelpLoader.y + prismHelpLoader.height,
                   prismHelpLoader.item.prismDescendantExtent) : 0
    function closePrismHelp() {
        if (traySoulHelpOpen) {
            traySoulHelpOpen = false;
            return true;
        }
        if (!prismHelpOpen) return false;
        if (visible && prismHelpLoader.item && prismHelpLoader.item.closePrismHelp()) return true;
        prismHelpOpen = false;
        return true;
    }
    onVisibleChanged: if (!visible) {
        trayClearFocus();
        traySoulHelpOpen = false;
        closePrismHelp();
    }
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
    readonly property real managementButtonCenterX: header.x + (cube.visible ? cube.x + cube.width / 2 : header.width / 2)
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
        embeddedViewport || sizeLevel === 2 ? availableHeight
        : sizeLevel === 1 ? Math.max(minimumReadableHeight, availableHeight * 0.78)
        : Math.max(minimumReadableHeight, Math.min(naturalHeight, availableHeight * 0.55))))
    visible: contextActive && open && height > 0
    color: trayGuidePage ? Colors.dark : embeddedViewport ? "transparent" : Colors.black
    border.color: Colors.yellow
    border.width: embeddedViewport ? 0 : 1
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
                width: Math.max(0, parent.width - prism.width - parent.spacing - (cube.visible ? cube.width + parent.spacing : 0)
                    - (root.trayBackOwnsClose ? 0 : close.width + parent.spacing))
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
                anchors.verticalCenter: parent.verticalCenter
                width: 26
                height: 26
                available: root.visible && !root.trayGuidePage
                    && (!root.traySoulContextEnabled || root.displayedPrismPage?.key !== "limits")
                selected: root.prismHelpOpen || root.traySelectedAction?.key === prism
                onLeftClicked: root.prismHelpOpen = !root.prismHelpOpen
            }
            ResizeCubeButton {
                id: cube
                objectName: root.resizeObjectName
                visible: !root.trayPhysicalManagement
                enabled: visible
                width: root.headerManagementEnabled ? 36 : 26
                anchors.verticalCenter: parent.verticalCenter
                Accessible.name: root.headerManagementEnabled ? "Manage this surface"
                    : root.trayLocalTextSize ? "Cycle Soul text size" : "Cycle information size"
                available: !root.trayGuidePage
                managementEnabled: root.headerManagementEnabled
                selected: root.headerManagementOpen || root.traySelectedAction?.key === cube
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
                visible: !root.trayBackOwnsClose
                enabled: visible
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
            visible: !root.prismHelpOpen && !root.displayedPrismPage
            enabled: visible
        },
        // The existing header belongs to this surface. Keep its content
        // allocated while a child is open so closing a child restores it.
        Loader {
            id: prismReadingLoader
            objectName: "prismReadingBody"
            x: root.inset
            y: headerDivider.y + headerDivider.height + root.bodyGap
            width: Math.max(0, root.width - 2 * root.inset)
            height: Math.max(0, root.height - y - root.inset)
            active: root.visible && !!root.displayedPrismPage
            visible: active && !root.prismHelpOpen && !root.traySoulHelpOpen
            sourceComponent: Component {
                Flickable {
                    id: reading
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
                        text: root.displayedPrismPage.title
                        color: Colors.cyan
                        font.pixelSize: 12
                        wrapMode: Text.Wrap
                    }
                    SoulPopupText {
                        width: parent.width
                        text: root.displayedPrismPage.text
                        textFormat: Text.PlainText
                        color: Colors.white
                        font.pixelSize: 11
                        wrapMode: Text.Wrap
                    }
                    Repeater {
                        model: root.displayedPrismPage.rows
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
                        text: root.displayedPrismPage.note
                        color: Colors.white
                        wrapMode: Text.Wrap
                    }
                }
                }
            }
        },
        // One bounded overflow viewport for the whole visible chain. Child
        // loaders retain logical ownership but are visually mounted here,
        // so each header is a real sibling below the preceding header.
        Item {
            id: prismStackLayer
            x: 0
            y: root.prismHeaderClearance
            width: root.width
            height: Math.max(0, root.height - y)
            visible: root.prismHelpOpen && !root.prismStackHost
            z: 600
            Flickable {
                id: stackViewport
                objectName: "prismRecursiveViewport"
                anchors.fill: parent
                anchors.leftMargin: 18
                clip: true
                contentWidth: width
                contentHeight: Math.max(height, root.prismDescendantExtent)
                boundsBehavior: Flickable.StopAtBounds
                flickableDirection: Flickable.VerticalFlick
                function clampPosition() {
                    contentY = Math.max(0, Math.min(contentY, contentHeight - height));
                }
                function revealHeader(top, clearance) {
                    if (top < contentY) contentY = top;
                    else if (top + clearance > contentY + height)
                        contentY = Math.max(0, top + clearance - height);
                    clampPosition();
                }
                onContentHeightChanged: clampPosition()
                onHeightChanged: clampPosition()
            }
            NeonScrollBar {
                flickable: stackViewport
                geometryMode: "box"
                geometryHost: prismStackLayer
                placement: "left"
                visible: stackViewport.contentHeight > stackViewport.height
                autoHide: false
                railColor: Colors.cyan
                handleColor: Colors.magenta
                wheelEnabled: false
            }
        },
        Loader {
            id: prismHelpLoader
            objectName: "contextualPrismHelp"
            parent: root.prismStackHost ? root.prismStackHost : stackViewport.contentItem
            z: root.prismDepth + 1
            active: root.visible && root.prismHelpOpen
            source: active ? Qt.resolvedUrl("SoulPopup.qml") : ""
            readonly property real ownerLeft: root.prismStackHost ? root.prismStackLeft : 0
            readonly property real ownerWidth: root.prismStackHost ? root.width : stackViewport.width
            readonly property real ownerCenter: root.prismButtonCenterX
                - (root.prismStackHost ? 0 : stackViewport.x)
            readonly property var allocation: PrismContext.childGeometry(
                ownerWidth, ownerLeft, ownerCenter, item ? item.sizeLevel : 0)
            readonly property real viewportHeight: root.prismStackViewport
                ? root.prismStackViewport.height : stackViewport.height
            x: allocation.x
            y: root.prismStackHost ? root.prismStackTop + root.prismHeaderClearance : 0
            width: allocation.width
            height: PrismContext.childHeight(viewportHeight, item ? item.sizeLevel : 0)
            onLoaded: {
                const child = item;
                child.prismContextSurface = true;
                child.prismDepth = root.prismDepth + 1;
                child.prismPage = Qt.binding(() => root.displayedPrismPage
                    ? PrismContext.next(root.displayedPrismPage)
                    : PrismContext.initial(root.prismContextLabel, root.prismContextExplanation,
                                           root.headerManagementEnabled, root.prismContextRows));
                child.title = Qt.binding(() => "PRISM // " + child.prismDepth);
                child.titleColor = Colors.cyan;
                child.prismStackHost = Qt.binding(() => root.prismStackHost || stackViewport.contentItem);
                child.prismStackViewport = Qt.binding(() => root.prismStackViewport || stackViewport);
                child.prismStackLeft = Qt.binding(() => prismHelpLoader.x);
                child.prismStackTop = Qt.binding(() => prismHelpLoader.y);
                child.maximumHeight = Qt.binding(() => prismHelpLoader.height);
                child.trayBackOwnsClose = Qt.binding(() => root.trayBackOwnsClose);
                child.traySoulContextEnabled = Qt.binding(() => root.traySoulContextEnabled);
                child.trayHelpViewport = Qt.binding(() => root.trayHelpViewport);
                child.contextActive = Qt.binding(() => root.visible);
                child.open = true;
                child.prismStackViewport.revealHeader(prismHelpLoader.y, child.prismHeaderClearance);
            }
            onStatusChanged: if (status === Loader.Error) root.prismHelpOpen = false
        },
        Loader {
            id: traySoulLoader
            objectName: "contextualPrismSoulHelp"
            // The helper owns the same fixed glass as its logical Prism
            // parent, even when the parent is a node in the overflow stack.
            parent: root.trayHelpViewport || root
            anchors.fill: parent
            z: 700
            active: root.visible && root.traySoulHelpOpen && !!root.traySoulGuide
            source: active ? Qt.resolvedUrl("SoulPopup.qml") : ""
            onLoaded: {
                item.title = Qt.binding(() => root.traySoulGuide?.heading ?? "SOUL // PRISM");
                item.titleColor = Colors.yellow;
                item.trayGuidePage = true;
                item.trayPhysicalManagement = Qt.binding(() => root.trayPhysicalManagement);
                item.trayBackOwnsClose = true;
                item.embeddedViewport = true;
                item.maximumHeight = Qt.binding(() => traySoulLoader.height);
                item.prismPage = Qt.binding(() => root.traySoulGuide);
                item.open = true;
            }
            onStatusChanged: if (status === Loader.Error) root.traySoulHelpOpen = false
        },
        Connections {
            target: prismHelpLoader.item
            function onCloseRequested() { root.prismHelpOpen = false }
        }
    ]
}
