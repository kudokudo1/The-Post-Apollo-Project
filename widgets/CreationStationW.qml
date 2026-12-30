import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"
import "TasksChassisPolicy.js" as TasksChassisPolicy
import "WidgetPositionPolicy.js" as WidgetPositionPolicy
import "../services/tesseract/SpatialRequestPolicy.js" as SpatialPolicy
import "../services/tesseract/ResizeCurve.js" as ResizeCurve
import "../services/hologram/LoadoutCapture.js" as Loadout

// Separate named owner: never follow the live Projector placement or size.
PanelWindow {
    id: root
    objectName: "creationStationWindow"
    property bool menuOpen: false
    property color frameColor: Colors.white
    property var spatialRouter: null
    property var geometryStore: null
    property var loadoutRegistry:null
    property var loadoutModules:[]
    readonly property bool tesseractOpen: panel.managedManagementOpen

    function submitSpatial(operation, args) {
        const result = spatialRouter
            ? spatialRouter.request("creation-station", operation, args)
            : SpatialPolicy.dispatch(SpatialPolicy.localBackend(null, null, root), "creation-station", operation, args);
        return result.accepted === true;
    }

    // Fresh instrument opens at Tesseract EXPANDED (33). Explicit saved
    // geometry and subsequent session resizing retain their own authority.
    property string chassisLevel: "expanded"
    property int customSizeTick: -1
    readonly property int sizeTick: customSizeTick >= 0 ? customSizeTick
        : chassisLevel === "large" ? 100 : chassisLevel === "expanded" ? 33 : 0
    readonly property int gutter: 10
    readonly property real outputWidth: screen ? screen.width : 1440
    readonly property real usableScreenHeight: screen ? screen.height : 900
    // The existing compact dock layout reserved Projector's compact 456px
    // chassis plus 8px. Reserve that default footprint, not a living neighbor.
    readonly property int dockDefaultReserve: 464
    readonly property int defaultBottomMargin: Math.min(80, Math.max(0, usableScreenHeight - 1))
    readonly property int positionTopReserve: Math.min(85, Math.max(0, usableScreenHeight - defaultBottomMargin - 1))
    readonly property int rightClearance: Math.min(12, Math.max(0, outputWidth - 1))
    readonly property int maxWidth: Math.max(1, outputWidth - rightClearance)
    readonly property int maxHeight: Math.max(1, usableScreenHeight - defaultBottomMargin - positionTopReserve)
    readonly property int compactDockReservation: Math.max(0, Math.min(dockDefaultReserve, maxWidth - Math.min(332, maxWidth)))
    function legacySize(level) {
        // Promote the former expanded footprint to the first preset and
        // preserve the size progression. Existing semantic saved levels
        // retain their identity; every footprint is still output-clamped.
        const width = level === "large" ? 1760 : level === "expanded" ? 1440 : 1120;
        const height = level === "large" ? 800 : level === "expanded" ? 600 : 400;
        return {width: Math.max(1, Math.min(maxWidth,width)), height: Math.max(1, Math.min(maxHeight,height))};
    }
    readonly property var sizeStops: {
        const compact=legacySize("compact"), expanded=legacySize("expanded"), large=legacySize("large");
        return [{tick:0,label:"COMPACT",width:compact.width,height:compact.height},
                {tick:33,label:"EXPANDED",width:expanded.width,height:expanded.height},
                {tick:67,label:"WIDE",width:Math.round((expanded.width+large.width)/2),height:Math.round((expanded.height+large.height)/2)},
                {tick:100,label:"LARGE",width:large.width,height:large.height}];
    }
    readonly property var chassis: customSizeTick >= 0 ? ResizeCurve.sample(customSizeTick,sizeStops) : legacySize(chassisLevel)
    implicitWidth: chassis.width
    implicitHeight: chassis.height
    readonly property int defaultLeftMargin: Math.max(0, Math.min(compactDockReservation, maxWidth - implicitWidth))
    readonly property var positionOutput: root.screen
        ? ({x:0,y:0,width:root.screen.width,height:root.screen.height}) : null
    readonly property var positionArea: positionOutput
        ? ({x:0,y:positionTopReserve,width:maxWidth,height:maxHeight}) : null
    readonly property var positionFootprint: ({width:implicitWidth,height:implicitHeight})
    property var requestedPosition: null
    property bool positionLocked: false
    property bool dimensionLocked: false
    readonly property var resolvedPosition: requestedPosition && root.screen &&
        requestedPosition.output === root.screen.name
        ? WidgetPositionPolicy.leftBottomMargins(positionOutput, positionArea, positionFootprint, requestedPosition) : null
    readonly property bool manualPositionActive: !!resolvedPosition && resolvedPosition.ok
    readonly property int positionLeft: manualPositionActive ? resolvedPosition.left : defaultLeftMargin
    readonly property int positionBottom: manualPositionActive ? resolvedPosition.bottom : defaultBottomMargin

    property bool geometryRecovered: false
    property bool keepOpen: false
    property bool startupReopen: false
    property bool startupVisibilityTouched: false
    readonly property bool geometryReady: !geometryStore || geometryRecovered
    readonly property string geometryStorageState: geometryStore ? geometryStore.storageState : "unavailable"
    readonly property var savedGeometry: geometryStore && root.screen
        ? geometryStore.recordForOutput("creation-station", root.screen.name) : null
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
        return geometryStore.save("creation-station", {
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

    anchors { bottom: true; left: true }
    margins { bottom: root.positionBottom; left: root.positionLeft }
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: menuOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    focusable: menuOpen
    color: "transparent"
    surfaceFormat.opaque: false
    visible: true
    mask: Region {
        x: panel.x
        y: panel.y
        width: root.menuOpen ? panel.width : 0
        height: root.menuOpen ? panel.height : 0
    }
    // Lazily browse only when this instrument is first opened. Retain the
    // read result across close; a hidden instrument performs no new work.
    property bool catalogRequested: false
    onMenuOpenChanged: if(menuOpen) catalogRequested=true
    Loader {
        id: catalogReader
        active: root.catalogRequested || root.menuOpen
        sourceComponent: CreationStationCatalogReader {}
    }
    CreationStationSurface {
        id: panel
        anchors.fill: parent
        anchors.margins: root.gutter
        menuOpen: root.menuOpen
        archiveOwner: catalogReader.item
        loadoutCapture:root.loadoutRegistry?()=>Loadout.snapshot(root.loadoutRegistry,root.loadoutModules,Colors,VisualLanguage):null
        catalogSnapshot: catalogReader.item ? catalogReader.item.snapshot : null
        catalogReadState: catalogReader.item ? catalogReader.item.state : "loading"
        borderColor: root.frameColor
        currentSize: root.chassisLevel
        sizeOptions: [{id:"compact",label:"COMPACT"},{id:"expanded",label:"EXPANDED"},{id:"large",label:"LARGE"}]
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
        tesseractResizeParent: true
        tesseractResizeProgress: root.sizeTick
        tesseractResizeStops: root.sizeStops
        managedHeaderTitle: creationTitle
        onManagedResizeProgressRequested: tick => root.submitSpatial("size_tick", {tick:tick})
        onManagedSizeRequested: level => root.submitSpatial("size", {level:level})
        onManagedPresetRequested: (output,horizontal,vertical) => {
            if (panel.managedManagementOwnerActive && root.screen && output === root.screen.name)
                root.submitSpatial("preset", {output:output,horizontal:horizontal,vertical:vertical});
        }
        onManagedPositionResetRequested: {
            if (panel.managedManagementOwnerActive) root.submitSpatial("reset", {});
        }
        onManagedLifecycleRequested: (keep,reopen) => {
            if (panel.managedManagementOwnerActive) root.setLifecyclePreferences(keep,reopen);
        }
        onManagedGeometrySaveRequested: replaceOtherOutput => {
            if (panel.managedManagementOwnerActive) root.saveGeometry(replaceOtherOutput);
        }
        onManagedLocksRequested: (lockPosition,lockDimensions) => {
            if (panel.managedManagementOwnerActive) root.setGeometryLocks(lockPosition,lockDimensions);
        }
        onCloseRequested: explicitClose => root.requestClose(explicitClose)
    }
    Component {
        id: creationTitle
        Item {
            GohuText {
                id: title
                anchors.fill: parent
                text: "CREATION STATION //"
                font.pixelSize: 16
                color: root.frameColor
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
            }
            MouseArea {
                objectName: "creationStationPositionDrag"
                anchors.fill: title
                enabled: root.menuOpen && panel.managedTitleInteractionAvailable
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: pressed && pressedButtons === Qt.LeftButton ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                property var start: null
                property real pressX: 0
                property real pressY: 0
                onPressed: function(mouse) {
                    start=root.positionDragSnapshot();
                    pressX=mouse.x; pressY=mouse.y;
                }
                onCanceled: start=null
                onEnabledChanged: if (!enabled) start=null
                onReleased: function(mouse) {
                    const captured=start; start=null;
                    if (!root.positionDragStillCurrent(captured)) return;
                    const dx=mouse.x-pressX, dy=mouse.y-pressY;
                    const moved=Math.abs(dx)>=6 || Math.abs(dy)>=6;
                    if (mouse.button===Qt.RightButton && !moved) root.submitSpatial("reset", {});
                    else if (mouse.button===Qt.LeftButton && moved)
                        root.submitSpatial("move", {output:captured.output,x:captured.left+dx,
                            y:captured.screenHeight-captured.bottom-captured.height+dy});
                }
            }
        }
    }
}
