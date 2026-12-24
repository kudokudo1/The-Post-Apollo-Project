import QtQuick
import Quickshell
import Quickshell.Wayland
import "TasksChassisPolicy.js" as TasksChassisPolicy
import "WidgetPositionPolicy.js" as WidgetPositionPolicy
import "../services/prism/PrismIndex.js" as PrismIndex
import "../services/knowledge/SourceReference.js" as Reference
import "../services/knowledge" as Knowledge
import "../components"
import "../services/tesseract/SpatialRequestPolicy.js" as SpatialPolicy
import "../services/tesseract/ResizeCurve.js" as ResizeCurve

// PROJECTOR // Global manager surface; Prism references remain one managed domain within it.
// Geometry follows TASKS' three portrait levels. Its height cannot exceed
// the exact full-height reserve currently owned by Trash.
PanelWindow {
    id: root
    objectName: "projectorWindow"
    property bool menuOpen: false
    property var spatialRouter: null
    property var widgetRegistry: null
    // Standalone previews use the same local adapter. A mounted router's
    // refusal never falls through to a second executor.
    function submitSpatial(operation, args) {
        const result = spatialRouter
            ? spatialRouter.request("projector", operation, args)
            : SpatialPolicy.dispatch(SpatialPolicy.localBackend(root, null), "projector", operation, args);
        return result.accepted === true;
    }
    property string chassisLevel: "compact"
    // Extra ticks intentionally stay out of the shared, rollback-compatible
    // geometry v2 format. Only exact legacy levels can be saved as before.
    property int customSizeTick: -1
    readonly property int sizeTick: customSizeTick >= 0 ? customSizeTick
        : chassisLevel === "large" ? 100 : chassisLevel === "expanded" ? 33 : 0
    // The owning shell binds this to the new Projector dock border color.
    property color projectorBorderColor: Colors.white
    property bool indexOpen: false
    readonly property bool tesseractOpen: prismFrame.managedManagementOpen
    property string helpPage: "overview"
    property string prismHelpPage: "syntagma"
    property string soulSubPage: "creator"
    readonly property var helpModes: [
        { id: "overview", label: "OVERVIEW" },
        { id: "hologram", label: "HOLOGRAM" },
        { id: "light", label: "LIGHT" },
        { id: "prism", label: "PRISM" },
        { id: "soul", label: "SOUL" }
    ]
    function openKnowledgeReference(value) {
        const ref=Reference.decode(value);
        if(!ref || Knowledge.KnowledgeExecution.busy || prismHelpContent.knowledgeBusy) return false;
        startupVisibilityTouched=true;
        const rules=ref.id.startsWith("Meta-Apollo-Logos-Syntagma/");
        indexOpen=false;
        helpPage=rules?"prism":"soul";
        if(rules) prismHelpPage="syntagma";
        else soulSubPage="creator";
        menuOpen=true;
        return prismHelpContent.openKnowledgeReference(value,rules);
    }
    function selectHelpPage(page) {
        if (page !== "overview" && page !== "hologram" && page !== "light" && page !== "prism" && page !== "soul") return;
        helpPage = page;
        indexOpen = false;
    }
    function selectPrismHelpPage(page) {
        if (page !== "syntagma" && page !== "atlas") return;
        prismHelpPage = page;
        indexOpen = false;
    }
    // Source-backed registered placements. Not a service scan or heartbeat.
    readonly property var registeredLocations: PrismIndex.registered()
    onMenuOpenChanged: if (!menuOpen) {
        indexOpen = false;
        // The shared chrome revokes its local menu state when hidden.
    }
    // The shell binds this to trashWindow.fullHeightReserve. This fallback
    // keeps standalone previews safe before the parent supplies a Trash owner.
    property int fullHeightReserve: 165
    property real dockCenterX: 108
    property real chassisTopY: 80
    // Trash panel's bottom is 90 + 10 - 15 = 85px above the screen.
    // Anchor Prism to that same baseline, growing upward at every size.
    readonly property int frameBottomClearance: Math.max(0, fullHeightReserve - chassisTopY)

    readonly property int glowGutter: 12
    readonly property int frameTopInset: 9
    readonly property int bottomScreenGap: 12
    readonly property int usableScreenHeight:
        root.screen ? root.screen.height : 1440
    readonly property int maximumFrameHeight:
        Math.max(1, usableScreenHeight - fullHeightReserve)
    readonly property var tasksChassisFrame: TasksChassisPolicy.frame(
        chassisLevel,
        root.screen ? root.screen.width : 456,
        usableScreenHeight, glowGutter, frameTopInset, bottomScreenGap)
    function legacySize(level) {
        const frame = TasksChassisPolicy.frame(level, root.screen ? root.screen.width : 456,
            usableScreenHeight, glowGutter, frameTopInset, bottomScreenGap);
        const height = Math.min(frame.height, maximumFrameHeight);
        return { width: Math.max(1, Math.min(frame.width, Math.floor(height * 0.58))), height: height };
    }
    readonly property var sizeStops: {
        const compact = legacySize("compact"), expanded = legacySize("expanded"), large = legacySize("large");
        return [
            { tick: 0, label: "COMPACT", width: compact.width, height: compact.height },
            { tick: 33, label: "EXPANDED", width: expanded.width, height: expanded.height },
            { tick: 67, label: "TALL", width: Math.round((expanded.width + large.width) / 2),
                height: Math.round((expanded.height + large.height) / 2) },
            { tick: 100, label: "LARGE", width: large.width, height: large.height }
        ];
    }
    readonly property var customFrame: customSizeTick >= 0 ? ResizeCurve.sample(customSizeTick, sizeStops) : null
    readonly property int frameHeight:
        customFrame ? customFrame.height : Math.min(tasksChassisFrame.height, maximumFrameHeight)
    // TASKS portrait rule: narrow as the usable height becomes shorter.
    readonly property int frameWidth:
        Math.max(1, Math.min(customFrame ? customFrame.width : tasksChassisFrame.width,
                             Math.floor(frameHeight * 0.58)))

    // Session-local requested placement, scoped to the current output.
    // Keep the existing saved Prism-era window placement during the Projector transition.
    property var requestedPosition: null
    property bool positionLocked: false
    property bool dimensionLocked: false
    property var geometryStore: null
    property var outputObserver: null
    readonly property var observedOutput: outputObserver && root.screen
        ? outputObserver.outputFor(root.screen.name) : null
    readonly property string observationReadout: !outputObserver ? "OBSERVER UNAVAILABLE"
        : outputObserver.status === "reading" ? "READING SWAY IPC"
        : outputObserver.status === "unavailable" ? "UNAVAILABLE // " + outputObserver.reason
        : outputObserver.status !== "sampled" ? "NOT SAMPLED"
        : !observedOutput ? "CURRENT OUTPUT NOT FOUND IN SAMPLE"
        : observedOutput.name + " // " + observedOutput.rect.width + " × " + observedOutput.rect.height
          + " // SCALE " + observedOutput.scale + " // " + observedOutput.transform
          + "\n" + (observedOutput.layerInventoryAvailable
              ? observedOutput.layers.length + " LAYER ENTRIES" : "LAYER INVENTORY UNAVAILABLE")
          + " // SAMPLED " + new Date(outputObserver.sampledAt).toLocaleTimeString()
          + "\nREAD-ONLY SAMPLE // NOT PLACEMENT PROOF"
    property bool geometryRecovered: false
    property bool keepOpen: false
    property bool startupReopen: false
    property bool startupVisibilityTouched: false
    readonly property bool geometryReady: !geometryStore || geometryRecovered
    readonly property string geometryStorageState: geometryStore ? geometryStore.storageState : "unavailable"
    readonly property var savedGeometry: geometryStore && root.screen
        ? geometryStore.recordForOutput("prism", root.screen.name) : null
    readonly property bool geometryDeferred: !!savedGeometry && savedGeometry.positionDeferred
    readonly property bool geometryMatchesSaved: !!savedGeometry && !geometryDeferred && customSizeTick < 0
        && savedGeometry.level === chassisLevel
        && savedGeometry.positionLocked === positionLocked
        && savedGeometry.dimensionLocked === dimensionLocked
        && savedGeometry.keepOpen === keepOpen
        && savedGeometry.startupReopen === startupReopen
        && samePosition(savedGeometry.position, requestedPosition)
    readonly property bool geometrySaveAvailable: geometryReady && !!root.screen && customSizeTick < 0
        && (geometryStorageState === "ready" || geometryStorageState === "empty")
        && (!requestedPosition || requestedPosition.output === root.screen.name)
        && !geometryMatchesSaved
    readonly property string geometryStorageReadout: !geometryReady ? "READING SAVED GEOMETRY"
        : geometryStorageState === "saving" ? "SAVING"
        : geometryStorageState === "error" || geometryStorageState === "unsupported"
            ? "STORAGE " + geometryStorageState.toUpperCase() + " // " + geometryStore.errorCode
        : geometryStorageState === "unavailable" ? "STORAGE UNAVAILABLE"
        : customSizeTick >= 0 ? "CUSTOM SIZE IS SESSION ONLY // CHOOSE COMPACT, EXPANDED OR LARGE TO SAVE"
        : geometryDeferred ? "OTHER OUTPUT SAVED // EXPLICIT REPLACEMENT REQUIRED"
        : geometryMatchesSaved ? "SAVED" : "SESSION ONLY // NOT SAVED"

    function samePosition(a, b) {
        if (!a || !b) return !a && !b;
        return a.output === b.output && a.x === b.x && a.y === b.y;
    }
    // One startup recovery, before any manual geometry changes. The file
    // can request one startup open only with explicit saved opt-in.
    function recoverGeometry() {
        if (geometryRecovered || !geometryStore) return false;
        if (geometryStorageState === "loading" || geometryStorageState === "saving") return false;
        if (geometryStorageState === "ready" && !root.screen) return false;
        if (geometryStorageState === "ready" && savedGeometry) {
            chassisLevel = savedGeometry.level;
            requestedPosition = savedGeometry.position;
            positionLocked = savedGeometry.positionLocked;
            dimensionLocked = savedGeometry.dimensionLocked;
            keepOpen = savedGeometry.keepOpen === true;
            startupReopen = savedGeometry.startupReopen === true;
            if (startupReopen && !savedGeometry.positionDeferred && !startupVisibilityTouched)
                menuOpen = true;
        }
        geometryRecovered = true;
        return true;
    }
    function saveGeometry(replaceOtherOutput) {
        if (!menuOpen || !tesseractOpen || !geometryStore || !geometrySaveAvailable
                || typeof replaceOtherOutput !== "boolean"
                || replaceOtherOutput !== geometryDeferred) return false;
        return geometryStore.save("prism", {
            level: chassisLevel, position: requestedPosition,
            positionLocked: positionLocked, dimensionLocked: dimensionLocked,
            keepOpen: keepOpen, startupReopen: startupReopen
        });
    }
    onGeometryStoreChanged: Qt.callLater(root.recoverGeometry)
    onScreenChanged: Qt.callLater(root.recoverGeometry)
    Component.onCompleted: Qt.callLater(root.recoverGeometry)
    Connections {
        target: root.geometryStore
        function onStorageStateChanged() { Qt.callLater(root.recoverGeometry); }
    }
    readonly property int defaultBottomMargin: Math.max(0, frameBottomClearance - bottomScreenGap)
    readonly property int defaultLeftMargin: TasksChassisPolicy.leftMargin(
        dockCenterX, root.screen ? root.screen.width : implicitWidth, implicitWidth)
    readonly property var positionOutput: root.screen
        ? ({ x: 0, y: 0, width: root.screen.width, height: root.screen.height }) : null
    readonly property int positionTopReserve: Math.max(0, chassisTopY - frameTopInset)
    readonly property var positionArea: positionOutput
        ? ({ x: 0, y: positionTopReserve, width: positionOutput.width,
             height: positionOutput.height - positionTopReserve - defaultBottomMargin }) : null
    readonly property var positionFootprint: ({ width: implicitWidth, height: implicitHeight })
    readonly property var resolvedPosition: requestedPosition && root.screen
        && requestedPosition.output === root.screen.name
        ? WidgetPositionPolicy.leftBottomMargins(positionOutput, positionArea,
                                                  positionFootprint, requestedPosition) : null
    readonly property bool manualPositionActive: !!resolvedPosition && resolvedPosition.ok
    readonly property int positionLeft: manualPositionActive ? resolvedPosition.left : defaultLeftMargin
    readonly property int positionBottom: manualPositionActive ? resolvedPosition.bottom : defaultBottomMargin

    function requestPosition(x, y) {
        if (!menuOpen || !geometryReady || positionLocked || !root.screen || !isFinite(x) || !isFinite(y)
                || typeof x !== "number" || typeof y !== "number") return false;
        var requested = { x: Math.round(x), y: Math.round(y), output: root.screen.name };
        var result = WidgetPositionPolicy.leftBottomMargins(positionOutput, positionArea,
                                                             positionFootprint, requested);
        if (!result.ok) return false;
        requestedPosition = requested;
        return true;
    }
    function resetPosition() {
        if (!menuOpen || !geometryReady || positionLocked) return false;
        requestedPosition = null;
        return true;
    }
    // A position lock captures the current effective top-left placement.
    // Keep that intent on unlock; RESET TO DOCK remains explicit.
    // Output changes and safe bounds may still force effective geometry.
    function setGeometryLocks(lockPosition, lockDimensions) {
        if (!menuOpen || !tesseractOpen || !geometryReady || typeof lockPosition !== "boolean"
                || typeof lockDimensions !== "boolean") return false;
        if (lockPosition && !positionLocked) {
            if (!root.screen || !requestPosition(positionLeft,
                    usableScreenHeight - positionBottom - implicitHeight)) return false;
        }
        positionLocked = lockPosition;
        dimensionLocked = lockDimensions;
        return true;
    }

    readonly property bool positionPresetAvailable: !!positionOutput
        && WidgetPositionPolicy.preset(positionArea, positionFootprint, 0, 0).ok
    function requestPositionPreset(horizontal, vertical) {
        if (!menuOpen || !tesseractOpen || !geometryReady || positionLocked || !positionPresetAvailable) return false;
        var target = WidgetPositionPolicy.preset(positionArea, positionFootprint, horizontal, vertical);
        return target.ok && requestPosition(target.x, target.y);
    }

    // Freeze geometry for a release-only drag. Moving the actual Wayland
    // surface while sampling local mouse coordinates would feed motion back.
    function positionDragSnapshot() {
        if (!menuOpen || tesseractOpen || !geometryReady || positionLocked || !root.screen) return null;
        return { output: root.screen.name, screenWidth: root.screen.width,
            screenHeight: root.screen.height, width: implicitWidth, height: implicitHeight,
            left: positionLeft, bottom: positionBottom };
    }
    function positionDragStillCurrent(start) {
        var now = positionDragSnapshot();
        return !!start && !!now && start.output === now.output
            && start.screenWidth === now.screenWidth && start.screenHeight === now.screenHeight
            && start.width === now.width && start.height === now.height
            && start.left === now.left && start.bottom === now.bottom;
    }

    function setLifecyclePreferences(keep, reopen) {
        if (!menuOpen || !tesseractOpen || !geometryReady
                || typeof keep !== "boolean" || typeof reopen !== "boolean") return false;
        keepOpen = keep;
        startupReopen = reopen;
        return true;
    }
    function toggle() {
        startupVisibilityTouched = true;
        if (menuOpen && keepOpen) return false;
        menuOpen = !menuOpen;
        return true;
    }
    function requestClose(explicitClose) {
        startupVisibilityTouched = true;
        if (keepOpen && explicitClose !== true) return false;
        menuOpen = false;
        return true;
    }
    function requestChassisLevel(level) {
        if (!menuOpen || !geometryReady || dimensionLocked) return false;
        if (TasksChassisPolicy.levels.indexOf(level) >= 0) {
            chassisLevel = level;
            customSizeTick = -1;
            return true;
        }
        return false;
    }
    function requestSizeTick(tick) {
        if (!menuOpen || !geometryReady || dimensionLocked || !ResizeCurve.validTick(tick)
                || tick === sizeTick)
            return false;
        if (tick === 0 || tick === 33 || tick === 100)
            return requestChassisLevel(tick === 0 ? "compact" : tick === 33 ? "expanded" : "large");
        customSizeTick = tick;
        return true;
    }
    function expandChassis() {
        return submitSpatial("size", {level: TasksChassisPolicy.step(chassisLevel, 1)});
    }
    function collapseChassis() {
        return submitSpatial("size", {level: TasksChassisPolicy.step(chassisLevel, -1)});
    }

    implicitWidth: frameWidth + glowGutter * 2
    implicitHeight: frameHeight + frameTopInset + bottomScreenGap

    anchors {
        top: false
        bottom: true
        left: true
        right: false
    }
    margins {
        bottom: root.positionBottom
        left: root.positionLeft
    }
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus:
        menuOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    focusable: menuOpen
    color: "transparent"
    surfaceFormat.opaque: false
    visible: true

    // Keep one mapped PanelWindow while closed. The menu has NO pointer
    // region until explicitly opened, and closing doesn't destroy the frame.
    mask: Region {
        x: root.glowGutter
        y: root.frameTopInset
        width: root.menuOpen ? root.frameWidth : 0
        height: root.menuOpen ? root.frameHeight : 0
    }

    WindowPanelFrame {
        id: prismFrame
        objectName: "projectorWidgetFrame"
        x: root.glowGutter
        y: root.frameTopInset
        width: root.frameWidth
        height: root.frameHeight
        visible: root.menuOpen
        focus: root.menuOpen
        Keys.onEscapePressed: function(event) {
            if (!root.menuOpen) return;
            if (!prismFrame.dismissMenus() && !prismHelpContent.closeDescendant())
                root.requestClose(false);
            event.accepted = true;
        }

        fillColor: Colors.black
        fillOpacity: 0.95
        borderColor: root.projectorBorderColor
        borderWidth: 1
        borderVisible: false
        radius: 0
        glowVisible: false

        // SurfaceFrame's default border is above its content. Place one
        // fixed white edge INSIDE that content instead, beneath the spectrum.
        Rectangle {
            anchors.fill: parent
            color: "transparent"
            border.width: 1
            border.color: root.projectorBorderColor
            z: -1
        }
        PrismBorderGlow {
            anchors.fill: parent
            z: 3
        }

        managed: true
        widgetName: "PROJECTOR"
        managedSpecialistHeaderOrder: true
        managedHeaderGap: 4
        managedHeaderTop: 11
        managedDividerTopGap: 11
        managedBodyGap: 8
        managedPopupCompactTop: 62
        managedPopupExpandedTop: 6
        managedHeaderTitleReserve: 64
        managedHeaderTitle: projectorTitle
        managedHeaderExtras: root.helpPage === "prism" ? projectorIndexControl : null
        managedHeaderAccessory: root.helpPage === "prism" ? projectorSourceBadge : null
        managedHeaderAccessoryMinimum: 48
        managedHeaderAccessoryMaximum: 94
        managedDividerDecoration: projectorDividerArt
        managedHeadingColor: root.projectorBorderColor
        managedDividerColor: root.projectorBorderColor
        managedReloadColor: Colors.yellow
        managedReloadUnavailableOpacity: 0.80
        managedCloseAccessibleName: "Close Prism widget"
        managedReloadAccessibleName: "Reload Prism index not yet available"
        reloadSupported: true
        reloadAvailable: false
        soulExplanation: "Projector is the system-wide presentation workspace. Its global SOUL section retains the creator and visual references."
        prismExplanation: "The fixed white edge and rainbow glow identify Projector. Its global PRISM section remains the visual-language reference."
        currentSize: root.chassisLevel
        sizeOptions: [
            { id: "compact", label: "COMPACT" },
            { id: "expanded", label: "EXPANDED" },
            { id: "large", label: "LARGE" }
        ]
        geometryReady: root.geometryReady
        lockSupported: true
        positionLocked: root.positionLocked
        dimensionLocked: root.dimensionLocked
        positionSupported: true
        geometryOutputName: root.screen ? root.screen.name : ""
        geometryOutput: root.positionOutput
        geometryArea: root.positionArea
        geometryFootprint: root.positionFootprint
        positionCustom: root.requestedPosition !== null
        positionReadout: !root.positionPresetAvailable ? "POSITION UNAVAILABLE"
            : (root.manualPositionActive ? "CUSTOM" : "DOCK DEFAULT")
              + " // X " + root.positionLeft + " / Y "
              + (root.usableScreenHeight - root.positionBottom - root.implicitHeight)
        managedSemanticPresets: true
        lifecycleSupported: true
        keepOpen: root.keepOpen
        startupReopen: root.startupReopen
        persistenceSupported: true
        persistenceAvailable: root.geometrySaveAvailable
        persistenceDeferred: root.geometryDeferred
        persistenceReadout: root.geometryStorageReadout
        observationSupported: !!root.outputObserver
        observationBusy: root.outputObserver ? root.outputObserver.busy : false
        observationReadout: root.observationReadout
        onManagedCloseRequested: root.requestClose(true)
        tesseractResizeParent: true
        tesseractResizeProgress: root.sizeTick
        tesseractResizeStops: root.sizeStops
        onManagedResizeProgressRequested: tick => root.submitSpatial("size_tick", {tick: tick})
        onManagedSizeRequested: level => root.submitSpatial("size", {level: level})
        onManagedPresetRequested: (output, horizontal, vertical) => {
            if (prismFrame.managedManagementOwnerActive && root.screen && output === root.screen.name)
                root.submitSpatial("preset", {output: output, horizontal: horizontal, vertical: vertical});
        }
        onManagedPositionResetRequested: {
            if (prismFrame.managedManagementOwnerActive) root.submitSpatial("reset", {});
        }
        onManagedLifecycleRequested: (keep, reopen) => {
            if (prismFrame.managedManagementOwnerActive) root.setLifecyclePreferences(keep, reopen);
        }
        onManagedGeometrySaveRequested: replaceOtherOutput => {
            if (prismFrame.managedManagementOwnerActive) root.saveGeometry(replaceOtherOutput);
        }
        onManagedLocksRequested: (lockPosition, lockDimensions) => {
            if (prismFrame.managedManagementOwnerActive) root.setGeometryLocks(lockPosition, lockDimensions);
        }
        onManagedObservationRequested: {
            if (root.menuOpen && root.tesseractOpen && prismFrame.managedManagementOwnerActive
                    && !observationBusy && root.outputObserver)
                root.outputObserver.refresh();
        }

        Component {
            id: projectorTitle
            Item {
                PrismTextGlow { labelItem: prismTitleText }
                GohuText {
                    id: prismTitleText
                    anchors.fill: parent
                    text: width >= 210 ? "PROJECTOR // POST APOLLO" : "PROJECTOR"
                    font.pixelSize: 17
                    font.bold: true
                    verticalAlignment: Text.AlignVCenter
                    color: root.projectorBorderColor
                    elide: Text.ElideRight
                }
                MouseArea {
                    id: prismPositionDrag
                    objectName: "prismPositionDrag"
                    anchors.fill: prismTitleText
                    enabled: root.menuOpen && prismFrame.managedTitleInteractionAvailable
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: pressed && pressedButtons === Qt.LeftButton
                        ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                    property var start: null
                    property real pressX: 0
                    property real pressY: 0
                    onPressed: function(mouse) {
                        start = root.positionDragSnapshot();
                        pressX = mouse.x;
                        pressY = mouse.y;
                    }
                    onCanceled: start = null
                    onEnabledChanged: if (!enabled) start = null
                    onReleased: function(mouse) {
                        var captured = start;
                        start = null;
                        if (!root.positionDragStillCurrent(captured)) return;
                        var dx = mouse.x - pressX;
                        var dy = mouse.y - pressY;
                        var moved = Math.abs(dx) >= 6 || Math.abs(dy) >= 6;
                        if (mouse.button === Qt.RightButton && !moved) root.submitSpatial("reset", {});
                        else if (mouse.button === Qt.LeftButton && moved)
                            root.submitSpatial("move", {output: captured.output, x: captured.left + dx,
                                y: captured.screenHeight - captured.bottom - captured.height + dy});
                    }
                }
    
                }
        }
        Component {
            id: projectorSourceBadge
            Item {
                Rectangle {
                    id: prismSourceIndicator
                    objectName: "prismSourceIndicator"
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: 32
                    radius: 0
                    color: Colors.dark
                    border.width: 1
                    border.color: Colors.white
                    PrismBorderGlow { anchors.fill: parent }
                    PrismTextGlow { labelItem: prismSourceText; strength: 0.85 }
                    GohuText {
                        id: prismSourceText
                        anchors.fill: parent
                        anchors.leftMargin: 2
                        anchors.rightMargin: 2
                        text: root.helpPage !== "prism" ? "PROJECTOR // " + root.helpPage.toUpperCase()
                            : "COLOR // " + root.prismHelpPage.toUpperCase()
                        color: root.projectorBorderColor
                        font.pixelSize: 9
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideRight
                    }
                }
            }
        }
        Component {
            id: projectorIndexControl
                DiagnosticsDockButton {
                    id: prismIndexButton
                    objectName: "prismIndexButton"
                    diagnosticsOpen: root.indexOpen
                    Accessible.description: "Registered Prism locations index"
                    onToggleRequested: root.indexOpen = !root.indexOpen
                }
        }
        Component {
            id: projectorDividerArt
            PrismBorderGlow { anchors.fill: parent; divider: true }
        }

        // Mount the existing lexical body in the canonical managed host.
        // Preserve Projector's full-width layout; its own navigation and
        // readers already provide their respective horizontal insets.
        managedBodyItem: projectorBody
        Item {
            id: projectorBody
            objectName: "projectorManagedBody"
            parent: prismFrame.managedBodyHost
            visible: !!prismFrame.managedBodyHost
            x: parent ? -parent.x : 0
            y: 0
            width: parent ? prismFrame.contentItem.width : 0
            height: parent ? Math.max(0, prismFrame.contentItem.height - prismFrame.managedBodyTop) : 0
            z: 0
        // Ordinary main-mode buttons; no Prism overrides on controls.
        Row {
            id: prismMainModes
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            height: 38
            spacing: 6

            Repeater {
                model: root.helpModes
                ModeButton {
                    required property var modelData
                    width: Math.max(0, (prismMainModes.width - prismMainModes.spacing * (root.helpModes.length - 1))
                                           / root.helpModes.length)
                    height: prismMainModes.height
                    textOnly: true
                    labelText: modelData.label
                    labelFontSize: 12
                    bordered: false
                    selected: !root.indexOpen && root.helpPage === modelData.id
                    activeFocusOnTab: visible && enabled
                    keyboardActive: activeFocus
                    keyboardSelected: activeFocus
                    Accessible.name: modelData.label
                    Keys.onReturnPressed: root.selectHelpPage(modelData.id)
                    Keys.onSpacePressed: root.selectHelpPage(modelData.id)
                    onTriggered: root.selectHelpPage(modelData.id)
                }
            }
        }

        Rectangle {
            id: prismSoulModeDivider
            objectName: "prismSoulModeDivider"
            anchors.top: prismMainModes.bottom
            anchors.topMargin: 3
            anchors.left: parent.left
            anchors.right: parent.right
            height: 1
            visible: !root.indexOpen && root.helpPage === "soul"
            color: Colors.cyan
            PrismBorderGlow { anchors.fill: parent; divider: true }
        }

        // Keep both navigation rows outside the body so Qt anchors only to siblings.
        Row {
            id: prismSubModes
            anchors.top: prismSoulModeDivider.bottom
            anchors.topMargin: prismSoulModeDivider.anchors.topMargin
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            height: 28
            spacing: 5
            visible: root.helpPage === "prism"
            Repeater {
                model: [
                    { id: "syntagma", label: "SYNTAGMA" },
                    { id: "atlas", label: "ATLAS" }
                ]
                ModeButton {
                    required property var modelData
                    width: Math.max(0, (prismSubModes.width - prismSubModes.spacing) / 2)
                    height: prismSubModes.height
                    textOnly: true
                    labelText: modelData.label
                    labelFontSize: 10
                    bordered: false
                    selected: root.prismHelpPage === modelData.id
                    onTriggered: root.selectPrismHelpPage(modelData.id)
                }
            }
        }

        Row {
            id: soulSubModes
            anchors.top: prismSoulModeDivider.bottom
            anchors.topMargin: 3
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            height: 28
            spacing: 5
            visible: root.helpPage === "soul"
            Repeater {
                model: [{id: "creator", label: "CREATOR SOUL"}, {id: "user", label: "USER SOUL"}]
                ModeButton {
                    required property var modelData
                    width: Math.max(0, (soulSubModes.width - soulSubModes.spacing) / 2)
                    height: soulSubModes.height
                    textOnly: true
                    labelText: modelData.label
                    labelFontSize: 10
                    bordered: false
                    selected: root.soulSubPage === modelData.id
                    onTriggered: root.soulSubPage = modelData.id
                }
            }
        }

        Item {
            id: prismBody
            anchors.top: root.helpPage === "prism" ? prismSubModes.bottom
                         : root.helpPage === "soul" ? soulSubModes.bottom : prismMainModes.bottom
            anchors.topMargin: 8
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom

            // The default overview (and closed Projector) does not need
            // two document readers, Creator Soul, or the Atlas delegates.
            // Load the external QML only on their first actual presentation.
            // Keep that same reader alive afterwards: reader custody,
            // pending exact reference and reading memory must survive hiding.
            Loader {
                id: prismHelpContent
                objectName: "projectorKnowledgeContentLoader"
                anchors.fill: parent
                readonly property bool wanted: root.menuOpen
                    && (root.helpPage === "prism" || (root.helpPage === "soul" && root.soulSubPage === "creator"))
                    && !root.indexOpen
                property bool retained: false
                active: retained || wanted
                visible: wanted
                // Deliberately synchronous on first use: the already
                // established reference opener returns real admission now.
                asynchronous: false
                source: active ? Qt.resolvedUrl("PrismHelpContent.qml") : ""
                readonly property bool knowledgeBusy: item?.knowledgeBusy ?? false
                function closeDescendant() { return item?.closeDescendant() === true; }
                function openKnowledgeReference(value,rules) {
                    return item?.openKnowledgeReference(value,rules) === true;
                }
                onLoaded: {
                    item.page = Qt.binding(() => root.helpPage === "soul" ? "soul" : root.prismHelpPage);
                    item.structuralColor = Qt.binding(() => root.projectorBorderColor);
                    item.widgetRegistry = Qt.binding(() => root.widgetRegistry);
                    retained=true;
                }
            }

            Loader {
                objectName: "projectorUserSoulLoader"
                anchors.fill: parent
                active: root.menuOpen && root.helpPage === "soul" && root.soulSubPage === "user"
                visible: active
                sourceComponent: Item {
                    Flickable {
                        id: userSoulScroll
                        anchors.fill: parent
                        anchors.margins: 12
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        contentWidth: width
                        contentHeight: userSoulControls.implicitHeight
                        CursorSettingsPane {
                            id: userSoulControls
                            width: Math.max(0, userSoulScroll.width - 12)
                        }
                    }
                    NeonScrollBar {
                        flickable: userSoulScroll
                        visible: scrollable
                    }
                }
            }

            Column {
                id: projectorLanding
                anchors.fill: parent
                visible: root.helpPage !== "prism" && root.helpPage !== "soul"
                spacing: 12
                GohuText {
                    width: parent.width
                    text: root.helpPage === "overview" ? "PROJECTOR // SYSTEM OVERVIEW"
                        : root.helpPage === "hologram" ? "HOLOGRAM // PRESENTATION LAYER"
                        : "LIGHT // SEMANTIC ROUTING"
                    color: root.projectorBorderColor
                    font.pixelSize: 14
                    font.bold: true
                    wrapMode: Text.Wrap
                }
                Rectangle { width: parent.width; height: 1; color: root.projectorBorderColor }
                GohuText {
                    width: parent.width
                    text: root.helpPage === "overview"
                        ? "PROJECTOR coordinates the system-wide presentation layers: HOLOGRAM, LIGHT, TESSERACT and PRISM. Each keeps its own responsibility and existing owner."
                        : root.helpPage === "hologram"
                            ? "HOLOGRAM // MATERIALS, COLOR TREATMENT AND PRESENTATION PROFILES. The owner controls are not mounted here yet."
                            : "LIGHT // SEMANTIC COLOR AND TEXT PRESENTATION. Contextual routing and shared formatter integration are not mounted here yet."
                    color: Colors.white
                    font.pixelSize: 11
                    wrapMode: Text.WordWrap
                }
                GohuText {
                    width: parent.width
                    text: root.helpPage === "overview"
                        ? "TESSERACT // SIZE AND SPATIAL MANAGEMENT IS AVAILABLE IN THE HEADER CONTROL.\nPRISM // COLOR LANGUAGE AND CONTEXTUAL HELP LIVES IN THE PRISM SECTION."
                        : "NOT CONNECTED // NO BACKEND OR GLOBAL SETTING IS CHANGED BY THIS PAGE."
                    color: Colors.cyan
                    font.pixelSize: 10
                    wrapMode: Text.WordWrap
                }
            }

            // First dossier/index: exactly those Prism placements registered
            // in source, with no invented readiness or definitions. Future
            // modules append a verified entry in the common registry.
            Flickable {
                id: prismIndex
                objectName: "prismPlacementIndex"
                visible: root.helpPage === "prism" && root.indexOpen
                anchors.fill: parent
                anchors.margins: 14
                clip: true
                contentWidth: width
                contentHeight: indexColumn.implicitHeight
                flickableDirection: Flickable.VerticalFlick

                Column {
                    id: indexColumn
                    width: Math.max(0, prismIndex.width - prismIndexRail.reservedExtent)
                    spacing: 12

                    GohuText {
                        width: parent.width
                        text: "PRISM // CONTEXTUAL HELP INDEX"
                        color: root.projectorBorderColor
                        font.pixelSize: 15
                        font.bold: true
                        elide: Text.ElideRight
                    }
                    GohuText {
                        width: parent.width
                        text: root.registeredLocations.length + " REGISTERED LOCATIONS"
                        color: Colors.orange
                        font.pixelSize: 11
                    }
                    Rectangle {
                        width: parent.width
                        height: 1
                        color: root.projectorBorderColor
                        PrismBorderGlow { anchors.fill: parent; divider: true }
                    }

                    Repeater {
                        model: root.registeredLocations
                        delegate: Rectangle {
                            width: indexColumn.width
                            height: 88
                            radius: 0
                            color: Colors.dark
                            border.width: 1
                            border.color: root.projectorBorderColor
                            PrismBorderGlow { anchors.fill: parent }

                            Column {
                                anchors.fill: parent
                                anchors.margins: 10
                                spacing: 6
                                GohuText {
                                    width: parent.width
                                    text: modelData.name
                                    color: root.projectorBorderColor
                                    font.pixelSize: 14
                                    font.bold: true
                                    elide: Text.ElideRight
                                }
                                GohuText {
                                    width: parent.width
                                    text: modelData.location
                                    color: Colors.cyan
                                    font.pixelSize: 11
                                    elide: Text.ElideRight
                                }
                                GohuText {
                                    width: parent.width
                                    text: modelData.definitions + " DEFINITIONS // " + modelData.source
                                    color: Colors.orange
                                    font.pixelSize: 10
                                    elide: Text.ElideRight
                                }
                            }
                        }
                    }
                    GohuText {
                        width: parent.width
                        text: "INDEX OF INSTALLED CONTEXTUAL HELP ENTRY POINTS // NOT A SERVICE CHECK"
                        wrapMode: Text.WordWrap
                        color: root.projectorBorderColor
                        font.pixelSize: 10
                        opacity: 0.7
                    }
                }
            }

            NeonScrollBar {
                id: prismIndexRail
                flickable: prismIndex
                geometryMode: "viewport"
                handleStyle: "star"
                railColor: Colors.cyan
                handleColor: Colors.magenta
                visible: prismIndex.visible && scrollable
            }

        }
        }
    }
}
