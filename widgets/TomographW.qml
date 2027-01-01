import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"
import "FinanceChassisPolicy.js" as ChassisPolicy
import "../services/tesseract/ResizeCurve.js" as ResizeCurve
import "WidgetPositionPolicy.js" as PositionPolicy
import "../services/tomograph/ServiceCatalog.js" as Catalog
import "../services/tomograph/RuntimeObservation.js" as Observation
import "../services/tomograph/ActivityHistory.js" as History
import "../services/forest/ForestCapacityPolicy.js" as CapacityPolicy

PanelWindow {
    id: root
    objectName: "tomographWindow"
    property bool menuOpen: false
    // The window owns actual geometry. Managed chrome only emits requests.
    property string chassisLevel: "compact"
    property int customSizeTick: -1
    readonly property int sizeTick: customSizeTick >= 0 ? customSizeTick
        : chassisLevel === "fullscreen" ? 100 : chassisLevel === "expanded" ? 33 : 0
    property var requestedPosition: null
    property bool positionLocked: false
    property bool dimensionLocked: false
    property var geometryStore: null
    property bool geometryRecovered: false
    property bool keepOpen: false
    property bool startupReopen: false
    property bool startupVisibilityTouched: false
    readonly property bool geometryReady: !geometryStore || geometryRecovered
    readonly property string geometryStorageState: geometryStore ? geometryStore.storageState : "unavailable"
    readonly property var savedGeometry: geometryStore && screen
        ? geometryStore.recordForOutput("tomograph", screen.name) : null
    readonly property bool geometryDeferred: !!savedGeometry && savedGeometry.positionDeferred
    readonly property string storedLevel: chassisLevel === "fullscreen" ? "large" : chassisLevel
    readonly property bool geometryMatchesSaved: customSizeTick < 0 && !!savedGeometry && !geometryDeferred
        && savedGeometry.level === storedLevel
        && savedGeometry.positionLocked === positionLocked
        && savedGeometry.dimensionLocked === dimensionLocked
        && savedGeometry.keepOpen === keepOpen && savedGeometry.startupReopen === startupReopen
        && samePosition(savedGeometry.position, requestedPosition)
    readonly property bool geometrySaveAvailable: customSizeTick < 0 && geometryReady && !!screen
        && (geometryStorageState === "ready" || geometryStorageState === "empty")
        && (!requestedPosition || requestedPosition.output === screen.name)
        && !geometryMatchesSaved
    readonly property string geometryStorageReadout: !geometryReady ? "READING SAVED GEOMETRY"
        : geometryStorageState === "saving" ? "SAVING"
        : geometryStorageState === "error" || geometryStorageState === "unsupported"
            ? "STORAGE " + geometryStorageState.toUpperCase() + " // " + geometryStore.errorCode
        : geometryStorageState === "unavailable" ? "STORAGE UNAVAILABLE"
        : customSizeTick >= 0 ? "CUSTOM SIZE // SESSION ONLY"
        : geometryDeferred ? "OTHER OUTPUT SAVED // EXPLICIT REPLACEMENT REQUIRED"
        : geometryMatchesSaved ? "SAVED" : "SESSION ONLY // NOT SAVED"
    function samePosition(a,b) {
        if (!a || !b) return !a && !b;
        return a.output === b.output && a.x === b.x && a.y === b.y;
    }
    function recoverGeometry() {
        if (geometryRecovered || !geometryStore) return false;
        if (geometryStorageState === "loading" || geometryStorageState === "saving") return false;
        if (geometryStorageState === "ready" && !screen) return false;
        if (geometryStorageState === "ready" && savedGeometry) {
            chassisLevel = savedGeometry.level === "large" ? "fullscreen" : savedGeometry.level;
            customSizeTick = -1;
            requestedPosition = savedGeometry.position;
            positionLocked = savedGeometry.positionLocked;
            dimensionLocked = savedGeometry.dimensionLocked;
            keepOpen = savedGeometry.keepOpen === true;
            startupReopen = savedGeometry.startupReopen === true;
            if (startupReopen && !geometryDeferred && !startupVisibilityTouched) menuOpen = true;
        }
        geometryRecovered = true;
        return true;
    }
    function saveGeometry(replaceOtherOutput) {
        if (!menuOpen || !geometryStore || !geometrySaveAvailable
                || typeof replaceOtherOutput !== "boolean" || replaceOtherOutput !== geometryDeferred) return false;
        return geometryStore.save("tomograph", {level:storedLevel, position:requestedPosition,
            positionLocked:positionLocked, dimensionLocked:dimensionLocked,
            keepOpen:keepOpen, startupReopen:startupReopen});
    }
    function setLifecyclePreferences(keep,reopen) {
        if (!menuOpen || !geometryReady || typeof keep !== "boolean" || typeof reopen !== "boolean") return false;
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
    onGeometryStoreChanged: Qt.callLater(root.recoverGeometry)
    onScreenChanged: Qt.callLater(root.recoverGeometry)
    Connections {
        target: root.geometryStore
        function onStorageStateChanged() { Qt.callLater(root.recoverGeometry); }
    }

    readonly property var positionOutput: screen ? ({x: 0, y: 0, width: viewportWidth, height: viewportHeight}) : null
    readonly property var positionArea: screen ? ({x: 15, y: 92, width: viewportWidth - 30, height: viewportHeight - 165}) : null
    readonly property var positionFootprint: ({width: implicitWidth, height: implicitHeight})
    readonly property var resolvedPosition: requestedPosition && screen && requestedPosition.output === screen.name
        ? PositionPolicy.leftBottomMargins(positionOutput, positionArea, positionFootprint, requestedPosition) : null
    readonly property bool manualPositionActive: !!resolvedPosition && resolvedPosition.ok
    readonly property int effectiveLeft: manualPositionActive ? resolvedPosition.left : 15
    readonly property int effectiveBottom: manualPositionActive ? resolvedPosition.bottom : 73
    function requestChassisLevel(level) {
        if (!menuOpen || !geometryReady || dimensionLocked || ChassisPolicy.levels.indexOf(level) < 0) return false;
        chassisLevel = level;
        customSizeTick = -1;
        return true;
    }
    function requestSizeTick(tick) {
        if (!menuOpen || !geometryReady || dimensionLocked || !ResizeCurve.validTick(tick)
                || tick === sizeTick) return false;
        if (tick === 0 || tick === 33 || tick === 100)
            return requestChassisLevel(tick === 0 ? "compact" : tick === 33 ? "expanded" : "fullscreen");
        customSizeTick = tick;
        return true;
    }
    function requestPosition(output, x, y) {
        if (!menuOpen || !geometryReady || positionLocked || !screen || screen.name !== output) return false;
        const target = PositionPolicy.leftBottomMargins(positionOutput, positionArea, positionFootprint, {x:x, y:y});
        if (!target.ok) return false;
        requestedPosition = {output: output, x: Math.round(target.x), y: Math.round(target.y)};
        return true;
    }
    function resetPosition(){if(!menuOpen||!geometryReady||positionLocked)return false;requestedPosition=null;return true;}
    function requestLocks(lockPosition, lockDimensions) {
        if (!menuOpen || !geometryReady || typeof lockPosition !== "boolean" || typeof lockDimensions !== "boolean") return false;
        if (lockPosition && !positionLocked) {
            if (!screen || !requestPosition(screen.name, effectiveLeft, viewportHeight - effectiveBottom - implicitHeight)) return false;
        }
        positionLocked = lockPosition;
        dimensionLocked = lockDimensions;
        return true;
    }
    readonly property int viewportWidth: screen && screen.width > 0 ? screen.width : 420
    readonly property int viewportHeight: screen && screen.height > 0 ? screen.height : 525
    function legacySize(level) {
        return { width: level === "compact" ? 560 : level === "expanded" ? 800 : viewportWidth,
            height: level === "compact" ? 460 : level === "expanded" ? 720 : viewportHeight };
    }
    readonly property var sizeStops: {
        const compact = legacySize("compact"), expanded = legacySize("expanded"), full = legacySize("fullscreen");
        return [
            { tick: 0, label: "COMPACT", width: compact.width, height: compact.height },
            { tick: 33, label: "EXPANDED", width: expanded.width, height: expanded.height },
            { tick: 67, label: "WIDE", width: Math.round((expanded.width + full.width) / 2),
                height: Math.round((expanded.height + full.height) / 2) },
            { tick: 100, label: "FULL", width: full.width, height: full.height }
        ];
    }
    readonly property var requestedFrame: customSizeTick < 0 ? legacySize(chassisLevel)
        : ResizeCurve.sample(customSizeTick, sizeStops)
    readonly property int targetWidth: requestedFrame.width
    readonly property int targetHeight: requestedFrame.height
    readonly property var catalogRows: Catalog.orderedEntries(Catalog.entries())
    property string voiceState: ""
    property var voiceBusy: null
    property var cherryRuntimeOutcome: null
    property var voiceSessionPhase: null
    property var voiceCoordinatorState: null
    property var weatherRadioPhase: null
    property var weatherRadioBusy: null
    property var weatherRadioPlayback: null
    property var applicationAudioLoading: null
    property var connectionsBrokerStatus: null
    property var gitJournalState: null
    property var widgetGeometryStorage: null
    property var swayOutputStatus: null
    property var weatherCacheStorage: null
    property var weatherPlaceCacheStorage: null
    property var weatherHistoryStorage: null
    property var weatherEventArchiveStorage: null
    property var displaySettingsBusy: null
    property var updateOfferActivity: null
    property var taskStartupRoute: null
    property var socialIdentityStorage: null
    property var socialAccountStorage: null
    property var financeBudgetState: null
    property var financeMarketState: null
    property var financeCrawlState: null
    property var financeSecState: null
    property var financeSecDocumentState: null
    property var financeSecPriceState: null
    property var telemetryNoticeHealth: null
    property var appSupportHealth: null
    property var notificationHistoryHealth: null
    property var notificationPolicyHealth: null
    property var notificationFavoritesHealth: null
    property var resourceMemoryAlert: null
    property var resourceStorageAlert: null
    property var hifiCuePhase: null
    property var hifiLayoutStorage: null
    property var hifiDesktopMediaBusy: null
    property var forestPreferencesStatus: null
    property var forestInventoryStatus: null
    property var forestResidencyStatus: null
    property var forestCapacityReport: null
    property var hospitalRuntimeOperating: null
    property var hospitalRuntimeRefreshing: null
    property var hospitalRuntimeCancelling: null
    property var hospitalRuntimeQuickRunning: null
    property var hospitalRuntimeFeedbackRunning: null
    property var hospitalDispatchBusy: null
    property var hospitalReportLoading: null
    property var hospitalReportCatalogLoading: null
    property var hospitalAssignmentLoading: null
    property var hospitalAssignmentWriting: null
    property var hospitalAssignmentOrchestrating: null
    property var timeMachineSaveBusy: null
    property var timeMachineCaptureBusy: null
    property var timeMachineStoreBusy: null
    property var timeMachineResolverBusy: null
    property var timeMachineMoveReviewBusy: null
    property var timeMachineLocalPreviewBusy: null
    property var timeMachineV2ReviewBusy: null
    property var timeMachineConfirmationBusy: null
    property var timeMachineApplyBusy: null
    property var timeMachineAutoRestoreBusy: null
    property var networkWifiLink: null
    property var networkEthernetLink: null
    property var networkInternetPolicy: null
    property var audioOutputPolicy: null
    property var hardwareNameplateBusy: null
    property var apolloCordLayoutLoading: null
    property var hifiLibraryPhase: null
    property var hifiRadioPhase: null
    property var hifiOpticalPhase: null
    property var hifiOwnedMpdBusy: null
    property var hifiRadioMpdBusy: null
    property var hifiOpticalMpdBusy: null
    property var hifiSharedMpdBusy: null
    property var appFileScan: null
    property var appFileSearch: null
    property var appRemoteScan: null
    property var shelfMediaBrowseBusy: null
    property var shelfFileBrowseBusy: null
    property var shelfFileEditRunning: null
    property var cameraCommandBusy: null
    property var cameraZoomWebBusy: null
    property var trashGioBusy: null
    property var trashArchiveBusy: null
    property var trashArchiveV2Busy: null
    property var trashArchiveChainBusy: null
    property var trashSnapshotBusy: null
    property var trashResearchBusy: null
    property var companyVectorSidecarStatus: null
    property var companyHubStorage: null
    property var companyVectorBridgeState: null
    property var socialExternalHeaderPhase: null
    property var socialBrowserInspectionBusy: null
    property var gitDiscovery: null
    property var gitRefreshRead: null
    property var gitControlAction: null
    property var gitRepositoryRefresh: null
    property var gitRepositoryAction: null
    property var gitHistoryRefresh: null
    property var gitHistoryDetail: null
    property var gitHistoryDiff: null
    property var gitHistoryQuery: null
    property var gitHistoryReflog: null
    property var gitHistoryAction: null
    property var gitBlameBusy: null
    property var gitChangesRefresh: null
    property var gitChangesPreview: null
    property var gitChangesHunk: null
    property var gitChangesAction: null
    property var gitBranchRefresh: null
    property var gitBranchAction: null
    property var gitSnapshotBusy: null
    property var gitRecoveryBusy: null
    property var gitConflictLoading: null
    property var gitConflictBusy: null
    property var gitTransferPreview: null
    property var gitTransferBusy: null
    property var githubWorkflowRefresh: null
    property var githubWorkflowEvidence: null
    property var githubWorkflowInspector: null
    property var githubWorkflowFactory: null
    property var githubWorkflowAction: null
    property var githubProjectsBusy: null
    property var githubIssuesBusy: null
    property var githubPullsBusy: null
    property var githubRepoProfileBusy: null
    property var githubRepoReviewBusy: null
    property var weatherDossierStorage: null
    property var killEnabled: null
    property var snapshotLoading: null
    property var miniLoading: null
    property var diagnosticBusy: null
    property var diagnosticFaulted: null
    property var archiveBusy: null
    property var workflowBusy: null
    property var memoryBusy: null
    property var memoryWaiting: null
    property var notificationActive: null
    property var notificationHistoryEnabled: null
    property var notificationStorage: null
    property var alarmEnabled: null
    property var alarmRinging: null
    property var alarmStorage: null
    property var todoStorage: null
    property var notesStorage: null
    property var notesAttachmentBusy: null
    property var placeStorage: null
    property var spatialRegistrations: null
    property var favoriteMemberships: null
    property var favoriteDetailMemberships: null
    property var favoriteMonitorMemberships: null
    property var favoriteTaskMemberships: null
    property var hubLayoutIssue: null
    property var connectionsPublicSources: null
    property var connectionsKeyRequired: null
    property var connectionsUnverifiedAccounts: null
    property var knowledgeOutcome: null
    property var soundBusy: null
    property var soundLoaded: null
    // The mapped window survives menu close; history is independent of delegates.
    property var activityBank: null
    property int historyCount: 0
    property double historySequence: 0
    property var selectedEvent: null
    property bool selectionExpired: false
    readonly property double oldestSequence: historyCount ? historySequence-historyCount+1 : 0
    property bool historyView: false
    property bool resourcesView: false
    property var resourceReader: null
    property var telemetryResourceReader: null
    property var knowledgeResourceReader: null
    property var knowledgeLatestReading: null
    property var knowledgeSavedReference: null
    property var systemResourceReader: null
    property var spaceResourceReader: null
    property var spaceLatestReading: null
    property var spaceSavedReference: null
    property var spaceLoading: null
    property var weatherResourceReader: null
    property var weatherLatestReading: null
    property var weatherSavedReference: null
    property var weatherLoading: null
    property var weatherAqiLoading: null
    property var systemLatestReading: null
    property var systemSavedReference: null
    property var systemLoading: null
    property var detailResourceReader: null
    property bool resourceStartSelf: false
    function chooseSubject(id) {
        if (id !== "" && id !== "tomograph-self" && !Catalog.find(id)) return;
        selectedServiceId = id;
        selectHistoryFilter(id === "" || id === "tomograph-self" ? "ALL" : Catalog.evidenceLinks(id).activity || "ALL");
    }
    function chooseMode(mode) {
        historyView = mode === "ACTIVITY";
        resourcesView = mode === "RESOURCES";
    }
    property bool timelineView: true
    function selectHistorySequence(sequence) {
        const event=History.eventAt(activityBank,sequence);
        if(event && History.matches(event,historyFilter)) {
            selectedEvent=event;
            selectionExpired=false;
        }
    }
    property string historyFilter: "ALL"
    readonly property var historyFilters: History.filters()
    function selectHistoryFilter(filter) {
        if (historyFilters.indexOf(filter)<0 || historyFilter===filter) return;
        historyFilter=filter;
        if (selectedEvent && !History.matches(selectedEvent,filter)) selectedEvent=null;
        selectionExpired=false;
    }
    property var selfAccounting: null
    property var selfIntervalBaseline: null
    property var selfIntervalCurrent: null
    readonly property var selfIntervalReport: History.selfInterval(selfIntervalBaseline,selfIntervalCurrent)
    function recordActivity(id, value) {
        if (!activityBank || !selfAccounting) return;
        const startedMs=Date.now();
        let accepted=false;
        try {
            accepted=History.append(activityBank,id,value,startedMs);
            if (accepted) {
                historyCount = activityBank.size;
                historySequence = activityBank.sequence;
                if (selectedEvent && selectedEvent.sequence < oldestSequence) {
                    selectedEvent = null;
                    selectionExpired = true;
                }
            }
        } finally {
            History.accountReport(selfAccounting,accepted,startedMs,Date.now());
        }
    }
    function readSelfAccounting() {
        const startedMs=Date.now();
        const result=History.resourceUsage(activityBank);
        if (!selfAccounting || !result.usage) return result;
        // Include previous completed reads only; no recursive accounting.
        result.usage.observation=History.selfAccountingReport(selfAccounting);
        selfIntervalCurrent={atMs:startedMs,observation:result.usage.observation};
        History.accountRead(selfAccounting,startedMs,Date.now());
        return result;
    }
    function selectHistoryGroup(group) {
        selectedEvent = activityBank ? History.filteredGroup(activityBank, group, historyFilter) : null;
        selectionExpired = false;
    }
    function stepHistory(direction) {
        const event = History.filteredStep(activityBank, selectedEvent ? selectedEvent.sequence : 0, direction, historyFilter);
        if (event) { selectedEvent = event; selectionExpired = false; }
    }
    function selectLatest() {
        selectedEvent = History.filteredStep(activityBank, 0, -1, historyFilter);
        selectionExpired = false;
    }
    Component.onCompleted: {
        Qt.callLater(root.recoverGeometry);
        selfAccounting = History.createSelfAccounting();
        activityBank = History.create();
        recordActivity("voiceState", root.voiceState);
        recordActivity("voiceBusy", root.voiceBusy);
        recordActivity("cherryRuntimeOutcome", root.cherryRuntimeOutcome);
        recordActivity("voiceSessionPhase", root.voiceSessionPhase);
        recordActivity("voiceCoordinatorState", root.voiceCoordinatorState);
        recordActivity("weatherRadioPhase", root.weatherRadioPhase);
        recordActivity("weatherRadioBusy", root.weatherRadioBusy);
        recordActivity("weatherRadioPlayback", root.weatherRadioPlayback);
        recordActivity("applicationAudioLoading", root.applicationAudioLoading);
        recordActivity("connectionsBrokerStatus", root.connectionsBrokerStatus);
        recordActivity("gitJournalState", root.gitJournalState);
        recordActivity("widgetGeometryStorage", root.widgetGeometryStorage);
        recordActivity("swayOutputStatus", root.swayOutputStatus);
        recordActivity("weatherCacheStorage", root.weatherCacheStorage);
        recordActivity("weatherPlaceCacheStorage", root.weatherPlaceCacheStorage);
        recordActivity("weatherHistoryStorage", root.weatherHistoryStorage);
        recordActivity("weatherEventArchiveStorage", root.weatherEventArchiveStorage);
        recordActivity("displaySettingsBusy", root.displaySettingsBusy);
        recordActivity("updateOfferActivity", root.updateOfferActivity);
        recordActivity("taskStartupRoute", root.taskStartupRoute);
        recordActivity("socialIdentityStorage", root.socialIdentityStorage);
        recordActivity("socialAccountStorage", root.socialAccountStorage);
        recordActivity("financeBudgetState", root.financeBudgetState);
        recordActivity("financeMarketState", root.financeMarketState);
        recordActivity("financeCrawlState", root.financeCrawlState);
        recordActivity("financeSecState", root.financeSecState);
        recordActivity("financeSecDocumentState", root.financeSecDocumentState);
        recordActivity("financeSecPriceState", root.financeSecPriceState);
        recordActivity("telemetryNoticeHealth", root.telemetryNoticeHealth);
        recordActivity("appSupportHealth", root.appSupportHealth);
        recordActivity("notificationHistoryHealth", root.notificationHistoryHealth);
        recordActivity("notificationPolicyHealth", root.notificationPolicyHealth);
        recordActivity("notificationFavoritesHealth", root.notificationFavoritesHealth);
        recordActivity("resourceMemoryAlert", root.resourceMemoryAlert);
        recordActivity("resourceStorageAlert", root.resourceStorageAlert);
        recordActivity("hifiCuePhase", root.hifiCuePhase);
        recordActivity("hifiLayoutStorage", root.hifiLayoutStorage);
        recordActivity("hifiDesktopMediaBusy", root.hifiDesktopMediaBusy);
        recordActivity("forestPreferencesStatus", root.forestPreferencesStatus);
        recordActivity("forestInventoryStatus", root.forestInventoryStatus);
        recordActivity("forestResidencyStatus", root.forestResidencyStatus);
        recordActivity("hospitalRuntimeOperating", root.hospitalRuntimeOperating);
        recordActivity("hospitalRuntimeRefreshing", root.hospitalRuntimeRefreshing);
        recordActivity("hospitalRuntimeCancelling", root.hospitalRuntimeCancelling);
        recordActivity("hospitalRuntimeQuickRunning", root.hospitalRuntimeQuickRunning);
        recordActivity("hospitalRuntimeFeedbackRunning", root.hospitalRuntimeFeedbackRunning);
        recordActivity("hospitalDispatchBusy", root.hospitalDispatchBusy);
        recordActivity("hospitalReportLoading", root.hospitalReportLoading);
        recordActivity("hospitalReportCatalogLoading", root.hospitalReportCatalogLoading);
        recordActivity("hospitalAssignmentLoading", root.hospitalAssignmentLoading);
        recordActivity("hospitalAssignmentWriting", root.hospitalAssignmentWriting);
        recordActivity("hospitalAssignmentOrchestrating", root.hospitalAssignmentOrchestrating);
        recordActivity("timeMachineSaveBusy", root.timeMachineSaveBusy);
        recordActivity("timeMachineCaptureBusy", root.timeMachineCaptureBusy);
        recordActivity("timeMachineStoreBusy", root.timeMachineStoreBusy);
        recordActivity("timeMachineResolverBusy", root.timeMachineResolverBusy);
        recordActivity("timeMachineMoveReviewBusy", root.timeMachineMoveReviewBusy);
        recordActivity("timeMachineLocalPreviewBusy", root.timeMachineLocalPreviewBusy);
        recordActivity("timeMachineV2ReviewBusy", root.timeMachineV2ReviewBusy);
        recordActivity("timeMachineConfirmationBusy", root.timeMachineConfirmationBusy);
        recordActivity("timeMachineApplyBusy", root.timeMachineApplyBusy);
        recordActivity("timeMachineAutoRestoreBusy", root.timeMachineAutoRestoreBusy);
        recordActivity("networkWifiLink", root.networkWifiLink);
        recordActivity("networkEthernetLink", root.networkEthernetLink);
        recordActivity("networkInternetPolicy", root.networkInternetPolicy);
        recordActivity("audioOutputPolicy", root.audioOutputPolicy);
        recordActivity("hardwareNameplateBusy", root.hardwareNameplateBusy);
        recordActivity("apolloCordLayoutLoading", root.apolloCordLayoutLoading);
        recordActivity("hifiLibraryPhase", root.hifiLibraryPhase);
        recordActivity("hifiRadioPhase", root.hifiRadioPhase);
        recordActivity("hifiOpticalPhase", root.hifiOpticalPhase);
        recordActivity("hifiOwnedMpdBusy", root.hifiOwnedMpdBusy);
        recordActivity("hifiRadioMpdBusy", root.hifiRadioMpdBusy);
        recordActivity("hifiOpticalMpdBusy", root.hifiOpticalMpdBusy);
        recordActivity("hifiSharedMpdBusy", root.hifiSharedMpdBusy);
        recordActivity("appFileScan", root.appFileScan);
        recordActivity("appFileSearch", root.appFileSearch);
        recordActivity("appRemoteScan", root.appRemoteScan);
        recordActivity("shelfMediaBrowseBusy", root.shelfMediaBrowseBusy);
        recordActivity("shelfFileBrowseBusy", root.shelfFileBrowseBusy);
        recordActivity("shelfFileEditRunning", root.shelfFileEditRunning);
        recordActivity("cameraCommandBusy", root.cameraCommandBusy);
        recordActivity("cameraZoomWebBusy", root.cameraZoomWebBusy);
        recordActivity("trashGioBusy", root.trashGioBusy);
        recordActivity("trashArchiveBusy", root.trashArchiveBusy);
        recordActivity("trashArchiveV2Busy", root.trashArchiveV2Busy);
        recordActivity("trashArchiveChainBusy", root.trashArchiveChainBusy);
        recordActivity("trashSnapshotBusy", root.trashSnapshotBusy);
        recordActivity("trashResearchBusy", root.trashResearchBusy);
        recordActivity("companyVectorSidecarStatus", root.companyVectorSidecarStatus);
        recordActivity("companyHubStorage", root.companyHubStorage);
        recordActivity("companyVectorBridgeState", root.companyVectorBridgeState);
        recordActivity("socialExternalHeaderPhase", root.socialExternalHeaderPhase);
        recordActivity("socialBrowserInspectionBusy", root.socialBrowserInspectionBusy);
        recordActivity("gitDiscovery", root.gitDiscovery);
        recordActivity("gitRefreshRead", root.gitRefreshRead);
        recordActivity("gitControlAction", root.gitControlAction);
        recordActivity("gitRepositoryRefresh", root.gitRepositoryRefresh);
        recordActivity("gitRepositoryAction", root.gitRepositoryAction);
        recordActivity("gitHistoryRefresh", root.gitHistoryRefresh);
        recordActivity("gitHistoryDetail", root.gitHistoryDetail);
        recordActivity("gitHistoryDiff", root.gitHistoryDiff);
        recordActivity("gitHistoryQuery", root.gitHistoryQuery);
        recordActivity("gitHistoryReflog", root.gitHistoryReflog);
        recordActivity("gitHistoryAction", root.gitHistoryAction);
        recordActivity("gitBlameBusy", root.gitBlameBusy);
        recordActivity("gitChangesRefresh", root.gitChangesRefresh);
        recordActivity("gitChangesPreview", root.gitChangesPreview);
        recordActivity("gitChangesHunk", root.gitChangesHunk);
        recordActivity("gitChangesAction", root.gitChangesAction);
        recordActivity("gitBranchRefresh", root.gitBranchRefresh);
        recordActivity("gitBranchAction", root.gitBranchAction);
        recordActivity("gitSnapshotBusy", root.gitSnapshotBusy);
        recordActivity("gitRecoveryBusy", root.gitRecoveryBusy);
        recordActivity("gitConflictLoading", root.gitConflictLoading);
        recordActivity("gitConflictBusy", root.gitConflictBusy);
        recordActivity("gitTransferPreview", root.gitTransferPreview);
        recordActivity("gitTransferBusy", root.gitTransferBusy);
        recordActivity("githubWorkflowRefresh", root.githubWorkflowRefresh);
        recordActivity("githubWorkflowEvidence", root.githubWorkflowEvidence);
        recordActivity("githubWorkflowInspector", root.githubWorkflowInspector);
        recordActivity("githubWorkflowFactory", root.githubWorkflowFactory);
        recordActivity("githubWorkflowAction", root.githubWorkflowAction);
        recordActivity("githubProjectsBusy", root.githubProjectsBusy);
        recordActivity("githubIssuesBusy", root.githubIssuesBusy);
        recordActivity("githubPullsBusy", root.githubPullsBusy);
        recordActivity("githubRepoProfileBusy", root.githubRepoProfileBusy);
        recordActivity("githubRepoReviewBusy", root.githubRepoReviewBusy);
        recordActivity("weatherDossierStorage", root.weatherDossierStorage);
        recordActivity("killEnabled", root.killEnabled);
        recordActivity("snapshotLoading", root.snapshotLoading);
        recordActivity("miniLoading", root.miniLoading);
        recordActivity("diagnosticBusy", root.diagnosticBusy);
        recordActivity("diagnosticFaulted", root.diagnosticFaulted);
        recordActivity("archiveBusy", root.archiveBusy);
        recordActivity("workflowBusy", root.workflowBusy);
        recordActivity("memoryBusy", root.memoryBusy);
        recordActivity("memoryWaiting", root.memoryWaiting);
        recordActivity("notificationActive", root.notificationActive);
        recordActivity("notificationHistoryEnabled", root.notificationHistoryEnabled);
        recordActivity("notificationStorage", root.notificationStorage);
        recordActivity("alarmEnabled", root.alarmEnabled);
        recordActivity("alarmRinging", root.alarmRinging);
        recordActivity("alarmStorage", root.alarmStorage);
        recordActivity("todoStorage", root.todoStorage);
        recordActivity("notesStorage", root.notesStorage);
        recordActivity("notesAttachmentBusy", root.notesAttachmentBusy);
        recordActivity("placeStorage", root.placeStorage);
        recordActivity("spatialRegistrations", root.spatialRegistrations);
        recordActivity("favoriteMemberships", root.favoriteMemberships);
        recordActivity("favoriteDetailMemberships", root.favoriteDetailMemberships);
        recordActivity("favoriteMonitorMemberships", root.favoriteMonitorMemberships);
        recordActivity("favoriteTaskMemberships", root.favoriteTaskMemberships);
        recordActivity("hubLayoutIssue", root.hubLayoutIssue);
        recordActivity("connectionsPublicSources", root.connectionsPublicSources);
        recordActivity("connectionsKeyRequired", root.connectionsKeyRequired);
        recordActivity("connectionsUnverifiedAccounts", root.connectionsUnverifiedAccounts);
        recordActivity("knowledgeOutcome", root.knowledgeOutcome);
        recordActivity("soundBusy", root.soundBusy);
        recordActivity("soundLoaded", root.soundLoaded);
        recordActivity("systemLoading", root.systemLoading);
        recordActivity("spaceLoading",root.spaceLoading);
        recordActivity("weatherLoading",root.weatherLoading);
        recordActivity("weatherAqiLoading",root.weatherAqiLoading);
    }
    onVoiceStateChanged: recordActivity("voiceState", root.voiceState)
    onVoiceBusyChanged: recordActivity("voiceBusy", root.voiceBusy)
    onCherryRuntimeOutcomeChanged: recordActivity("cherryRuntimeOutcome", root.cherryRuntimeOutcome)
    onVoiceSessionPhaseChanged: recordActivity("voiceSessionPhase", root.voiceSessionPhase)
    onVoiceCoordinatorStateChanged: recordActivity("voiceCoordinatorState", root.voiceCoordinatorState)
    onWeatherRadioPhaseChanged: recordActivity("weatherRadioPhase", root.weatherRadioPhase)
    onWeatherRadioBusyChanged: recordActivity("weatherRadioBusy", root.weatherRadioBusy)
    onWeatherRadioPlaybackChanged: recordActivity("weatherRadioPlayback", root.weatherRadioPlayback)
    onApplicationAudioLoadingChanged: recordActivity("applicationAudioLoading", root.applicationAudioLoading)
    onConnectionsBrokerStatusChanged: recordActivity("connectionsBrokerStatus", root.connectionsBrokerStatus)
    onGitJournalStateChanged: recordActivity("gitJournalState", root.gitJournalState)
    onWidgetGeometryStorageChanged: recordActivity("widgetGeometryStorage", root.widgetGeometryStorage)
    onSwayOutputStatusChanged: recordActivity("swayOutputStatus", root.swayOutputStatus)
    onWeatherCacheStorageChanged: recordActivity("weatherCacheStorage", root.weatherCacheStorage)
    onWeatherPlaceCacheStorageChanged: recordActivity("weatherPlaceCacheStorage", root.weatherPlaceCacheStorage)
    onWeatherHistoryStorageChanged: recordActivity("weatherHistoryStorage", root.weatherHistoryStorage)
    onWeatherEventArchiveStorageChanged: recordActivity("weatherEventArchiveStorage", root.weatherEventArchiveStorage)
    onDisplaySettingsBusyChanged: recordActivity("displaySettingsBusy", root.displaySettingsBusy)
    onUpdateOfferActivityChanged: recordActivity("updateOfferActivity", root.updateOfferActivity)
    onTaskStartupRouteChanged: recordActivity("taskStartupRoute", root.taskStartupRoute)
    onSocialIdentityStorageChanged: recordActivity("socialIdentityStorage", root.socialIdentityStorage)
    onSocialAccountStorageChanged: recordActivity("socialAccountStorage", root.socialAccountStorage)
    onFinanceBudgetStateChanged: recordActivity("financeBudgetState", root.financeBudgetState)
    onFinanceMarketStateChanged: recordActivity("financeMarketState", root.financeMarketState)
    onFinanceCrawlStateChanged: recordActivity("financeCrawlState", root.financeCrawlState)
    onFinanceSecStateChanged: recordActivity("financeSecState", root.financeSecState)
    onFinanceSecDocumentStateChanged: recordActivity("financeSecDocumentState", root.financeSecDocumentState)
    onFinanceSecPriceStateChanged: recordActivity("financeSecPriceState", root.financeSecPriceState)
    onTelemetryNoticeHealthChanged: recordActivity("telemetryNoticeHealth", root.telemetryNoticeHealth)
    onAppSupportHealthChanged: recordActivity("appSupportHealth", root.appSupportHealth)
    onNotificationHistoryHealthChanged: recordActivity("notificationHistoryHealth", root.notificationHistoryHealth)
    onNotificationPolicyHealthChanged: recordActivity("notificationPolicyHealth", root.notificationPolicyHealth)
    onNotificationFavoritesHealthChanged: recordActivity("notificationFavoritesHealth", root.notificationFavoritesHealth)
    onResourceMemoryAlertChanged: recordActivity("resourceMemoryAlert", root.resourceMemoryAlert)
    onResourceStorageAlertChanged: recordActivity("resourceStorageAlert", root.resourceStorageAlert)
    onHifiCuePhaseChanged: recordActivity("hifiCuePhase", root.hifiCuePhase)
    onHifiLayoutStorageChanged: recordActivity("hifiLayoutStorage", root.hifiLayoutStorage)
    onHifiDesktopMediaBusyChanged: recordActivity("hifiDesktopMediaBusy", root.hifiDesktopMediaBusy)
    onForestPreferencesStatusChanged: recordActivity("forestPreferencesStatus", root.forestPreferencesStatus)
    onForestInventoryStatusChanged: recordActivity("forestInventoryStatus", root.forestInventoryStatus)
    onForestResidencyStatusChanged: recordActivity("forestResidencyStatus", root.forestResidencyStatus)
    onHospitalRuntimeOperatingChanged: recordActivity("hospitalRuntimeOperating", root.hospitalRuntimeOperating)
    onHospitalRuntimeRefreshingChanged: recordActivity("hospitalRuntimeRefreshing", root.hospitalRuntimeRefreshing)
    onHospitalRuntimeCancellingChanged: recordActivity("hospitalRuntimeCancelling", root.hospitalRuntimeCancelling)
    onHospitalRuntimeQuickRunningChanged: recordActivity("hospitalRuntimeQuickRunning", root.hospitalRuntimeQuickRunning)
    onHospitalRuntimeFeedbackRunningChanged: recordActivity("hospitalRuntimeFeedbackRunning", root.hospitalRuntimeFeedbackRunning)
    onHospitalDispatchBusyChanged: recordActivity("hospitalDispatchBusy", root.hospitalDispatchBusy)
    onHospitalReportLoadingChanged: recordActivity("hospitalReportLoading", root.hospitalReportLoading)
    onHospitalReportCatalogLoadingChanged: recordActivity("hospitalReportCatalogLoading", root.hospitalReportCatalogLoading)
    onHospitalAssignmentLoadingChanged: recordActivity("hospitalAssignmentLoading", root.hospitalAssignmentLoading)
    onHospitalAssignmentWritingChanged: recordActivity("hospitalAssignmentWriting", root.hospitalAssignmentWriting)
    onHospitalAssignmentOrchestratingChanged: recordActivity("hospitalAssignmentOrchestrating", root.hospitalAssignmentOrchestrating)
    onTimeMachineSaveBusyChanged: recordActivity("timeMachineSaveBusy", root.timeMachineSaveBusy)
    onTimeMachineCaptureBusyChanged: recordActivity("timeMachineCaptureBusy", root.timeMachineCaptureBusy)
    onTimeMachineStoreBusyChanged: recordActivity("timeMachineStoreBusy", root.timeMachineStoreBusy)
    onTimeMachineResolverBusyChanged: recordActivity("timeMachineResolverBusy", root.timeMachineResolverBusy)
    onTimeMachineMoveReviewBusyChanged: recordActivity("timeMachineMoveReviewBusy", root.timeMachineMoveReviewBusy)
    onTimeMachineLocalPreviewBusyChanged: recordActivity("timeMachineLocalPreviewBusy", root.timeMachineLocalPreviewBusy)
    onTimeMachineV2ReviewBusyChanged: recordActivity("timeMachineV2ReviewBusy", root.timeMachineV2ReviewBusy)
    onTimeMachineConfirmationBusyChanged: recordActivity("timeMachineConfirmationBusy", root.timeMachineConfirmationBusy)
    onTimeMachineApplyBusyChanged: recordActivity("timeMachineApplyBusy", root.timeMachineApplyBusy)
    onTimeMachineAutoRestoreBusyChanged: recordActivity("timeMachineAutoRestoreBusy", root.timeMachineAutoRestoreBusy)
    onNetworkWifiLinkChanged: recordActivity("networkWifiLink", root.networkWifiLink)
    onNetworkEthernetLinkChanged: recordActivity("networkEthernetLink", root.networkEthernetLink)
    onNetworkInternetPolicyChanged: recordActivity("networkInternetPolicy", root.networkInternetPolicy)
    onAudioOutputPolicyChanged: recordActivity("audioOutputPolicy", root.audioOutputPolicy)
    onHardwareNameplateBusyChanged: recordActivity("hardwareNameplateBusy", root.hardwareNameplateBusy)
    onApolloCordLayoutLoadingChanged: recordActivity("apolloCordLayoutLoading", root.apolloCordLayoutLoading)
    onHifiLibraryPhaseChanged: recordActivity("hifiLibraryPhase", root.hifiLibraryPhase)
    onHifiRadioPhaseChanged: recordActivity("hifiRadioPhase", root.hifiRadioPhase)
    onHifiOpticalPhaseChanged: recordActivity("hifiOpticalPhase", root.hifiOpticalPhase)
    onHifiOwnedMpdBusyChanged: recordActivity("hifiOwnedMpdBusy", root.hifiOwnedMpdBusy)
    onHifiRadioMpdBusyChanged: recordActivity("hifiRadioMpdBusy", root.hifiRadioMpdBusy)
    onHifiOpticalMpdBusyChanged: recordActivity("hifiOpticalMpdBusy", root.hifiOpticalMpdBusy)
    onHifiSharedMpdBusyChanged: recordActivity("hifiSharedMpdBusy", root.hifiSharedMpdBusy)
    onAppFileScanChanged: recordActivity("appFileScan", root.appFileScan)
    onAppFileSearchChanged: recordActivity("appFileSearch", root.appFileSearch)
    onAppRemoteScanChanged: recordActivity("appRemoteScan", root.appRemoteScan)
    onShelfMediaBrowseBusyChanged: recordActivity("shelfMediaBrowseBusy", root.shelfMediaBrowseBusy)
    onShelfFileBrowseBusyChanged: recordActivity("shelfFileBrowseBusy", root.shelfFileBrowseBusy)
    onShelfFileEditRunningChanged: recordActivity("shelfFileEditRunning", root.shelfFileEditRunning)
    onCameraCommandBusyChanged: recordActivity("cameraCommandBusy", root.cameraCommandBusy)
    onCameraZoomWebBusyChanged: recordActivity("cameraZoomWebBusy", root.cameraZoomWebBusy)
    onTrashGioBusyChanged: recordActivity("trashGioBusy", root.trashGioBusy)
    onTrashArchiveBusyChanged: recordActivity("trashArchiveBusy", root.trashArchiveBusy)
    onTrashArchiveV2BusyChanged: recordActivity("trashArchiveV2Busy", root.trashArchiveV2Busy)
    onTrashArchiveChainBusyChanged: recordActivity("trashArchiveChainBusy", root.trashArchiveChainBusy)
    onTrashSnapshotBusyChanged: recordActivity("trashSnapshotBusy", root.trashSnapshotBusy)
    onTrashResearchBusyChanged: recordActivity("trashResearchBusy", root.trashResearchBusy)
    onCompanyVectorSidecarStatusChanged: recordActivity("companyVectorSidecarStatus", root.companyVectorSidecarStatus)
    onCompanyHubStorageChanged: recordActivity("companyHubStorage", root.companyHubStorage)
    onCompanyVectorBridgeStateChanged: recordActivity("companyVectorBridgeState", root.companyVectorBridgeState)
    onSocialExternalHeaderPhaseChanged: recordActivity("socialExternalHeaderPhase", root.socialExternalHeaderPhase)
    onSocialBrowserInspectionBusyChanged: recordActivity("socialBrowserInspectionBusy", root.socialBrowserInspectionBusy)
    onGitDiscoveryChanged: recordActivity("gitDiscovery", root.gitDiscovery)
    onGitRefreshReadChanged: recordActivity("gitRefreshRead", root.gitRefreshRead)
    onGitControlActionChanged: recordActivity("gitControlAction", root.gitControlAction)
    onGitRepositoryRefreshChanged: recordActivity("gitRepositoryRefresh", root.gitRepositoryRefresh)
    onGitRepositoryActionChanged: recordActivity("gitRepositoryAction", root.gitRepositoryAction)
    onGitHistoryRefreshChanged: recordActivity("gitHistoryRefresh", root.gitHistoryRefresh)
    onGitHistoryDetailChanged: recordActivity("gitHistoryDetail", root.gitHistoryDetail)
    onGitHistoryDiffChanged: recordActivity("gitHistoryDiff", root.gitHistoryDiff)
    onGitHistoryQueryChanged: recordActivity("gitHistoryQuery", root.gitHistoryQuery)
    onGitHistoryReflogChanged: recordActivity("gitHistoryReflog", root.gitHistoryReflog)
    onGitHistoryActionChanged: recordActivity("gitHistoryAction", root.gitHistoryAction)
    onGitBlameBusyChanged: recordActivity("gitBlameBusy", root.gitBlameBusy)
    onGitChangesRefreshChanged: recordActivity("gitChangesRefresh", root.gitChangesRefresh)
    onGitChangesPreviewChanged: recordActivity("gitChangesPreview", root.gitChangesPreview)
    onGitChangesHunkChanged: recordActivity("gitChangesHunk", root.gitChangesHunk)
    onGitChangesActionChanged: recordActivity("gitChangesAction", root.gitChangesAction)
    onGitBranchRefreshChanged: recordActivity("gitBranchRefresh", root.gitBranchRefresh)
    onGitBranchActionChanged: recordActivity("gitBranchAction", root.gitBranchAction)
    onGitSnapshotBusyChanged: recordActivity("gitSnapshotBusy", root.gitSnapshotBusy)
    onGitRecoveryBusyChanged: recordActivity("gitRecoveryBusy", root.gitRecoveryBusy)
    onGitConflictLoadingChanged: recordActivity("gitConflictLoading", root.gitConflictLoading)
    onGitConflictBusyChanged: recordActivity("gitConflictBusy", root.gitConflictBusy)
    onGitTransferPreviewChanged: recordActivity("gitTransferPreview", root.gitTransferPreview)
    onGitTransferBusyChanged: recordActivity("gitTransferBusy", root.gitTransferBusy)
    onGithubWorkflowRefreshChanged: recordActivity("githubWorkflowRefresh", root.githubWorkflowRefresh)
    onGithubWorkflowEvidenceChanged: recordActivity("githubWorkflowEvidence", root.githubWorkflowEvidence)
    onGithubWorkflowInspectorChanged: recordActivity("githubWorkflowInspector", root.githubWorkflowInspector)
    onGithubWorkflowFactoryChanged: recordActivity("githubWorkflowFactory", root.githubWorkflowFactory)
    onGithubWorkflowActionChanged: recordActivity("githubWorkflowAction", root.githubWorkflowAction)
    onGithubProjectsBusyChanged: recordActivity("githubProjectsBusy", root.githubProjectsBusy)
    onGithubIssuesBusyChanged: recordActivity("githubIssuesBusy", root.githubIssuesBusy)
    onGithubPullsBusyChanged: recordActivity("githubPullsBusy", root.githubPullsBusy)
    onGithubRepoProfileBusyChanged: recordActivity("githubRepoProfileBusy", root.githubRepoProfileBusy)
    onGithubRepoReviewBusyChanged: recordActivity("githubRepoReviewBusy", root.githubRepoReviewBusy)
    onWeatherDossierStorageChanged: recordActivity("weatherDossierStorage", root.weatherDossierStorage)
    onKillEnabledChanged: recordActivity("killEnabled", root.killEnabled)
    onSnapshotLoadingChanged: recordActivity("snapshotLoading", root.snapshotLoading)
    onMiniLoadingChanged: recordActivity("miniLoading", root.miniLoading)
    onDiagnosticBusyChanged: recordActivity("diagnosticBusy", root.diagnosticBusy)
    onDiagnosticFaultedChanged: recordActivity("diagnosticFaulted", root.diagnosticFaulted)
    onArchiveBusyChanged: recordActivity("archiveBusy", root.archiveBusy)
    onWorkflowBusyChanged: recordActivity("workflowBusy", root.workflowBusy)
    onMemoryBusyChanged: recordActivity("memoryBusy", root.memoryBusy)
    onMemoryWaitingChanged: recordActivity("memoryWaiting", root.memoryWaiting)
    onNotificationActiveChanged: recordActivity("notificationActive", root.notificationActive)
    onNotificationHistoryEnabledChanged: recordActivity("notificationHistoryEnabled", root.notificationHistoryEnabled)
    onNotificationStorageChanged: recordActivity("notificationStorage", root.notificationStorage)
    onAlarmEnabledChanged: recordActivity("alarmEnabled", root.alarmEnabled)
    onAlarmRingingChanged: recordActivity("alarmRinging", root.alarmRinging)
    onAlarmStorageChanged: recordActivity("alarmStorage", root.alarmStorage)
    onTodoStorageChanged: recordActivity("todoStorage", root.todoStorage)
    onNotesStorageChanged: recordActivity("notesStorage", root.notesStorage)
    onNotesAttachmentBusyChanged: recordActivity("notesAttachmentBusy", root.notesAttachmentBusy)
    onPlaceStorageChanged: recordActivity("placeStorage", root.placeStorage)
    onSpatialRegistrationsChanged: recordActivity("spatialRegistrations", root.spatialRegistrations)
    onFavoriteMembershipsChanged: recordActivity("favoriteMemberships", root.favoriteMemberships)
    onFavoriteDetailMembershipsChanged: recordActivity("favoriteDetailMemberships", root.favoriteDetailMemberships)
    onFavoriteMonitorMembershipsChanged: recordActivity("favoriteMonitorMemberships", root.favoriteMonitorMemberships)
    onFavoriteTaskMembershipsChanged: recordActivity("favoriteTaskMemberships", root.favoriteTaskMemberships)
    onHubLayoutIssueChanged: recordActivity("hubLayoutIssue", root.hubLayoutIssue)
    onConnectionsPublicSourcesChanged: recordActivity("connectionsPublicSources", root.connectionsPublicSources)
    onConnectionsKeyRequiredChanged: recordActivity("connectionsKeyRequired", root.connectionsKeyRequired)
    onConnectionsUnverifiedAccountsChanged: recordActivity("connectionsUnverifiedAccounts", root.connectionsUnverifiedAccounts)
    onKnowledgeOutcomeChanged: recordActivity("knowledgeOutcome", root.knowledgeOutcome)
    onSoundBusyChanged: recordActivity("soundBusy", root.soundBusy)
    onSoundLoadedChanged: recordActivity("soundLoaded", root.soundLoaded)
    onSystemLoadingChanged: recordActivity("systemLoading",root.systemLoading)
    onSpaceLoadingChanged: recordActivity("spaceLoading",root.spaceLoading)
    onWeatherLoadingChanged: recordActivity("weatherLoading",root.weatherLoading)
    onWeatherAqiLoadingChanged: recordActivity("weatherAqiLoading",root.weatherAqiLoading)
    property string selectedServiceId: ""
    readonly property var selectedService: Catalog.find(selectedServiceId)
    readonly property var subjectRows: [{id:"",label:"ALL SERVICES"},{id:"tomograph-self",label:"TOMOGRAPH"}].concat(catalogRows)
    readonly property string subjectLabel: selectedService ? selectedService.label : selectedServiceId === "tomograph-self" ? "TOMOGRAPH" : "ALL SERVICES"
    function observationText(modelData) {
        const added = Observation.instrumentObservation(modelData.id, root.cherryRuntimeOutcome,
            root.voiceSessionPhase, root.voiceCoordinatorState, root.weatherRadioPhase,
            root.weatherRadioBusy, root.weatherRadioPlayback, root.applicationAudioLoading)
            || Observation.infrastructureObservation(modelData.id, root.connectionsBrokerStatus,
                root.gitJournalState, root.widgetGeometryStorage, root.swayOutputStatus)
            || Observation.weatherStorageObservation(modelData.id, root.weatherCacheStorage,
                root.weatherPlaceCacheStorage, root.weatherHistoryStorage, root.weatherEventArchiveStorage, root.weatherDossierStorage)
            || Observation.additionalOwnerObservation(modelData.id, {
                forestPreferencesStatus: root.forestPreferencesStatus,
                forestInventoryStatus: root.forestInventoryStatus,
                forestResidencyStatus: root.forestResidencyStatus,
                displaySettingsBusy: root.displaySettingsBusy,
                updateOfferActivity: root.updateOfferActivity,
                taskStartupRoute: root.taskStartupRoute,
                socialIdentityStorage: root.socialIdentityStorage,
                socialAccountStorage: root.socialAccountStorage,
                financeBudgetState: root.financeBudgetState,
                financeMarketState: root.financeMarketState,
                financeCrawlState: root.financeCrawlState,
                financeSecState: root.financeSecState,
                financeSecDocumentState: root.financeSecDocumentState,
                financeSecPriceState: root.financeSecPriceState,
            })
            || Observation.policyMediaObservation(modelData.id, {
                telemetryNoticeHealth: root.telemetryNoticeHealth,
                appSupportHealth: root.appSupportHealth,
                notificationHistoryHealth: root.notificationHistoryHealth,
                notificationPolicyHealth: root.notificationPolicyHealth,
                notificationFavoritesHealth: root.notificationFavoritesHealth,
                resourceMemoryAlert: root.resourceMemoryAlert,
                resourceStorageAlert: root.resourceStorageAlert,
                hifiCuePhase: root.hifiCuePhase,
                hifiLayoutStorage: root.hifiLayoutStorage,
                hifiDesktopMediaBusy: root.hifiDesktopMediaBusy,
            })
            || Observation.workflowOwnerObservation(modelData.id, {
                hospitalRuntimeOperating: root.hospitalRuntimeOperating,
                hospitalRuntimeRefreshing: root.hospitalRuntimeRefreshing,
                hospitalRuntimeCancelling: root.hospitalRuntimeCancelling,
                hospitalRuntimeQuickRunning: root.hospitalRuntimeQuickRunning,
                hospitalRuntimeFeedbackRunning: root.hospitalRuntimeFeedbackRunning,
                hospitalDispatchBusy: root.hospitalDispatchBusy,
                hospitalReportLoading: root.hospitalReportLoading,
                hospitalReportCatalogLoading: root.hospitalReportCatalogLoading,
                hospitalAssignmentLoading: root.hospitalAssignmentLoading,
                hospitalAssignmentWriting: root.hospitalAssignmentWriting,
                hospitalAssignmentOrchestrating: root.hospitalAssignmentOrchestrating,
                timeMachineSaveBusy: root.timeMachineSaveBusy,
                timeMachineCaptureBusy: root.timeMachineCaptureBusy,
                timeMachineStoreBusy: root.timeMachineStoreBusy,
                timeMachineResolverBusy: root.timeMachineResolverBusy,
                timeMachineMoveReviewBusy: root.timeMachineMoveReviewBusy,
                timeMachineLocalPreviewBusy: root.timeMachineLocalPreviewBusy,
                timeMachineV2ReviewBusy: root.timeMachineV2ReviewBusy,
                timeMachineConfirmationBusy: root.timeMachineConfirmationBusy,
                timeMachineApplyBusy: root.timeMachineApplyBusy,
                timeMachineAutoRestoreBusy: root.timeMachineAutoRestoreBusy,
            })
            || Observation.connectivityMediaObservation(modelData.id, {
                networkWifiLink: root.networkWifiLink,
                networkEthernetLink: root.networkEthernetLink,
                networkInternetPolicy: root.networkInternetPolicy,
                audioOutputPolicy: root.audioOutputPolicy,
                hardwareNameplateBusy: root.hardwareNameplateBusy,
                apolloCordLayoutLoading: root.apolloCordLayoutLoading,
                hifiLibraryPhase: root.hifiLibraryPhase,
                hifiRadioPhase: root.hifiRadioPhase,
                hifiOpticalPhase: root.hifiOpticalPhase,
                hifiOwnedMpdBusy: root.hifiOwnedMpdBusy,
                hifiRadioMpdBusy: root.hifiRadioMpdBusy,
                hifiOpticalMpdBusy: root.hifiOpticalMpdBusy,
                hifiSharedMpdBusy: root.hifiSharedMpdBusy,
            })
            || Observation.workspaceOwnerObservation(modelData.id, {
                appFileScan: root.appFileScan,
                appFileSearch: root.appFileSearch,
                appRemoteScan: root.appRemoteScan,
                shelfMediaBrowseBusy: root.shelfMediaBrowseBusy,
                shelfFileBrowseBusy: root.shelfFileBrowseBusy,
                shelfFileEditRunning: root.shelfFileEditRunning,
                cameraCommandBusy: root.cameraCommandBusy,
                cameraZoomWebBusy: root.cameraZoomWebBusy,
                trashGioBusy: root.trashGioBusy,
                trashArchiveBusy: root.trashArchiveBusy,
                trashArchiveV2Busy: root.trashArchiveV2Busy,
                trashArchiveChainBusy: root.trashArchiveChainBusy,
                trashSnapshotBusy: root.trashSnapshotBusy,
                trashResearchBusy: root.trashResearchBusy,
                companyVectorSidecarStatus: root.companyVectorSidecarStatus,
                companyHubStorage: root.companyHubStorage,
                companyVectorBridgeState: root.companyVectorBridgeState,
                socialExternalHeaderPhase: root.socialExternalHeaderPhase,
                socialBrowserInspectionBusy: root.socialBrowserInspectionBusy,
            })
            || Observation.gitOwnerObservation(modelData.id, {
                gitDiscovery: root.gitDiscovery,
                gitRefreshRead: root.gitRefreshRead,
                gitControlAction: root.gitControlAction,
                gitRepositoryRefresh: root.gitRepositoryRefresh,
                gitRepositoryAction: root.gitRepositoryAction,
                gitHistoryRefresh: root.gitHistoryRefresh,
                gitHistoryDetail: root.gitHistoryDetail,
                gitHistoryDiff: root.gitHistoryDiff,
                gitHistoryQuery: root.gitHistoryQuery,
                gitHistoryReflog: root.gitHistoryReflog,
                gitHistoryAction: root.gitHistoryAction,
                gitBlameBusy: root.gitBlameBusy,
                gitChangesRefresh: root.gitChangesRefresh,
                gitChangesPreview: root.gitChangesPreview,
                gitChangesHunk: root.gitChangesHunk,
                gitChangesAction: root.gitChangesAction,
                gitBranchRefresh: root.gitBranchRefresh,
                gitBranchAction: root.gitBranchAction,
                gitSnapshotBusy: root.gitSnapshotBusy,
                gitRecoveryBusy: root.gitRecoveryBusy,
                gitConflictLoading: root.gitConflictLoading,
                gitConflictBusy: root.gitConflictBusy,
                gitTransferPreview: root.gitTransferPreview,
                gitTransferBusy: root.gitTransferBusy,
                githubWorkflowRefresh: root.githubWorkflowRefresh,
                githubWorkflowEvidence: root.githubWorkflowEvidence,
                githubWorkflowInspector: root.githubWorkflowInspector,
                githubWorkflowFactory: root.githubWorkflowFactory,
                githubWorkflowAction: root.githubWorkflowAction,
                githubProjectsBusy: root.githubProjectsBusy,
                githubIssuesBusy: root.githubIssuesBusy,
                githubPullsBusy: root.githubPullsBusy,
                githubRepoProfileBusy: root.githubRepoProfileBusy,
                githubRepoReviewBusy: root.githubRepoReviewBusy,
            });
        if (modelData.id === "forest-capacity-diagnostic") {
            const report = root.forestCapacityReport;
            return (report ? "INSTANCE // FOREST DIAGNOSTIC OWNER" : "INSTANCE // UNKNOWN")
                + "\n" + CapacityPolicy.passiveReadout(report).join("\n") + "\nHEALTH // UNKNOWN";
        }
        if (added) return "INSTANCE // " + added.instance + "\nACTIVITY // " + added.activity + "\nHEALTH // " + added.health;
        if(modelData.id==="space-service" && typeof root.spaceLoading==="boolean") return "INSTANCE // SHARED OWNER CONNECTED\nACTIVITY // "+(root.spaceLoading?"ACQUISITION IN PROGRESS":"NO ACQUISITION REPORTED")+"\nHEALTH // UNKNOWN";
        if(modelData.id==="weather-service" && typeof root.weatherLoading==="boolean" && typeof root.weatherAqiLoading==="boolean") return "INSTANCE // SHARED OWNER CONNECTED\nACTIVITY // "+(root.weatherLoading?"WEATHER ACQUIRING":"WEATHER NOT ACQUIRING")+" / "+(root.weatherAqiLoading?"AQI ACQUIRING":"AQI NOT ACQUIRING")+"\nHEALTH // UNKNOWN";
        if(modelData.id==="system-telemetry" && typeof root.systemLoading==="boolean") return "INSTANCE // SHARED OWNER CONNECTED\nACTIVITY // "+(root.systemLoading?"ACQUISITION IN PROGRESS":"NO ACQUISITION REPORTED")+"\nHEALTH // UNKNOWN";
        return Observation.describe(modelData.id, root.voiceState, root.voiceBusy, root.killEnabled, root.snapshotLoading, root.miniLoading, root.diagnosticBusy, root.diagnosticFaulted, root.archiveBusy, root.workflowBusy, root.memoryBusy, root.memoryWaiting, root.notificationActive, root.notificationHistoryEnabled, root.notificationStorage, root.alarmEnabled, root.alarmRinging, root.alarmStorage, root.todoStorage, root.notesStorage, root.notesAttachmentBusy, root.placeStorage, root.spatialRegistrations, root.favoriteMemberships, root.favoriteDetailMemberships, root.favoriteMonitorMemberships, root.favoriteTaskMemberships, root.hubLayoutIssue, root.connectionsPublicSources, root.connectionsKeyRequired, root.connectionsUnverifiedAccounts, root.soundBusy, root.soundLoaded, root.knowledgeOutcome);
    }
    property color frameColor: Colors.cyan
    anchors { bottom: true; left: true }
    margins { bottom: root.effectiveBottom; left: root.effectiveLeft }
    implicitWidth: Math.max(1, Math.min(targetWidth, screen ? viewportWidth - 30 : 560))
    implicitHeight: Math.max(1, Math.min(targetHeight, screen ? viewportHeight - 165 : 460))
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
        anchors.fill: parent
        anchors.margins: 10
        visible: root.menuOpen
        fillColor: Colors.black
        borderColor: root.frameColor
        borderWidth: 1
        clipContent: true
        managed: true
        widgetName: "TOMOGRAPH"
        soulExplanation: "Read-only source inventory, activity history and resource evidence. Closing the window does not stop monitored services."
        prismExplanation: "Cyan identifies the observation chassis; state colors describe individual evidence, not control authority."
        currentSize: root.chassisLevel
        tesseractResizeParent: true
        tesseractResizeProgress: root.sizeTick
        tesseractResizeStops: root.sizeStops
        onManagedResizeProgressRequested: tick => root.requestSizeTick(tick)
        sizeOptions: ChassisPolicy.levels.map(level => ({id: level, label: level === "fullscreen" ? "FULL" : level.toUpperCase()}))
        positionSupported: true
        geometryOutputName: root.screen ? root.screen.name : ""
        geometryOutput: root.positionOutput
        geometryArea: root.positionArea
        geometryFootprint: root.positionFootprint
        managedTitlePosition: ({left:root.effectiveLeft,bottom:root.effectiveBottom})
        managedTitleDragObjectName: "tomographPositionDrag"
        managedTitleDragSubmit: (operation,args)=>operation==="move"?root.requestPosition(args.output,args.x,args.y):operation==="reset"?root.resetPosition():false
        positionCustom: root.requestedPosition !== null
        positionReadout: root.manualPositionActive ? "CUSTOM" : "DOCK DEFAULT"
        lockSupported: true
        positionLocked: root.positionLocked
        dimensionLocked: root.dimensionLocked
        // Persistence and startup respawn await explicit store enrollment.
        onManagedSizeRequested: level => root.requestChassisLevel(level)
        onManagedPositionRequested: (output,x,y) => root.requestPosition(output,x,y)
        onManagedPositionResetRequested: root.resetPosition()
        onManagedLocksRequested: (lockPosition,lockDimensions) => root.requestLocks(lockPosition,lockDimensions)
        geometryReady: root.geometryReady
        lifecycleSupported: true
        keepOpen: root.keepOpen
        startupReopen: root.startupReopen
        persistenceSupported: !!root.geometryStore
        persistenceAvailable: root.geometrySaveAvailable
        persistenceDeferred: root.geometryDeferred
        persistenceReadout: root.geometryStorageReadout
        onManagedLifecycleRequested: (keep,reopen) => root.setLifecyclePreferences(keep,reopen)
        onManagedGeometrySaveRequested: replaceOtherOutput => root.saveGeometry(replaceOtherOutput)
        onManagedCloseRequested: root.requestClose(true)
        // Material prototype only: preserve the existing managed header,
        // mode geometry and screen panes. The deck sits behind all controls.
        PlasticTopDeck {
            id: plasticTop
            objectName: "tomographPlasticTop"
            parent: panel.contentItem
            x: 1
            y: 1
            width: Math.max(0, parent.width - 2)
            height: Math.max(0, Math.min(parent.height - 2,
                panel.managedBodyTop + modeRail.y + modeRail.height + 4 - y))
            railX: tomographBody.x + (panel.managedBodyHost ? panel.managedBodyHost.x : 0) + modeRail.x - x
            railY: panel.managedBodyTop + tomographBody.y + modeRail.y - y
            railWidth: modeRail.width
            railHeight: modeRail.height
            visible: root.menuOpen && !!panel.managedBodyHost
            z: -1
        }
        managedBodyItem: tomographBody
        Item {
            id: tomographBody
            parent: panel.managedBodyHost
            anchors.fill: parent
            clip: true
            readonly property bool wideLayout: width >= 900
            Row {
                id: modeRail
                anchors.top: parent.top
                width: Math.min(parent.width, tomographBody.wideLayout ? 660 : 480)
                height: tomographBody.wideLayout ? 58 : 48
                spacing: 5
                Repeater {
                    model: [{label:"OVERVIEW",icon:"▣"},{label:"ACTIVITY",icon:"∿"},{label:"RESOURCES",icon:"▤"}]
                    delegate: ModeButton {
                        required property var modelData
                        width: Math.max(0,(modeRail.width-10)/3)
                        height: modeRail.height
                        iconFontSize: tomographBody.wideLayout ? 22 : 17
                        labelFontSize: tomographBody.wideLayout ? 15 : 11
                        iconText: modelData.icon
                        labelText: modelData.label
                        idleFillColor: plasticTop.plastic
                        selected: modelData.label === (root.historyView ? "ACTIVITY" : root.resourcesView ? "RESOURCES" : "OVERVIEW")
                        onTriggered: root.chooseMode(modelData.label)
                    }
                }
            }
            SectionFrame {
                id: subjectPane
                anchors.top: modeRail.bottom
                anchors.topMargin: 6
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                width: tomographBody.wideLayout ? Math.min(280,Math.floor(parent.width*0.25)) : Math.min(176,Math.floor(parent.width*0.35))
                borderColor: Colors.magenta
                fillColor: Colors.black
                inset: 5
                clipContent: true
                GohuText {
                    id: subjectHeader
                    width: parent.width
                    height: 20
                    text: "SUBJECTS ("+root.catalogRows.length+")"
                    color: Colors.magenta
                    font.pixelSize: 12
                }
                NeonScrollPaneV2 {
                    anchors.top: subjectHeader.bottom
                    anchors.bottom: parent.bottom
                    width: parent.width
                    contentExtent: subjectList.implicitHeight
                    Column {
                        id: subjectList
                        width: Math.max(0,parent.width-22)
                        spacing: 4
                        Repeater {
                            model: root.menuOpen ? root.subjectRows : []
                            delegate: ActionButton {
                                required property var modelData
                                width: subjectList.width
                                height: tomographBody.wideLayout ? 44 : 34
                                labelPixelSize: tomographBody.wideLayout ? 15 : 11
                                label: modelData.label
                                accentColor: Colors.magenta
                                selected: root.selectedServiceId === modelData.id
                                acceptedButtons: Qt.LeftButton
                                onLeftClicked: root.chooseSubject(modelData.id)
                            }
                        }
                    }
                }
            }
            SectionFrame {
                id: instrumentPane
                anchors.top: subjectPane.top
                anchors.bottom: parent.bottom
                anchors.left: subjectPane.right
                anchors.leftMargin: 6
                anchors.right: parent.right
                borderColor: Colors.cyan
                fillColor: Colors.black
                inset: 6
                clipContent: true
                GohuText {
                    id: instrumentTitle
                    width: parent.width
                    height: tomographBody.wideLayout ? 32 : 24
                    text: root.subjectLabel.toUpperCase()
                    color: Colors.cyan
                    font.pixelSize: tomographBody.wideLayout ? 19 : 13
                    elide: Text.ElideRight
                }
                Rectangle {
                    id: instrumentDivider
                    anchors.top: instrumentTitle.bottom
                    width: parent.width
                    height: 1
                    color: Colors.cyan
                }
                Item {
                    anchors.top: instrumentDivider.bottom
                    anchors.topMargin: 5
                    anchors.bottom: parent.bottom
                    width: parent.width
                    clip: true
                    Loader {
                        anchors.fill: parent
                        active: root.menuOpen && root.resourcesView && (root.selectedServiceId === "kill-store" || root.selectedServiceId === "tomograph-self")
                        visible: active
                        sourceComponent: TomographResourcePane {
                            reader: root.resourceReader
                            detailReader: root.detailResourceReader
                            selfView: root.selectedServiceId === "tomograph-self"
                            subjectLocked: true
                            selfReader: function() { return root.readSelfAccounting(); }
                            selfIntervalReport: root.selfIntervalReport
                            selfComparisonRows: History.selfComparisonReadings(root.selfIntervalBaseline,root.selfIntervalCurrent)
                            selfLatestTime: root.selfIntervalCurrent ? new Date(root.selfIntervalCurrent.atMs).toLocaleTimeString() : ""
                            selfBaselineTime: root.selfIntervalBaseline ? new Date(root.selfIntervalBaseline.atMs).toLocaleTimeString() : ""
                            selfCanSetBaseline: !!root.selfIntervalCurrent
                            onSelfBaselineRequested: root.selfIntervalBaseline=root.selfIntervalCurrent
                            onSelfBaselineCleared: root.selfIntervalBaseline=null
                        }
                    }
                    Loader {
                        anchors.fill: parent
                        active: root.menuOpen && root.resourcesView && root.selectedServiceId === "process-telemetry"
                        visible: active
                        sourceComponent: TomographTelemetryResourcePane { reader: root.telemetryResourceReader }
                    }
                    Loader {
                        anchors.fill: parent
                        active: root.menuOpen && root.resourcesView && root.selectedServiceId === "knowledge-execution"
                        visible: active
                        sourceComponent: TomographKnowledgeResourcePane {
                            reader: root.knowledgeResourceReader
                            latestReading: root.knowledgeLatestReading
                            savedReference: root.knowledgeSavedReference
                            onCaptured: snapshot => root.knowledgeLatestReading=snapshot
                            onBaselineRequested: root.knowledgeSavedReference=root.knowledgeLatestReading
                            onClearRequested: root.knowledgeSavedReference=null
                        }
                    }
                    Loader {
                        anchors.fill: parent
                        active: root.menuOpen && root.resourcesView && root.selectedServiceId === "system-telemetry"
                        visible: active
                        sourceComponent: TomographSystemResourcePane {
                            reader: root.systemResourceReader
                            latestReading: root.systemLatestReading
                            savedReference: root.systemSavedReference
                            onCaptured: snapshot => root.systemLatestReading=snapshot
                            onBaselineRequested: root.systemSavedReference=root.systemLatestReading
                            onClearRequested: root.systemSavedReference=null
                        }
                    }
                    Loader {
                        anchors.fill: parent
                        active: root.menuOpen && root.resourcesView && root.selectedServiceId === "weather-service"
                        visible: active
                        sourceComponent: TomographWeatherResourcePane {
                            reader: root.weatherResourceReader
                            latestReading: root.weatherLatestReading
                            savedReference: root.weatherSavedReference
                            onCaptured: snapshot => root.weatherLatestReading=snapshot
                            onBaselineRequested: root.weatherSavedReference=root.weatherLatestReading
                            onClearRequested: root.weatherSavedReference=null
                        }
                    }
                    Loader {
                        anchors.fill: parent
                        active: root.menuOpen && root.resourcesView && root.selectedServiceId === "space-service"
                        visible: active
                        sourceComponent: TomographWeatherResourcePane {
                            spaceView: true
                            reader: root.spaceResourceReader
                            latestReading: root.spaceLatestReading
                            savedReference: root.spaceSavedReference
                            onCaptured: snapshot => root.spaceLatestReading=snapshot
                            onBaselineRequested: root.spaceSavedReference=root.spaceLatestReading
                            onClearRequested: root.spaceSavedReference=null
                        }
                    }
                    GohuText {
                        width: parent.width
                        visible: root.resourcesView && root.selectedServiceId !== "knowledge-execution" && root.selectedServiceId !== "space-service" && root.selectedServiceId !== "weather-service" && root.selectedServiceId !== "system-telemetry" && root.selectedServiceId !== "kill-store" && root.selectedServiceId !== "tomograph-self" && root.selectedServiceId !== "process-telemetry"
                        text: root.selectedServiceId === "" ? "Select a subject with resource accounting: Kill Store, Process Telemetry, System Telemetry, Weather Service, Space Weather, Knowledge Execution or Tomograph." : "Resource measurements have not been connected for this subject. This does not mean the service uses no resources."
                        color: Colors.white
                        wrapMode: Text.Wrap
                    }
            Loader {
                width: parent.width
                height: parent.height
                active: root.menuOpen && root.historyView
                visible: active
                sourceComponent: Component {
                    Column {
                        id: activityPage
                        spacing: 4
                        // Sequence is the explicit invalidation signal for the mutable ring.
                        readonly property var summary: {
                            const revision = root.historySequence;
                            return History.filterSummary(root.activityBank, root.historyFilter);
                        }
                        Row {
                            width: parent.width
                            height: 26
                            spacing: 4
                            ActionButton {
                                width: (parent.width-4)/2; height: 26
                                label: "DIAL"
                                selected: !root.timelineView
                                accentColor: Colors.cyan
                                acceptedButtons: Qt.LeftButton
                                onLeftClicked: root.timelineView=false
                            }
                            ActionButton {
                                width: (parent.width-4)/2; height: 26
                                label: "TIMELINE"
                                selected: root.timelineView
                                accentColor: Colors.cyan
                                acceptedButtons: Qt.LeftButton
                                onLeftClicked: root.timelineView=true
                            }
                        }
                        Loader {
                            anchors.horizontalCenter: parent.horizontalCenter
                            active: !root.timelineView
                            visible: active
                            width: Math.max(0,Math.min(parent.width,parent.height-110))
                            height: width
                            sourceComponent: TomographActivityDial {
                                count: root.historyCount
                                matchingCount: activityPage.summary.count
                                matchingGroups: activityPage.summary.groups
                                filterLabel: root.historyFilter
                                sequence: root.historySequence
                                selectedSequence: root.selectedEvent ? root.selectedEvent.sequence : 0
                                onSlotGroupRequested: function(group) { root.selectHistoryGroup(group) }
                            }
                        }
                        Loader {
                            active: root.timelineView
                            visible: active
                            width: parent.width
                            height: Math.max(0,parent.height-110)
                            sourceComponent: TomographActivityTimeline {
                                bank: root.activityBank
                                presentationAccounting: root.selfAccounting
                                revision: root.historySequence
                                filter: root.historyFilter
                                selectedSequence: root.selectedEvent ? root.selectedEvent.sequence : 0
                                onEventRequested: function(sequence) { root.selectHistorySequence(sequence) }
                            }
                        }
                        Row {
                            width: parent.width
                            height: 28
                            spacing: 4
                            ActionButton {
                                width: Math.min(36,parent.width*0.18); height: 28
                                label: "<"
                                accentColor: Colors.yellow
                                enabled: activityPage.summary.count > 0 && (!root.selectedEvent || root.selectedEvent.sequence > activityPage.summary.first)
                                onLeftClicked: root.stepHistory(-1)
                            }
                            GohuText {
                                width: Math.max(0,parent.width-2*Math.min(36,parent.width*0.18)-Math.min(64,parent.width*0.30)-12)
                                height: 28
                                text: root.selectedEvent ? "#" + root.selectedEvent.sequence : "--"
                                color: Colors.yellow
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                font.pixelSize: 12
                            }
                            ActionButton {
                                width: Math.min(36,parent.width*0.18); height: 28
                                label: ">"
                                accentColor: Colors.yellow
                                enabled: activityPage.summary.count > 0 && (!root.selectedEvent || root.selectedEvent.sequence < activityPage.summary.last)
                                onLeftClicked: root.stepHistory(1)
                            }
                            ActionButton {
                                width: Math.min(64,parent.width*0.30); height: 28
                                label: "LATEST"
                                accentColor: Colors.cyan
                                enabled: activityPage.summary.count > 0
                                onLeftClicked: root.selectLatest()
                            }
                        }
                        GohuText {
                            width: parent.width
                            wrapMode: Text.Wrap
                            textFormat: Text.PlainText
                            color: Colors.white
                            font.pixelSize: 11
                            text: root.selectedEvent ? "#" + root.selectedEvent.sequence + " // " + root.selectedEvent.id + " = " + root.selectedEvent.value
                                + "\n" + new Date(root.selectedEvent.atMs).toLocaleTimeString() + (root.selectedEvent.initial ? " // INITIAL" : " // CHANGE")
                                : root.selectionExpired ? "EVENT OVERWRITTEN // SELECT ANOTHER" : activityPage.summary.count===0 ? "NO MATCHING EVENTS" : root.timelineView ? "SELECT A REPORT MARK" : "SELECT A SEGMENT // 4 SLOTS PER GROUP"
                        }
                    }
                }
            }

                    Loader {
                        anchors.fill: parent
                        active: root.menuOpen && !root.historyView && !root.resourcesView
                        visible: active
                        sourceComponent: TomographSubjectOverview {
                            selectedTextDraftHandoff: function(destination, text) {
                                return SelectedTextDraftRouter.request(destination, text);
                            }
                            subjectId: root.selectedServiceId
                            subject: root.selectedService
                            catalog: root.catalogRows
                            observationText: root.selectedService ? root.observationText(root.selectedService) : ""
                            retainedEvents: root.historyCount
                            onInstrumentRequested: function(mode) { root.chooseMode(mode) }
                        }
                    }
                }
            }
        }
    }
}
