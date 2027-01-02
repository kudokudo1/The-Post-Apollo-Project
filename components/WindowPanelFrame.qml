import QtQuick
import QtQuick.Effects
import "../widgets/WidgetPositionPolicy.js" as PositionPolicy
import "../widgets/WidgetTitleDragPolicy.js" as TitleDrag
import "../services/hologram/LoadoutCapture.js" as Loadout

Item {
    id: panelFrame

    // Canonical visual chassis. Managed chrome is opt-in for legacy compatibility.
    // Window placement, focus, masks, keyboard policy,
    // interaction and Sway behavior stay owned by the caller.
    default property alias contentData: surface.contentData

    // New managed callers supply a body Component; existing contentData
    // callers keep their original layout and incur no chrome instances.
    property bool managed: false
    // One default document reader for every managed chassis. Unmanaged
    // miniature specimens keep their existing rendering-only behavior.
    // Individual protected/control regions opt out at their shared owner.
    property bool automaticDocumentSelection:managed
    readonly property bool documentSelectionBoundary:true
    readonly property var documentSelectionOwner:automaticReader.item
    property Loader automaticReader:Loader{
        parent:surface.contentItem
        anchors.fill:parent
        active:panelFrame.automaticDocumentSelection&&panelFrame.visible
            &&!panelFrame.managedContextualMenuOpen&&!panelFrame.managedManagementOpen
        source:active?Qt.resolvedUrl("DocumentSelectionScope.qml"):""
        onLoaded:{
            item.automaticScope=true;
            item.documentRoot=surface.contentItem;
            // Automatic reading is local-only by default. Only an explicit
            // previously admitted public guide can use the draft router.
            item.selectedTextDraftHandoff=Qt.binding(()=>automaticReader.item?.selectionDraftEligible===true
                &&typeof SelectedTextDraftRouter.notesDestination==="function"
                &&typeof SelectedTextDraftRouter.cherryDestination==="function"
                ? function(destination,text){return SelectedTextDraftRouter.request(destination,text);} : null);
        }
    }
    property bool managedInteriorGlowEnabled: false
    property Component managedBody
    // Existing owner-scoped bodies may be visually reparented into the chrome
    // without recreating their IDs or moving their lexical scope.
    property Item managedBodyItem
    readonly property Item managedBodyHost: managedChrome.item ? managedChrome.item.bodyItem : null
    property string widgetName: ""
    property string widgetHeading: widgetName + " //"
    property var managedHeadingTextFormatter: null
    property color managedHeadingPunctuationGlowColor:"transparent"
    // Optional owner-supplied visual fragments; no additional action authority.
    property bool managedSpecialistHeaderOrder: false
    property bool managedStatusHeaderOrder: false
    property Component managedHeaderStatus
    property int managedHeaderStatusWidth: 0
    property real managedReloadUnavailableOpacity: 0.34
    property int managedHeaderGap: 7
    property int managedHeaderTop: 12
    property int managedDividerTopGap: 6
    property int managedBodyGap: 10
    property int managedPopupCompactTop: -1
    property int managedPopupExpandedTop: 12
    property Component managedDividerDecoration
    readonly property real managedBodyTop: managedChrome.item ? managedChrome.item.bodyTop : 0
    readonly property bool managedContextualMenuOpen: managed && visible && !!managedChrome.item
        && managedChrome.item.contextualMenuOpen
    readonly property bool managedManagementOpen: managed && visible && !!managedChrome.item
        && managedChrome.item.managementOpen
    readonly property bool managedManagementOwnerActive: managed && visible && !!managedChrome.item
        && managedChrome.item.managementOwnerActive
    property Component managedHeaderIdentity
    property Component managedHeaderTitle
    property int managedHeaderTitleReserve: 0
    property Component managedHeaderAccessory
    property int managedHeaderAccessoryMinimum: 48
    property int managedHeaderAccessoryMaximum: 94
    readonly property bool managedHeaderMinimumFits: !!managedChrome.item
        && managedChrome.item.headerMinimumFits
    readonly property bool managedTitleInteractionAvailable: managed && visible
        && !!managedChrome.item && managedChrome.item.titleInteractionAvailable
    property Component managedHeaderExtras
    property Item managedHeaderExtrasItem
    readonly property Item managedHeaderExtrasHost: managedChrome.item ? managedChrome.item.extrasItem : null
    property color managedHeadingColor: borderColor
    property color managedDividerColor: borderColor
    property color managedReloadColor: Colors.yellow
    property bool managedWashSafePerimeter: false
    property bool managedCloseBlackBacking: true
    property var managedHeaderPlasticMaterial: null
    property bool managedHeaderPlasticKeepsGeometry: false
    property bool managedHeaderPlasticStateRimOnly: false
    property string managedCloseAccessibleName: "Close " + widgetName
    property string managedReloadAccessibleName: "Reload " + widgetName
    property Item managedContextMenuHost: null
    property bool managedContextBackOwnsClose: false
    property Item managedContextControlsHost: null
    property string soulExplanation: ""
    property string prismExplanation: ""
    property bool reloadSupported: false
    property bool reloadAvailable: true
    property bool reloadLoadingArtwork: false
    property string reloadLoadingPhase: "idle"
    property real reloadLoadingProgress: -1
    property bool geometryReady: true
    property bool observationSupported: false
    property bool observationBusy: false
    // Existing observer status is presentation-only, never an admission guard.
    property string observationPhase: "idle"
    property string observationReadout: ""
    signal managedObservationRequested()
    function requestObservation() {
        if (!managed || !visible || !geometryReady || !observationSupported
                || observationBusy || !managedChrome.item
                || !managedChrome.item.observationRequestAvailable) return false;
        managedObservationRequested();
        return true;
    }
    property bool dimensionLocked: false
    property bool positionLocked: false
    property bool lockSupported: false
    signal managedLocksRequested(bool lockPosition, bool lockDimensions)
    function requestLocks(lockPosition, lockDimensions) {
        if (!managed || !visible || !geometryReady || !lockSupported
                || typeof lockPosition !== "boolean" || typeof lockDimensions !== "boolean"
                || (lockPosition && !positionLocked && !positionAvailable)) return false;
        managedLocksRequested(lockPosition, lockDimensions);
        return true;
    }
    property string currentSize: "compact"
    property bool tesseractResizeParent: false
    property real tesseractResizeProgress: -1
    property var tesseractResizeStops: []
    signal managedResizeProgressRequested(int progress)
    property var sizeOptions: [
        { id: "compact", label: "COMPACT" },
        { id: "expanded", label: "EXPANDED" },
        { id: "fullscreen", label: "FULL" }
    ]
    // DW2: the owning window supplies output-local bounds and its complete
    // footprint. This chassis calculates intent, never moves a window.
    property bool positionSupported: false
    // The mounted owner explicitly supplies actual current layer-shell margins
    // and a single checked move/reset adapter. No implicit placement authority.
    property var managedTitlePosition: null
    property var managedTitleDragSubmit: null
    property string managedTitleDragObjectName: "managedPositionDrag"
    property var managedNativeTitleMove:null
    property bool managedNativeTitleMoveAvailable:false
    readonly property bool managedPositionTitleDragSupported: !!managedTitlePosition&&typeof managedTitleDragSubmit==="function"
    readonly property bool managedNativeTitleDragSupported: !managedPositionTitleDragSupported&&managedNativeTitleMoveAvailable&&typeof managedNativeTitleMove==="function"
    readonly property bool managedTitleDragSupported:managedPositionTitleDragSupported||managedNativeTitleDragSupported
    function titleDragSnapshot(){
        if(!managedPositionTitleDragSupported||!managedTitleInteractionAvailable)return null;
        return TitleDrag.freeze(geometryOutputName,geometryOutput,geometryArea,geometryFootprint,managedTitlePosition);
    }
    function titleDragStillCurrent(captured){return TitleDrag.same(captured,titleDragSnapshot());}
    property Component managedTitleDragFactory: Component {
        WidgetTitleDrag {
            objectName:panelFrame.managedTitleDragObjectName
            enabled:panelFrame.managedTitleInteractionAvailable&&panelFrame.managedTitleDragSupported
            nativeMoveStarter:panelFrame.managedNativeTitleDragSupported?panelFrame.managedNativeTitleMove:null
            snapshotReader:()=>panelFrame.titleDragSnapshot()
            submitter:(operation,args)=>panelFrame.managedTitleDragSubmit(operation,args)
        }
    }
    property string geometryOutputName: ""
    property var geometryOutput: null
    property var geometryArea: null
    property var geometryFootprint: null
    // Actual layer margins, not a guessed default or parsed readout.
    property var geometryPositionMargins:managedTitlePosition
    // Physical compositions can expose their actual stable chassis rather
    // than a preallocated transparent layer envelope. The owner supplies
    // exact current bounds and its existing checked translation adapter.
    property var geometryFieldArea:geometryArea
    property var geometryFieldFootprint:geometryFootprint
    property var managedFieldMoveSubmit:null
    readonly property var positionFieldSnapshot:TitleDrag.freeze(geometryOutputName,geometryOutput,
        geometryFieldArea,geometryFieldFootprint,geometryPositionMargins)
    function requestFieldMove(original,x,y){
        if(!managedManagementOwnerActive||!positionAvailable||positionLocked
                ||!TitleDrag.same(original,positionFieldSnapshot)||![x,y].every(Number.isFinite))return false;
        const target=PositionPolicy.leftBottomMargins(geometryOutput,geometryFieldArea,geometryFieldFootprint,{x:Math.round(x),y:Math.round(y)});
        if(!target.ok)return false;
        if(typeof managedFieldMoveSubmit==="function")
            return managedFieldMoveSubmit(geometryOutputName,target.x,target.y)===true;
        // Semantic owners already expose a checked direct-move route via the
        // title gesture; never turn arbitrary coordinates into fake presets.
        if(typeof managedTitleDragSubmit==="function")
            return managedTitleDragSubmit("move",{output:geometryOutputName,x:target.x,y:target.y})===true;
        if(managedSemanticPresets)return false;
        managedPositionRequested(geometryOutputName,target.x,target.y);return true;
    }
    property bool positionCustom: false
    property string positionReadout: ""
    readonly property bool positionAvailable: positionSupported && geometryReady
        && geometryOutputName.length > 0
        && presetTarget(0, 0).ok
    function presetTarget(horizontal, vertical) {
        const target = PositionPolicy.preset(geometryArea, geometryFootprint, horizontal, vertical);
        if (!target.ok) return target;
        return PositionPolicy.leftBottomMargins(geometryOutput, geometryArea, geometryFootprint, target);
    }
    // Some owners route semantic preset intent through a spatial dispatcher.
    // Preserve that operation rather than silently substitute a move.
    property bool managedSemanticPresets: false
    signal managedPresetRequested(string output, real horizontal, real vertical)
    signal managedPositionRequested(string output, real x, real y)
    signal managedPositionResetRequested()
    function requestPreset(horizontal, vertical) {
        if (!managed || !visible || !positionAvailable || positionLocked) return false;
        const target = presetTarget(horizontal, vertical);
        if (!target.ok) return false;
        if (managedSemanticPresets) {
            if (!managedManagementOwnerActive) return false;
            managedPresetRequested(geometryOutputName, horizontal, vertical);
        } else managedPositionRequested(geometryOutputName, target.x, target.y);
        return true;
    }
    // DW4: owner-acknowledged preferences and storage status only.
    property bool lifecycleSupported: false
    property bool keepOpen: false
    property bool startupReopen: false
    property bool persistenceSupported: false
    property bool persistenceAvailable: false
    property bool persistenceDeferred: false
    property string persistenceReadout: ""
    signal managedLifecycleRequested(bool keep, bool reopen)
    signal managedGeometrySaveRequested(bool replaceOtherOutput)
    function requestLifecycle(keep, reopen) {
        if (!managed || !visible || !geometryReady || !lifecycleSupported
                || typeof keep !== "boolean" || typeof reopen !== "boolean") return false;
        managedLifecycleRequested(keep, reopen);
        return true;
    }
    function requestGeometrySave(replaceOtherOutput) {
        if (!managed || !visible || !geometryReady || !persistenceSupported
                || !persistenceAvailable || typeof replaceOtherOutput !== "boolean"
                || replaceOtherOutput !== persistenceDeferred) return false;
        managedGeometrySaveRequested(replaceOtherOutput);
        return true;
    }
    signal managedCloseRequested()
    signal managedClosePointerPressDispatched()
    signal managedReloadRequested()
    signal managedSizeRequested(string level)
    function dismissMenus() {
        return managedChrome.item ? managedChrome.item.dismissMenus() : false;
    }

    // Explicit property, not the legacy default content slot.
    property Loader managedChrome: Loader {
        parent: surface.contentItem
        anchors.fill: parent
        active: panelFrame.managed
        sourceComponent: Component {
            WidgetChrome {
                widgetName: panelFrame.widgetName
                heading: panelFrame.widgetHeading
                headingTextFormatter: panelFrame.managedHeadingTextFormatter
                headingPunctuationGlowColor:panelFrame.managedHeadingPunctuationGlowColor
                specialistHeaderOrder: panelFrame.managedSpecialistHeaderOrder
                statusHeaderOrder: panelFrame.managedStatusHeaderOrder
                headerStatusComponent: panelFrame.managedHeaderStatus
                headerStatusWidth: panelFrame.managedHeaderStatusWidth
                reloadUnavailableOpacity: panelFrame.managedReloadUnavailableOpacity
                headerGap: panelFrame.managedHeaderGap
                headerTop: panelFrame.managedHeaderTop
                dividerTopGap: panelFrame.managedDividerTopGap
                bodyGap: panelFrame.managedBodyGap
                popupCompactTop: panelFrame.managedPopupCompactTop >= 0 ? panelFrame.managedPopupCompactTop : bodyTop
                popupExpandedTop: panelFrame.managedPopupExpandedTop
                dividerDecoration: panelFrame.managedDividerDecoration
                identityComponent: panelFrame.managedHeaderIdentity
                titleComponent: panelFrame.managedHeaderTitle
                titleDragComponent: panelFrame.managedTitleDragSupported?panelFrame.managedTitleDragFactory:null
                nativeTitleMoveSupported:panelFrame.managedNativeTitleDragSupported
                headerTitleReserve: panelFrame.managedHeaderTitleReserve
                headerAccessoryComponent: panelFrame.managedHeaderAccessory
                headerAccessoryMinimum: panelFrame.managedHeaderAccessoryMinimum
                headerAccessoryMaximum: panelFrame.managedHeaderAccessoryMaximum
                extrasComponent: panelFrame.managedHeaderExtras
                externalExtras: panelFrame.managedHeaderExtrasItem
                headingColor: panelFrame.managedHeadingColor
                dividerColor: panelFrame.managedDividerColor
                reloadColor: panelFrame.managedReloadColor
                washSafePerimeter: panelFrame.managedWashSafePerimeter
                closeBlackBacking: panelFrame.managedCloseBlackBacking
                interiorGlowEnabled: panelFrame.managedInteriorGlowEnabled
                headerPlasticMaterial: panelFrame.managedHeaderPlasticMaterial
                headerPlasticKeepsGeometry: panelFrame.managedHeaderPlasticKeepsGeometry
                headerPlasticStateRimOnly: panelFrame.managedHeaderPlasticStateRimOnly
                closeAccessibleName: panelFrame.managedCloseAccessibleName
                reloadAccessibleName: panelFrame.managedReloadAccessibleName
                borderColor: panelFrame.borderColor
                contextualMenuHost: panelFrame.managedContextMenuHost
                contextualBackOwnsClose: panelFrame.managedContextBackOwnsClose
                contextualControlsHost: panelFrame.managedContextControlsHost
                soulExplanation: panelFrame.soulExplanation
                prismExplanation: panelFrame.prismExplanation
                contextActive: panelFrame.visible
                reloadSupported: panelFrame.reloadSupported
                reloadAvailable: panelFrame.reloadAvailable
                reloadLoadingArtwork: panelFrame.reloadLoadingArtwork
                reloadLoadingPhase: panelFrame.reloadLoadingPhase
                reloadLoadingProgress: panelFrame.reloadLoadingProgress
                geometryReady: panelFrame.geometryReady
                observationSupported: panelFrame.observationSupported
                observationBusy: panelFrame.observationBusy
                observationPhase: panelFrame.observationPhase
                observationReadout: panelFrame.observationReadout
                onObservationRequested: panelFrame.requestObservation()
                dimensionLocked: panelFrame.dimensionLocked
                positionLocked: panelFrame.positionLocked
                lockSupported: panelFrame.lockSupported
                onLocksRequested: (lockPosition, lockDimensions) => panelFrame.requestLocks(lockPosition, lockDimensions)
                positionSupported: panelFrame.positionSupported
                positionAvailable: panelFrame.positionAvailable
                positionCustom: panelFrame.positionCustom
                positionReadout: panelFrame.positionReadout
                positionSnapshot:panelFrame.positionFieldSnapshot
                onPositionMoveRequested:(original,x,y)=>panelFrame.requestFieldMove(original,x,y)
                onPositionRequested: (horizontal, vertical) => panelFrame.requestPreset(horizontal, vertical)
                onPositionResetRequested: {
                    if (panelFrame.managed && panelFrame.visible && panelFrame.geometryReady
                            && panelFrame.positionSupported && panelFrame.positionCustom && !panelFrame.positionLocked)
                        panelFrame.managedPositionResetRequested();
                }
                lifecycleSupported: panelFrame.lifecycleSupported
                keepOpen: panelFrame.keepOpen
                startupReopen: panelFrame.startupReopen
                persistenceSupported: panelFrame.persistenceSupported
                persistenceAvailable: panelFrame.persistenceAvailable
                persistenceDeferred: panelFrame.persistenceDeferred
                persistenceReadout: panelFrame.persistenceReadout
                onLifecycleRequested: (keep, reopen) => panelFrame.requestLifecycle(keep, reopen)
                onGeometrySaveRequested: replaceOtherOutput => panelFrame.requestGeometrySave(replaceOtherOutput)
                tesseractResizeParent: panelFrame.tesseractResizeParent
                tesseractResizeProgress: panelFrame.tesseractResizeProgress
                tesseractResizeStops: panelFrame.tesseractResizeStops
                onResizeProgressRequested: progress => panelFrame.managedResizeProgressRequested(progress)
                currentSize: panelFrame.currentSize
                sizeOptions: panelFrame.sizeOptions
                bodyComponent: panelFrame.managedBody
                externalBody: panelFrame.managedBodyItem
                onClosePointerPressDispatched: panelFrame.managedClosePointerPressDispatched()
                onCloseRequested: panelFrame.managedCloseRequested()
                onReloadRequested: panelFrame.managedReloadRequested()
                onSizeRequested: level => panelFrame.managedSizeRequested(level)
            }
        }
    }

    property alias fillColor: surface.fillColor
    property alias fillOpacity: surface.fillOpacity
    property alias fillVisible: surface.fillVisible
    property alias fillCutouts: surface.fillCutouts

    property alias borderColor: surface.borderColor
    property alias borderOpacity: surface.borderOpacity
    property alias borderWidth: surface.borderWidth
    property alias borderVisible: surface.borderVisible

    property alias radius: surface.radius
    property alias clipContent: surface.clipContent

    // Lets a caller fade the visible panel/content without also weakening
    // the independently tuned outer glow.
    property real surfaceOpacity: 1.0

    property bool glowVisible: true
    property color glowColor: borderColor

    property real closeGlowSpread: 6
    property real closeGlowOpacity: 0.38

    property real wideGlowSpread: 12
    property real wideGlowOpacity: 0.12

    readonly property Item surfaceItem: surface
    readonly property Item frameSource: surface.frameSource
    readonly property Item fillSource: surface.fillSource
    readonly property Item contentItem: surface.contentItem

    // Explicit read-only shared chassis receipt. Capture is requested by
    // the Library operator, never during mounting or paint. No geometry,
    // text, input state or widget-specific data are returned.
    property var loadoutOpticalReader:null
    function captureLoadoutFrame(){
        const optical=loadoutOpticalReader?loadoutOpticalReader():null;
        const material=Loadout.material(managedHeaderPlasticMaterial);
        return {variant:optical?"projector":"ordinary",
            fill:{color:Loadout.color(fillColor),opacity:fillOpacity,visible:fillVisible},
            border:{color:Loadout.color(borderColor),width:borderWidth,opacity:borderOpacity,visible:borderVisible},
            surface:{radius:radius,chamferCut:surface.chamferCut,ellipse:surface.ellipse,polygonSides:surface.polygonSides,
                starPoints:surface.starPoints,starInner:surface.starInner,starCurved:surface.starCurved,
                opacity:surfaceOpacity,clipContent:clipContent,interiorGlow:managedInteriorGlowEnabled},
            halo:{visible:glowVisible,color:Loadout.color(glowColor),closeSpread:closeGlowSpread,
                closeOpacity:closeGlowOpacity,wideSpread:wideGlowSpread,wideOpacity:wideGlowOpacity},
            heading:managedChrome.item?.captureLoadoutHeading?.()??null,
            materialStatus:material?"captured":managedHeaderPlasticMaterial?"unsupported":"none",material:material,optical:optical};
    }

    RectangularShadow {
        anchors.fill: surface
        z: -2

        visible:
            panelFrame.glowVisible
            && panelFrame.closeGlowOpacity > 0.0

        spread: panelFrame.closeGlowSpread
        color: panelFrame.glowColor
        opacity: panelFrame.closeGlowOpacity
    }

    RectangularShadow {
        anchors.fill: surface
        z: -3

        visible:
            panelFrame.glowVisible
            && panelFrame.wideGlowOpacity > 0.0

        spread: panelFrame.wideGlowSpread
        color: panelFrame.glowColor
        opacity: panelFrame.wideGlowOpacity
    }

    SurfaceFrame {
        id: surface

        anchors.fill: parent
        opacity: panelFrame.surfaceOpacity
        interiorGlowEnabled: panelFrame.managedInteriorGlowEnabled
    }
}
