import QtQuick

// Each instance manages its immediate owner; nested instances are loaded by
// URL only after a real user gesture. No recursive inline QML type.
SoulPopup {
    id: root
    objectName: "tesseractMenu"
    property string widgetName: ""
    trayLocalScroller: scroll
    readonly property string dimensionHelpText: resizeParent
        ? "This slider resizes the menu whose Tesseract opened this panel. The size shown is the parent’s current size."
        : "This slider changes this menu only. Use the widget header Tesseract to resize the widget. Left / right click or scroll this menu's Tesseract to change its size; middle click or hold left to open another menu. Full uses the available menu area without covering the owner header. Scroll the recursive stack to reach earlier layers."
    trayLocalSoulGuide: trayPhysicalManagement ? ({
        key: "soul-guide", heading: "SOUL // TESSERACT", title: "SIZE // HELP",
        text: resizeParent
            ? (stackDepth > 0 ? dimensionHelpText : "This slider resizes the Hi-Fi deck. The size shown is the deck’s current size.")
            : "This slider changes this menu only. The physical Tesseract action (Y) opens the next level for this surface. B goes back one level.",
        rows: [], note: ""
    }) : null
    // These entries are the existing visible controls, with the same
    // capabilities as pointer input. Focusing them does not invoke anything.
    trayExtraActions: [
        { kind: "dimension-lock", label: root.dimensionLocked ? "Unlock dimensions" : "Lock dimensions", key: dimensionLock,
          enabled: dimensionLock.visible && dimensionLock.available && dimensionLock.interactive,
          invoke: () => dimensionLock.leftClicked(null) },
        { kind: "position-lock", label: root.positionLocked ? "Unlock position" : "Lock position", key: positionLock,
          enabled: positionLock.visible && positionLock.available && positionLock.interactive,
          invoke: () => positionLock.leftClicked(null) },
        { kind: "save-geometry", label: geometrySave.actionCaption, key: geometrySave,
          enabled: geometrySave.visible && geometrySave.available && geometrySave.interactive,
          invoke: () => geometrySave.leftClicked(null) },
        { kind: "size-help", label: "Size help", key: help,
          enabled: !root.trayPhysicalManagement && help.visible && help.available && help.interactive,
          invoke: () => help.leftClicked(null) },
        { kind: "output-sample", label: "Refresh output sample", key: outputSample,
          enabled: outputSample.visible && outputSample.available && outputSample.interactive,
          invoke: () => root.observationRequested() }
    ]
    trayManagementChild: () => nestedLoader.item?.visible ? nestedLoader.item : null
    // First-level widget menus share the full control layout. Child menus
    // keep only their own controls and never inherit a widget capability.
    property bool showUnsupportedOwnerControls: false
    property var sizeOptions: []
    property string currentSize: ""
    property real hostWidth: 0
    // Horizontal bounds are expressed in the shared stack's coordinates.
    // The launch center is local to the immediate containing surface.
    property real hostLeft: 0
    property real launchCenterX: hostWidth
    property real hostHeight: 0
    property bool descendantOpen: false
    // Descendants share the first menu's scrollable coordinate space instead
    // of recursively shrinking the available height. Their logical owner
    // remains the Loader that created them.
    property Item stackHost: null
    property real stackHeight: 0
    property int stackDepth: 0
    readonly property real headerClearance: inset + headerHeight + bodyGap
    readonly property real descendantExtent: nestedLoader.item
        ? Math.max(nestedLoader.item.y + nestedLoader.item.height,
                   nestedLoader.item.descendantExtent) : 0
    readonly property var surfaceSizes: [
        { id: "compact", label: "COMPACT" },
        { id: "expanded", label: "EXPANDED" },
        { id: "full", label: "FULL" }
    ]
    readonly property int ownerIndex: sizeOptions.findIndex(option => option.id === currentSize)
    property bool resizeParent: false
    // Only the immediate owner may supply acknowledged resize progress.
    property real ownerResizeProgress: -1
    property var ownerResizeStops: []
    readonly property bool incrementalDimensions: resizeParent && ownerResizeProgress !== -1
    readonly property bool incrementalReady: Number.isInteger(ownerResizeProgress)
        && ownerResizeProgress >= 0 && ownerResizeProgress <= 100
    readonly property int dimensionSliderMaximum: incrementalDimensions ? 100 : Math.max(0, dimensionOptions.length - 1)
    readonly property int dimensionSliderValue: incrementalDimensions
        ? (incrementalReady ? ownerResizeProgress : 0) : Math.max(0, dimensionIndex)
    signal resizeProgressRequested(int progress)
    function requestDimensionProgress(progress) {
        if (!incrementalDimensions || !dimensionEnabled || !Number.isInteger(progress)
                || progress < 0 || progress > 100 || progress === ownerResizeProgress) return false;
        resizeProgressRequested(progress);
        return true;
    }
    readonly property var dimensionOptions: resizeParent ? sizeOptions : surfaceSizes
    readonly property int dimensionIndex: resizeParent ? ownerIndex : sizeLevel
    readonly property bool dimensionEnabled: resizeParent
        ? ownerControlsActive && !dimensionLocked && (incrementalDimensions ? incrementalReady : ownerIndex >= 0 && sizeOptions.length > 1)
        : contextActive && open && dimensionIndex >= 0
    function requestDimensionIndex(index) {
        if (incrementalDimensions || !dimensionEnabled || !Number.isInteger(index) || index < 0 || index >= dimensionOptions.length
                || index === dimensionIndex) return false;
        if (resizeParent) {
            sizeRequested(dimensionOptions[index].id);
            return true;
        }
        return setLocalSize(index);
    }
    signal sizeRequested(string level)
    // Position capability is explicitly supplied by the immediate owner.
    // Nested menus do not inherit the outer widget's movement authority.
    property bool lockSupported: false
    property bool positionLocked: false
    property bool dimensionLocked: false
    signal locksRequested(bool lockPosition, bool lockDimensions)
    property bool ownerGeometryReady: true
    property bool lifecycleSupported: false
    property bool keepOpen: false
    property bool startupReopen: false
    signal lifecycleRequested(bool keep, bool reopen)
    property bool persistenceSupported: false
    property bool persistenceAvailable: false
    property bool persistenceDeferred: false
    property string persistenceReadout: ""
    signal geometrySaveRequested(bool replaceOtherOutput)
    readonly property bool ownerControlsActive: contextActive && open && !descendantOpen && ownerGeometryReady
    property bool observationSupported: false
    property bool observationBusy: false
    // Existing observer status is presentation-only, never an admission guard.
    property string observationPhase: "idle"
    property string observationReadout: ""
    signal observationRequested()
    property bool positionSupported: false
    property bool positionAvailable: false
    property bool positionCustom: false
    property string positionReadout: ""
    // Retain the existing programmatic preset signal for compatibility;
    // the user-facing map submits exact logical-pixel placement instead.
    signal positionRequested(real horizontal, real vertical)
    property var positionSnapshot:null
    signal positionMoveRequested(var original,real x,real y)
    signal positionResetRequested()

    title: "TESSERACT // " + widgetName
    titleColor: Colors.magenta
    resizeObjectName: "tesseractMenuSize"
    closeObjectName: "tesseractMenuClose"
    headerManagementEnabled: true
    headerManagementOpen: descendantOpen
    onHeaderManagementRequested: descendantOpen = !descendantOpen
    // Open below the invoking cube, then clamp into the immediate owner.
    // Keep a readable floor rather than shrinking indefinitely with depth.
    function horizontalGeometry(span, left, center, level) {
        const available = Math.max(0, span);
        const compact = Math.min(available, 400, Math.max(300, available * 0.8));
        const expanded = Math.min(available, 560, Math.max(compact, available * 0.92));
        const w = level === 2 ? available : level === 1 ? expanded : compact;
        return { x: left + Math.max(0, Math.min(available - w, center - w / 2)), width: w };
    }
    readonly property var horizontalAllocation: horizontalGeometry(hostWidth, hostLeft, launchCenterX, sizeLevel)
    width: embeddedViewport ? hostWidth : horizontalAllocation.width
    x: embeddedViewport ? hostLeft : horizontalAllocation.x
    function setLocalSize(index) {
        if (!contextActive || !open || index < 0 || index >= surfaceSizes.length || index % 1 !== 0)
            return false;
        sizeLevel = index;
        return true;
    }
    // All size modes preserve the owner header. Nested coordinates are
    // absolute within the shared scroll content, not the shrinking parent.
    fullTop: compactTop
    y: Math.max(compactTop, sizeLevel === 2 ? fullTop : sizeLevel === 1 ? expandedTop : compactTop)
    maximumHeight: Math.max(0, hostHeight - (stackHost ? 0 : fullTop))
    naturalHeight: 2 * inset + headerHeight + bodyGap + controls.implicitHeight
    minimumReadableHeight: naturalHeight
    onOpenChanged: {
        if (open) { sizeLevel = 0; scroll.contentY = 0 }
        else descendantOpen = false;
    }
    onVisibleChanged: if (!visible) descendantOpen = false

    // Return true if a deeper menu was closed. The caller handles this
    // instance's close; no descendant can close or resize an ancestor's owner.
    function closeDescendant() {
        if (!descendantOpen) return closePrismHelp();
        if (nestedLoader.item && nestedLoader.item.closeDescendant()) return true;
        descendantOpen = false;
        return true;
    }

    // One scrolling viewport per open chain. Each subsequent Loader is
    // visually mounted in its contentItem, but retains its immediate owner.
    property Item descendantLayer: Item {
        parent: root
        x: 0
        y: root.headerClearance
        width: root.width
        height: Math.max(0, root.height - y)
        visible: root.descendantOpen && !root.stackHost
        z: 500
        Flickable {
            id: stackViewport
            objectName: "tesseractRecursiveViewport"
            anchors.fill: parent
            // Reserve the rail on the left so descendants can reach the
            // parent's actual right edge, even when overflow is present.
            anchors.leftMargin: 18
            clip: true
            contentWidth: width
            contentHeight: Math.max(height, root.descendantExtent)
            boundsBehavior: Flickable.StopAtBounds
            flickableDirection: Flickable.VerticalFlick
            onContentHeightChanged: {
                // Reveal newly opened depth; earlier headers remain reachable
                // using the persistent rail. Clamp on closure or resize.
                contentY = Math.max(0, contentHeight - height);
            }
            onHeightChanged: contentY = Math.max(0, Math.min(contentY, contentHeight - height))
        }
        NeonScrollBar {
            flickable: stackViewport
            geometryMode: "box"
            geometryHost: root.descendantLayer
            placement: "left"
            visible: stackViewport.contentHeight > stackViewport.height
            autoHide: false
            railColor: Colors.cyan
            handleColor: Colors.magenta
            wheelEnabled: false
        }
        Loader {
            id: nestedLoader
            parent: root.stackHost ? root.stackHost : stackViewport.contentItem
            z: root.stackDepth + 1
            active: root.visible && root.descendantOpen
            source: active ? Qt.resolvedUrl("TesseractMenu.qml") : ""
            onLoaded: {
                const child = item;
                child.widgetName = "TESSERACT";
                child.resizeParent = Qt.binding(() => root.resizeParent);
                child.sizeOptions = Qt.binding(() => root.surfaceSizes);
                child.currentSize = Qt.binding(() => root.surfaceSizes[root.sizeLevel].id);
                child.stackHost = Qt.binding(() => root.stackHost ? root.stackHost : stackViewport.contentItem);
                child.stackDepth = root.stackDepth + 1;
                child.stackHeight = Qt.binding(() => root.stackHost ? root.stackHeight : stackViewport.height);
                child.hostLeft = Qt.binding(() => root.stackHost ? root.x : 0);
                child.hostWidth = Qt.binding(() => root.stackHost ? root.width : stackViewport.width);
                child.launchCenterX = Qt.binding(() => root.managementButtonCenterX
                    - (root.stackHost ? 0 : stackViewport.x));
                child.hostHeight = Qt.binding(() => Math.max(child.headerClearance + 64, child.stackHeight));
                child.compactTop = Qt.binding(() => root.stackHost ? root.y + root.headerClearance : 0);
                child.expandedTop = Qt.binding(() => child.compactTop);
                child.trayBackOwnsClose = Qt.binding(() => root.trayBackOwnsClose);
                child.trayPhysicalManagement = Qt.binding(() => root.trayPhysicalManagement);
                child.trayHelpViewport = Qt.binding(() => root.trayHelpViewport);
                child.contextActive = Qt.binding(() => root.visible);
                child.open = true;
            }
            onStatusChanged: if (status === Loader.Error) root.descendantOpen = false
        }
        Connections {
            target: nestedLoader.item
            function onCloseRequested() { root.descendantOpen = false }
            function onSizeRequested(level) {
                // This child was opened by this popup. Never forward outward.
                if (!root.resizeParent || !root.descendantOpen) return;
                root.setLocalSize(root.surfaceSizes.findIndex(option => option.id === level));
            }
        }
    }

    Item {
        id: viewportHost
        width: parent.width
        height: Math.max(0, root.height - 2 * root.inset - root.headerHeight - root.bodyGap)
        Flickable {
            id: scroll
            anchors.fill: parent
            anchors.rightMargin: contentHeight > height ? 18 : 0
            contentWidth: width
            contentHeight: controls.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            flickableDirection: Flickable.VerticalFlick
            interactive: contentHeight > height
            onHeightChanged: contentY = Math.max(0, Math.min(contentY, contentHeight - height))
            onContentHeightChanged: contentY = Math.max(0, Math.min(contentY, contentHeight - height))
            Column {
                id: controls
                width: scroll.width
                spacing: root.gap
                SoulPopupText {
                    width: parent.width
                    text: root.resizeParent ? "PARENT DIMENSIONS" : "DIMENSIONS"
                    color: Colors.yellow
                    font.pixelSize: 12
                }
                SoulPopupText {
                    width: parent.width
                    text: root.incrementalDimensions
                        ? (root.incrementalReady ? root.ownerResizeProgress + "%" : "UNAVAILABLE")
                        : (root.dimensionIndex >= 0 ? root.dimensionOptions[root.dimensionIndex].label : "UNAVAILABLE")
                    color: Colors.magenta
                    horizontalAlignment: Text.AlignHCenter
                }
                Item {
                    width: parent.width
                    height: 32
                    SelectorSlider {
                        id: sizeSlider
                        objectName: "tesseractSizeSlider"
                        anchors.centerIn: parent
                        width: parent.height
                        height: parent.width
                        rotation: 90
                        horizontalStepPresentation: true
                        selectorProfile: "step"
                        minimumValue: 0
                        maximumValue: root.dimensionSliderMaximum
                        valueStep: 1
                        currentValue: root.dimensionSliderValue
                        enabledSlider: validStepDomain && root.dimensionEnabled
                        responsiveHardware: true
                        energizedValueFill: true
                        frameColor: Colors.white
                        frameGlowColor: Colors.magenta
                        accentColor: Colors.magenta
                        valueFillColor: Colors.magenta
                        handleGlowColor: Colors.magenta
                        focusBorderColor: Colors.magenta
                        onValueRequested: function(value) {
                            const index = Math.round(value);
                            if (root.incrementalDimensions) root.requestDimensionProgress(index);
                            else root.requestDimensionIndex(index);
                        }
                    }
                }
                Item {
                    width: parent.width
                    height: visible ? 23 : 0
                    visible: root.incrementalDimensions && root.ownerResizeStops.length > 0
                    Repeater {
                        model: parent.visible ? 21 : 0
                        Rectangle {
                            required property int index
                            width: 1
                            height: 3
                            x: Math.round(index * (parent.width - width) / 20)
                            color: Colors.white
                            opacity: 0.4
                        }
                    }
                    Repeater {
                        model: root.ownerResizeStops
                        Item {
                            required property var modelData
                            width: parent.width / 4
                            height: parent.height
                            x: Math.max(0, Math.min(parent.width - width,
                                Math.round(modelData.tick * parent.width / 100 - width / 2)))
                            Rectangle {
                                width: 2
                                height: 6
                                x: Math.max(0, Math.min(parent.width - width,
                                    Math.round(modelData.tick * parent.parent.width / 100 - parent.x)))
                                color: Colors.magenta
                            }
                            SoulPopupText {
                                anchors.top: parent.top
                                anchors.topMargin: 7
                                width: parent.width
                                text: modelData.label
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideRight
                                font.pixelSize: 9
                                color: root.ownerResizeProgress === modelData.tick ? Colors.magenta : Colors.white
                            }
                        }
                    }
                }
                Row {
                    width: parent.width
                    visible: !root.incrementalDimensions
                    Repeater {
                        model: root.dimensionOptions
                        delegate: SoulPopupText {
                            required property var modelData
                            width: controls.width / Math.max(1, root.dimensionOptions.length)
                            text: String(modelData.label)
                            color: root.dimensionIndex >= 0 && root.dimensionOptions[root.dimensionIndex].id === modelData.id ? Colors.magenta : Colors.white
                            horizontalAlignment: Text.AlignHCenter
                            font.pixelSize: 10
                            elide: Text.ElideRight
                        }
                    }
                }
                Row {
                    id: sizeHelpActions
                    objectName: "tesseractSizeHelpActions"
                    visible: !root.trayPhysicalManagement || root.lockSupported || root.persistenceSupported || root.showUnsupportedOwnerControls
                    width: parent.width
                    spacing: 6
                    LockButton {
                        id: dimensionLock
                        objectName: "tesseractDimensionLock"
                        visible: root.lockSupported || root.showUnsupportedOwnerControls
                        width: 28
                        height: 28
                        locked: root.dimensionLocked
                        lockAccent: Colors.yellow
                        lockedAccent: Colors.yellow
                        available: root.ownerControlsActive && root.lockSupported
                        keyboardSelected: root.traySelectedAction?.kind === "dimension-lock"
                        Accessible.name: locked ? "Unlock dimensions" : "Lock dimensions"
                        Accessible.description: locked ? "Manual size changes locked" : "Manual size changes unlocked"
                        onLockRequested: requested => root.locksRequested(root.positionLocked, requested)
                    }
                    SoulButton {
                        id: help
                        objectName: "tesseractSizeHelp"
                        visible: !root.trayPhysicalManagement
                        keyboardSelected: root.traySelectedAction?.kind === "size-help"
                        contextId: root.widgetName + "/dimensions"
                        Accessible.description: "Explain Tesseract size and menu controls"
                    }
                    SaveButton {
                        id: geometrySave
                        objectName: "tesseractGeometrySave"
                        visible: root.persistenceSupported || root.showUnsupportedOwnerControls
                        width: 36
                        height: 28
                        actionCaption: root.persistenceDeferred ? "Replace saved output geometry" : "Save geometry"
                        accentColor: root.persistenceDeferred ? Colors.yellow : Colors.blue
                        idleBorderColor: accentColor
                        available: root.persistenceSupported && root.persistenceAvailable && root.ownerControlsActive
                        keyboardSelected: root.traySelectedAction?.kind === "save-geometry"
                        onSaveRequested: root.geometrySaveRequested(root.persistenceDeferred)
                    }
                    SoulPopupText {
                        visible: help.visible
                        width: Math.max(0, parent.width - help.width - parent.spacing
                                    - (dimensionLock.visible ? dimensionLock.width + parent.spacing : 0)
                                    - (geometrySave.visible ? geometrySave.width + parent.spacing : 0))
                        height: help.height
                        text: "SIZE // HELP"
                        verticalAlignment: Text.AlignVCenter
                        color: Colors.cyan
                        elide: Text.ElideRight
                    }
                }
                SoulPopupText {
                    visible: !root.trayPhysicalManagement && help.informationOpen
                    width: parent.width
                    text: root.dimensionHelpText
                    color: Colors.white
                    wrapMode: Text.Wrap
                    font.pixelSize: 11
                }
                Rectangle {
                    width: parent.width
                    height: 1
                    color: Colors.magenta
                }
                SoulPopupText {
                    visible: root.observationSupported || root.showUnsupportedOwnerControls
                    width: parent.width
                    text: "SWAYPX // OUTPUT SAMPLE"
                    color: Colors.cyan
                    font.pixelSize: 12
                }
                SoulPopupText {
                    visible: root.observationSupported || root.showUnsupportedOwnerControls
                    width: parent.width
                    text: root.observationSupported ? (root.observationReadout || "No sample yet.")
                                                    : "Output sampling is not connected for this widget."
                    color: Colors.white
                    wrapMode: Text.Wrap
                }
                LoadingActionButton {
                    id: outputSample
                    objectName: "tesseractOutputSample"
                    visible: root.observationSupported || root.showUnsupportedOwnerControls
                    width: parent.width
                    height: 30
                    label: root.observationBusy ? "READING" : "REFRESH OUTPUT SAMPLE"
                    loadingPhase: root.observationBusy ? "running"
                        : root.observationPhase === "sampled" ? "success"
                        : root.observationPhase === "unavailable" ? "failure" : "idle"
                    // Work has no measured progress; keep its tail hollow.
                    // Busy disables input while the active readout stays legible.
                    unavailableOpacity: root.observationBusy ? 1 : 0.34
                    accentColor: Colors.cyan
                    available: root.observationSupported && root.ownerControlsActive && !root.observationBusy
                    keyboardSelected: root.traySelectedAction?.kind === "output-sample"
                    acceptedButtons: Qt.LeftButton
                    keyboardActivationSignal: "leftClicked"
                    onLeftClicked: root.observationRequested()
                }
                Row {
                    objectName: "tesseractPositionHeading"
                    width: parent.width
                    spacing: 6
                    LockButton {
                        id: positionLock
                        objectName: "tesseractPositionLock"
                        visible: root.lockSupported || root.showUnsupportedOwnerControls
                        width: 28
                        height: 28
                        locked: root.positionLocked
                        lockAccent: Colors.magenta
                        lockedAccent: Colors.magenta
                        available: root.ownerControlsActive && root.lockSupported
                        keyboardSelected: root.traySelectedAction?.kind === "position-lock"
                        Accessible.name: locked ? "Unlock position" : "Lock position"
                        Accessible.description: locked ? "Manual movement locked" : "Manual movement unlocked"
                        onLockRequested: requested => root.locksRequested(requested, root.dimensionLocked)
                    }
                    SoulPopupText {
                        width: Math.max(0, parent.width - (positionLock.visible ? positionLock.width + parent.spacing : 0))
                        height: positionLock.visible ? positionLock.height : implicitHeight
                        text: "POSITION"
                        verticalAlignment: Text.AlignVCenter
                        color: Colors.magenta
                        font.pixelSize: 12
                    }
                }
                SoulPopupText {
                    width: parent.width
                    visible: !root.positionSupported && !root.showUnsupportedOwnerControls
                    text: "Movement controls are not connected for this widget yet."
                    color: Colors.white
                    wrapMode: Text.Wrap
                }
                SoulPopupText {
                    visible: root.positionSupported || root.showUnsupportedOwnerControls
                    width: parent.width
                    text: root.positionSupported ? root.positionReadout
                                                 : "Movement controls are not connected for this widget."
                    color: Colors.cyan
                    wrapMode: Text.Wrap
                }
                TesseractPositionField {
                    id:positionField
                    visible: root.positionSupported || root.showUnsupportedOwnerControls
                    width: parent.width
                    snapshot:root.positionSnapshot
                    available:root.positionSupported&&root.positionAvailable&&root.ownerControlsActive&&!root.positionLocked
                    onMoveRequested:(original,x,y)=>root.positionMoveRequested(original,x,y)
                }
                SoulPopupText {
                    visible:positionField.visible&&positionField.admitted&&!!positionField.displayPosition
                    width:parent.width;font.pixelSize:10;color:Colors.cyan;wrapMode:Text.Wrap
                    text:positionField.admitted&&positionField.displayPosition
                        ? positionField.snapshot.output+" // X "+Math.round(positionField.displayPosition.x)
                          +" / Y "+Math.round(positionField.displayPosition.y)
                          +(positionField.dragging?" // RELEASE TO MOVE":"") : ""
                }
                ResetButton {
                    visible: root.positionSupported || root.showUnsupportedOwnerControls
                    width: parent.width
                    height: 30
                    label: "RESET TO DOCK"
                    accentColor: Colors.yellow
                    available: root.positionCustom && root.contextActive && root.open && !root.descendantOpen && !root.positionLocked && root.ownerGeometryReady && root.positionSupported
                    acceptedButtons: Qt.LeftButton
                    keyboardActivationSignal: "leftClicked"
                    onLeftClicked: root.positionResetRequested()
                }
                SoulPopupText {
                    visible: root.lifecycleSupported || root.showUnsupportedOwnerControls
                    width: parent.width
                    text: "LIFECYCLE"
                    color: Colors.magenta
                    font.pixelSize: 12
                }
                ActionButton {
                    visible: root.lifecycleSupported || root.showUnsupportedOwnerControls
                    width: parent.width
                    height: 30
                    label: !root.lifecycleSupported ? "KEEP OPEN" : root.keepOpen ? "KEEP OPEN // ON" : "KEEP OPEN // OFF"
                    accentColor: Colors.magenta
                    selected: root.keepOpen
                    available: root.ownerControlsActive && root.lifecycleSupported
                    acceptedButtons: Qt.LeftButton
                    keyboardActivationSignal: "leftClicked"
                    onLeftClicked: root.lifecycleRequested(!root.keepOpen, root.startupReopen)
                }
                ActionButton {
                    visible: root.lifecycleSupported || root.showUnsupportedOwnerControls
                    width: parent.width
                    height: 30
                    label: !root.lifecycleSupported ? "STARTUP RESPAWN" : root.startupReopen ? "STARTUP RESPAWN // ON" : "STARTUP RESPAWN // OFF"
                    accentColor: Colors.cyan
                    selected: root.startupReopen
                    available: root.ownerControlsActive && root.lifecycleSupported
                    acceptedButtons: Qt.LeftButton
                    keyboardActivationSignal: "leftClicked"
                    onLeftClicked: root.lifecycleRequested(root.keepOpen, !root.startupReopen)
                }
                SoulPopupText {
                    visible: root.lifecycleSupported || root.showUnsupportedOwnerControls
                    width: parent.width
                    text: root.lifecycleSupported
                        ? "Keep open blocks dock-toggle and Escape closure; Close still works. Save geometry to retain preferences. Startup respawn opens once after recovery on a matching output."
                        : "Keep open and startup respawn are not connected for this widget."
                    color: Colors.white
                    wrapMode: Text.Wrap
                }
                SoulPopupText {
                    visible: root.persistenceSupported || root.showUnsupportedOwnerControls
                    width: parent.width
                    text: "PERSISTENCE"
                    color: Colors.magenta
                    font.pixelSize: 12
                }
                SoulPopupText {
                    visible: root.persistenceSupported || root.showUnsupportedOwnerControls
                    width: parent.width
                    text: root.persistenceSupported ? (root.persistenceDeferred ? "REPLACE SAVED OUTPUT // " : "") + root.persistenceReadout
                                                    : "Saving geometry is not connected for this widget."
                    color: Colors.cyan
                    wrapMode: Text.Wrap
                }
                SoulPopupText {
                    width: parent.width
                    visible: !root.lifecycleSupported && !root.showUnsupportedOwnerControls
                    text: root.lockSupported ? "Respawn controls are not connected for this widget yet."
                        : "Lock and respawn controls are not connected for this widget yet."
                    color: Colors.white
                    wrapMode: Text.Wrap
                }
            }
        }
        NeonScrollBar {
            flickable: scroll
            geometryMode: "box"
            geometryHost: viewportHost
            visible: scrollable
            railColor: Colors.cyan
            handleColor: Colors.magenta
            wheelEnabled: false
        }
    }
}
