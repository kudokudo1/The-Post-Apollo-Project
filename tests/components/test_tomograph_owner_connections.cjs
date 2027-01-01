const {test}=require("node:test"), assert=require("node:assert/strict"), fs=require("node:fs"), path=require("node:path");
const read=f=>fs.readFileSync(path.join(__dirname,"../..",f),"utf8");
const C=new Function(read("services/tomograph/ServiceCatalog.js")+";return {entries,evidenceLinks,coverage};")();
const H=new Function(read("services/tomograph/ActivityHistory.js")+";return {create,append,timeHistory,channelIds,channelDescription,channelValueText};")();
const O=new Function(read("services/tomograph/RuntimeObservation.js")+";return {instrumentObservation,infrastructureObservation,weatherStorageObservation,additionalOwnerObservation,policyMediaObservation,workflowOwnerObservation,connectivityMediaObservation,workspaceOwnerObservation,gitOwnerObservation};")();
const sources=[
    ["github-repository-profile","githubRepoReviewBusy","GITHUB_REPO_PROFILE","NOT_MOUNTED","SET","CLEAR"],
    ["github-repository-profile","githubRepoProfileBusy","GITHUB_REPO_PROFILE","NOT_MOUNTED","SET","CLEAR"],
    ["github-work-items-owner","githubPullsBusy","GITHUB_WORK_ITEMS","NOT_MOUNTED","SET","CLEAR"],
    ["github-work-items-owner","githubIssuesBusy","GITHUB_WORK_ITEMS","NOT_MOUNTED","SET","CLEAR"],
    ["github-projects-owner","githubProjectsBusy","GITHUB_PROJECTS","NOT_MOUNTED","SET","CLEAR"],
    ["github-workflow-owner","githubWorkflowAction","GITHUB_WORKFLOW","NOT_MOUNTED","SET","CLEAR"],
    ["github-workflow-owner","githubWorkflowFactory","GITHUB_WORKFLOW","NOT_MOUNTED","SET","CLEAR"],
    ["github-workflow-owner","githubWorkflowInspector","GITHUB_WORKFLOW","NOT_MOUNTED","SET","CLEAR"],
    ["github-workflow-owner","githubWorkflowEvidence","GITHUB_WORKFLOW","NOT_MOUNTED","SET","CLEAR"],
    ["github-workflow-owner","githubWorkflowRefresh","GITHUB_WORKFLOW","NOT_MOUNTED","SET","CLEAR"],
    ["git-change-transfer","gitTransferBusy","GIT_TRANSFER","NOT_MOUNTED","SET","CLEAR"],
    ["git-change-transfer","gitTransferPreview","GIT_TRANSFER","NOT_MOUNTED","SET","CLEAR"],
    ["git-conflict-editor","gitConflictBusy","GIT_CONFLICT","NOT_MOUNTED","SET","CLEAR"],
    ["git-conflict-editor","gitConflictLoading","GIT_CONFLICT","NOT_MOUNTED","SET","CLEAR"],
    ["git-operation-recovery","gitRecoveryBusy","GIT_RECOVERY","NOT_MOUNTED","SET","CLEAR"],
    ["git-repository-snapshot","gitSnapshotBusy","GIT_SNAPSHOT","NOT_MOUNTED","SET","CLEAR"],
    ["git-branch-workspace","gitBranchAction","GIT_BRANCH_WORKSPACE","NOT_MOUNTED","SET","CLEAR"],
    ["git-branch-workspace","gitBranchRefresh","GIT_BRANCH_WORKSPACE","NOT_MOUNTED","SET","CLEAR"],
    ["git-changes-owner","gitChangesAction","GIT_CHANGES","NOT_MOUNTED","SET","CLEAR"],
    ["git-changes-owner","gitChangesHunk","GIT_CHANGES","NOT_MOUNTED","SET","CLEAR"],
    ["git-changes-owner","gitChangesPreview","GIT_CHANGES","NOT_MOUNTED","SET","CLEAR"],
    ["git-changes-owner","gitChangesRefresh","GIT_CHANGES","NOT_MOUNTED","SET","CLEAR"],
    ["git-blame-owner","gitBlameBusy","GIT_BLAME","NOT_MOUNTED","SET","CLEAR"],
    ["git-history-owner","gitHistoryAction","GIT_HISTORY","NOT_MOUNTED","SET","CLEAR"],
    ["git-history-owner","gitHistoryReflog","GIT_HISTORY","NOT_MOUNTED","SET","CLEAR"],
    ["git-history-owner","gitHistoryQuery","GIT_HISTORY","NOT_MOUNTED","SET","CLEAR"],
    ["git-history-owner","gitHistoryDiff","GIT_HISTORY","NOT_MOUNTED","SET","CLEAR"],
    ["git-history-owner","gitHistoryDetail","GIT_HISTORY","NOT_MOUNTED","SET","CLEAR"],
    ["git-history-owner","gitHistoryRefresh","GIT_HISTORY","NOT_MOUNTED","SET","CLEAR"],
    ["git-repository-owner","gitRepositoryAction","GIT_REPOSITORY","NOT_MOUNTED","SET","CLEAR"],
    ["git-repository-owner","gitRepositoryRefresh","GIT_REPOSITORY","NOT_MOUNTED","SET","CLEAR"],
    ["git-control-reader","gitControlAction","GIT_CONTROL","NOT_MOUNTED","SET","CLEAR"],
    ["git-control-reader","gitRefreshRead","GIT_CONTROL","NOT_MOUNTED","SET","CLEAR"],
    ["git-control-reader","gitDiscovery","GIT_CONTROL","NOT_MOUNTED","SET","CLEAR"],
    ["social-browser-inspection","socialBrowserInspectionBusy","SOCIAL_BROWSER_READ",false,true,false],
    ["social-external-header","socialExternalHeaderPhase","SOCIAL_HEADER","IDLE","PROBING","RELEASING","REDOCKING","ADMITTING","ACTIVE","REVOKING","RESTORING","HOLD"],
    ["company-vector-bridge","companyVectorBridgeState","COMPANY_BRIDGE","DISABLED","WIRE_BOUND","NOT_BOUND","OPTIONAL_BRIDGE_UNAVAILABLE"],
    ["company-hub-store","companyHubStorage","COMPANY_HUB","NOT_MOUNTED","loading","ready","saving","error"],
    ["company-vector-sidecar","companyVectorSidecarStatus","COMPANY_VECTOR","NOT_MOUNTED","RUNTIME NOT CHECKED","LAUNCHING","CLOSING","STARTED / NATIVE WINDOW UNVERIFIED","CLOSED","NOT INSTALLED","LAUNCH FAILED","HOST QT UNVERIFIED","QTLOCATION BUNDLE UNVERIFIED","HOST RUNTIME UNVERIFIED","RUNTIME IDENTITY REFUSED","EXITED / CHECK NATIVE INSTALL"],
    ["trash-research-owner","trashResearchBusy","TRASH_RESEARCH",false,true,false],
    ["trash-archive-workflows","trashSnapshotBusy","TRASH_ARCHIVE",false,true,false],
    ["trash-archive-workflows","trashArchiveChainBusy","TRASH_ARCHIVE",false,true,false],
    ["trash-archive-workflows","trashArchiveV2Busy","TRASH_ARCHIVE",false,true,false],
    ["trash-archive-workflows","trashArchiveBusy","TRASH_ARCHIVE",false,true,false],
    ["trash-gio-owner","trashGioBusy","TRASH_GIO",false,true,false],
    ["camera-workflow","cameraZoomWebBusy","CAMERA_OWNER",false,true,false],
    ["camera-workflow","cameraCommandBusy","CAMERA_OWNER",false,true,false],
    ["shelf-file-edit","shelfFileEditRunning","SHELF_EDIT",false,true,false],
    ["shelf-ordinary-browser","shelfFileBrowseBusy","SHELF_FILES",false,true,false],
    ["shelf-media-browser","shelfMediaBrowseBusy","SHELF_MEDIA",false,true,false],
    ["appcontrol-remote-owner","appRemoteScan","APP_REMOTE","NOT_MOUNTED","BUSY","CLEAR"],
    ["appcontrol-file-owner","appFileSearch","APP_FILES","NOT_MOUNTED","BUSY","CLEAR"],
    ["appcontrol-file-owner","appFileScan","APP_FILES","NOT_MOUNTED","BUSY","CLEAR"],
    ["hifi-headless-media-controllers","hifiSharedMpdBusy","HIFI_CONTROLLERS",false,true,false],
    ["hifi-headless-media-controllers","hifiOpticalMpdBusy","HIFI_CONTROLLERS",false,true,false],
    ["hifi-headless-media-controllers","hifiRadioMpdBusy","HIFI_CONTROLLERS",false,true,false],
    ["hifi-headless-media-controllers","hifiOwnedMpdBusy","HIFI_CONTROLLERS",false,true,false],
    ["hifi-managed-optical","hifiOpticalPhase","HIFI_OPTICAL","NOT_OBSERVING","RESTARTING","STARTING","idle","starting","ready","unavailable","existing-unverified","UNKNOWN"],
    ["hifi-managed-radio","hifiRadioPhase","HIFI_RADIO","NOT_OBSERVING","RESTARTING","STARTING","idle","starting","ready","unavailable","existing-unverified","UNKNOWN"],
    ["hifi-managed-library","hifiLibraryPhase","HIFI_LIBRARY","NOT_OBSERVING","RESTARTING","STARTING","idle","starting","ready","unavailable","existing-unverified","UNKNOWN"],
    ["apollo-song-layout","apolloCordLayoutLoading","CORD_LAYOUT",false,true,false],
    ["hardware-nameplate-cache","hardwareNameplateBusy","HARDWARE_NAMES",false,true,false],
    ["audio-output-policy","audioOutputPolicy","AUDIO_OUTPUT","unknown","up","down"],
    ["network-internet-policy","networkInternetPolicy","NETWORK_INTERNET","unknown","reachable","impaired","NO_VERIFIED_LINK"],
    ["network-link-policy","networkEthernetLink","NETWORK_LINK","unknown","up","down","PAUSED"],
    ["network-link-policy","networkWifiLink","NETWORK_LINK","unknown","up","down","PAUSED"],
    ["time-machine-restore","timeMachineAutoRestoreBusy","TIME_RESTORE",false,true,false],
    ["time-machine-restore","timeMachineApplyBusy","TIME_RESTORE",false,true,false],
    ["time-machine-review","timeMachineConfirmationBusy","TIME_REVIEW",false,true,false],
    ["time-machine-review","timeMachineV2ReviewBusy","TIME_REVIEW",false,true,false],
    ["time-machine-review","timeMachineLocalPreviewBusy","TIME_REVIEW",false,true,false],
    ["time-machine-review","timeMachineMoveReviewBusy","TIME_REVIEW",false,true,false],
    ["time-machine-review","timeMachineResolverBusy","TIME_REVIEW",false,true,false],
    ["time-machine-store","timeMachineStoreBusy","TIME_STORE",false,true,false],
    ["time-machine-capture","timeMachineCaptureBusy","TIME_CAPTURE",false,true,false],
    ["time-machine-save-bridge","timeMachineSaveBusy","TIME_SAVE",false,true,false],
    ["hospital-assignment-service","hospitalAssignmentOrchestrating","HOSPITAL_ASSIGNMENT",false,true,false],
    ["hospital-assignment-service","hospitalAssignmentWriting","HOSPITAL_ASSIGNMENT",false,true,false],
    ["hospital-assignment-service","hospitalAssignmentLoading","HOSPITAL_ASSIGNMENT",false,true,false],
    ["hospital-report-catalog","hospitalReportCatalogLoading","HOSPITAL_REPORT_CATALOG",false,true,false],
    ["hospital-room-report-reader","hospitalReportLoading","HOSPITAL_REPORT",false,true,false],
    ["hospital-persistent-dispatch","hospitalDispatchBusy","HOSPITAL_DISPATCH",false,true,false],
    ["hospital-doctor-runtime","hospitalRuntimeFeedbackRunning","HOSPITAL_RUNTIME",false,true,false],
    ["hospital-doctor-runtime","hospitalRuntimeQuickRunning","HOSPITAL_RUNTIME",false,true,false],
    ["hospital-doctor-runtime","hospitalRuntimeCancelling","HOSPITAL_RUNTIME",false,true,false],
    ["hospital-doctor-runtime","hospitalRuntimeRefreshing","HOSPITAL_RUNTIME",false,true,false],
    ["hospital-doctor-runtime","hospitalRuntimeOperating","HOSPITAL_RUNTIME",false,true,false],
    ["forest-residency","forestResidencyStatus","FOREST_RESIDENCY","NOT_CHECKED","CHECKING","OBSERVED","UNAVAILABLE","STALE"],
    ["forest-inventory","forestInventoryStatus","FOREST_INVENTORY","NOT_CHECKED","CHECKING","REACHABLE","UNAVAILABLE"],
    ["forest-preferences","forestPreferencesStatus","FOREST_PREFS","NOT_LOADED","LOADING","SAVING","READY","FAILED"],
    ["hifi-desktop-media-bridge","hifiDesktopMediaBusy","HIFI_DESKTOP_MEDIA",false,true,false],
    ["hifi-layout-store","hifiLayoutStorage","HIFI_LAYOUT","DISABLED","loading","empty","ready","saving","invalid","error"],
    ["hifi-cue-route","hifiCuePhase","HIFI_CUE","off","starting","live","lost"],
    ["resource-pressure-producer","resourceStorageAlert","PRESSURE_ALERT","UNKNOWN","NO_ACTIVE_ALERT","WARNING","CRITICAL"],
    ["resource-pressure-producer","resourceMemoryAlert","PRESSURE_ALERT","UNKNOWN","NO_ACTIVE_ALERT","WARNING","CRITICAL"],
    ["notification-persistence-health","notificationFavoritesHealth","NOTIFY_HEALTH","unknown","healthy","failed"],
    ["notification-persistence-health","notificationPolicyHealth","NOTIFY_HEALTH","unknown","healthy","failed"],
    ["notification-persistence-health","notificationHistoryHealth","NOTIFY_HEALTH","unknown","healthy","failed"],
    ["telemetry-health-producer","telemetryNoticeHealth","TELEMETRY_HEALTH","unknown","healthy","failed"],
    ["finance-sec-price","financeSecPriceState","FINANCE_SEC_PRICE","NOT_MOUNTED","idle","loading","ready","failed","busy","setup"],
    ["finance-sec-document","financeSecDocumentState","FINANCE_SEC_DOCUMENT","NOT_MOUNTED","idle","loading","ready","failed","busy"],
    ["finance-sec","financeSecState","FINANCE_SEC","NOT_MOUNTED","idle","loading","ready","failed","setup"],
    ["finance-crawl","financeCrawlState","FINANCE_CRAWL","NOT_MOUNTED","idle","loading","ready","failed","missing"],
    ["finance-market","financeMarketState","FINANCE_MARKET","NOT_MOUNTED","idle","loading","ready","failed"],
    ["finance-budget","financeBudgetState","FINANCE_BUDGET","NOT_MOUNTED","idle","loading","ready","failed"],
    ["social-account-details-store","socialAccountStorage","SOCIAL_ACCOUNT","loading","ready","saving","error"],
    ["social-identity-store","socialIdentityStorage","SOCIAL_IDENTITY","loading","ready","empty","saving","unsupported","error"],
    ["task-production-startup-gate","taskStartupRoute","TASK_STARTUP","CHECKING","LEGACY","SQLITE","BLOCKED"],
    ["software-update-offers","updateOfferActivity","UPDATE_OFFERS","IDLE","SCANNING","DEFERRING","SCAN_AND_DEFER"],
    ["sway-display-settings","displaySettingsBusy","DISPLAY_SETTINGS",false,true,false],
    ["cherry-development-runtime","cherryRuntimeOutcome","CHERRY_RUNTIME","NOT_MOUNTED","RUNNING","ENDING","CLOSED","NOT_MOUNTED"],
    ["hyper-voice-session","voiceSessionPhase","VOICE_SESSION","IDLE","LISTENING","THINKING","PAUSED"],
    ["hyper-voice-mode-coordinator","voiceCoordinatorState","VOICE_MODES","IDLE","TALK","REVOKING","IDLE"],
    ["weather-radio-owner","weatherRadioPhase","WEATHER_RADIO","shared","starting","ready","unavailable"],
    ["weather-radio-owner","weatherRadioBusy","WEATHER_RADIO",false,true,false],
    ["weather-radio-owner","weatherRadioPlayback","WEATHER_RADIO","idle","play","pause","idle"],
    ["hub-application-audio","applicationAudioLoading","APP_AUDIO",false,true,false],
    ["connections-broker","connectionsBrokerStatus","CREDENTIAL_PROBE","NOT CHECKED","CHECKING","SERVICE_ACQUIRED"],
    ["git-journal-client","gitJournalState","GIT_JOURNAL","NOT_MOUNTED","LOAD_NOT_REQUESTED","LOAD_REQUESTED","ERROR_REPORTED","NOT_MOUNTED"],
    ["widget-geometry-store","widgetGeometryStorage","GEOMETRY_STORE","loading","ready","saving","error"],
    ["sway-output-observer","swayOutputStatus","OUTPUT_OBSERVER","idle","reading","sampled","unavailable"],
    ["weather-cache-store","weatherCacheStorage","WX_CACHE","loading","ready","saving","unsupported","error","empty"],
    ["weather-place-cache-store","weatherPlaceCacheStorage","WX_PLACE_CACHE","loading","ready","saving","unsupported","error","empty"],
    ["weather-history-store","weatherHistoryStorage","WX_HISTORY","loading","ready","saving","unsupported","error","empty"],
    ["weather-event-archive-store","weatherEventArchiveStorage","WX_EVENT_ARCHIVE","loading","ready","saving","unsupported","error","empty"],
    ["weather-dossier-archive-store","weatherDossierStorage","WX_DOSSIER_ARCHIVE","loading","ready","saving","unsupported","error","empty"]
];
test("every additional subject is in the existing menu and has bounded, filtered activity only",()=>{
    const registry=C.entries();
    const bank=H.create();
    let now=100;
    for(const [id,channel,lane,...values] of sources){
        assert.ok(registry.find(r=>r.id===id));
        assert.deepEqual(C.coverage(id),{activity:true,resources:false,comparison:false});
        assert.deepEqual(C.evidenceLinks(id),{activity:lane,resource:""});
        assert.ok(H.channelIds(lane).includes(channel));
        assert.notEqual(H.channelDescription(channel),"No channel description available.");
        for(const bad of [null,{},[],"private transcript","/private/path",1,NaN]){
            assert.equal(H.append(bank,channel,bad,now++),false);
        }
        for(const v of values) {
            assert.equal(H.append(bank,channel,v,now++),true);
            assert.equal(H.append(bank,channel,v,now++),false);
        }
        const model=H.timeHistory(bank,lane,now,10000);
        assert.equal(model.marks.filter(m=>m.id===channel).length,values.length);
        assert.ok(model.marks.every(m=>m.lane===lane));
    }
    assert.equal(H.channelValueText("applicationAudioLoading",false),"Not refreshing");
});
test("new overview readouts preserve unknown health and reject absent or invented reports",()=>{
    const observe=O.instrumentObservation;
    assert.equal(observe("cherry-development-runtime","NOT_MOUNTED").activity,"NOT MOUNTED");
    assert.equal(observe("cherry-development-runtime","RUNNING").health,"UNKNOWN");
    assert.equal(observe("cherry-development-runtime","UNKNOWN_HOLD").health,"OWNER REPORTS RETIREMENT HOLD");
    assert.equal(observe("cherry-development-runtime","private worker PID"),null);
    assert.equal(observe("hyper-voice-session",null,"THINKING").health,"UNKNOWN");
    assert.equal(observe("hyper-voice-session",null,"private request"),null);
    assert.equal(observe("hyper-voice-mode-coordinator",null,null,"READ").activity,"READ");
    assert.equal(observe("hyper-voice-mode-coordinator",null,null,"private text"),null);
    assert.equal(observe("weather-radio-owner",null,null,null,"ready",false,"play").activity,"READY / NO BUSY FLAG REPORTED / DECK PLAY");
    assert.equal(observe("weather-radio-owner",null,null,null,"ready",null,"play"),null);
    assert.equal(observe("weather-radio-owner",null,null,null,"ready",false,"private station"),null);
    assert.equal(observe("hub-application-audio",null,null,null,null,null,null,true).activity,"REFRESH LOADING");
    assert.equal(observe("hub-application-audio",null,null,null,null,null,null,null),null);
    assert.equal(observe("unregistered","RUNNING"),null);
});
test("source contract traces from resident owners to actual dock, subject, activity, and overview controls",()=>{
    const w=read("widgets/TomographW.qml"), shell=read("shell.qml");
    assert.match(shell,/TomographDock\s*\{[\s\S]*?onToggleRequested: tomographWindow.toggle\(\)/);
    assert.match(w,/root.menuOpen \? root.subjectRows : \[\]/);
    assert.match(w,/onLeftClicked: root.chooseSubject\(modelData.id\)/);
    assert.match(w,/sourceComponent: TomographSubjectOverview[\s\S]*?observationText: root.selectedService \? root.observationText/);
    assert.match(w,/sourceComponent: TomographActivityTimeline[\s\S]*?filter: root.historyFilter/);
    assert.match(w,/selectHistoryFilter\(id === "" \|\| id === "tomograph-self" \? "ALL" : Catalog.evidenceLinks\(id\).activity/);
    const bindings={
        githubRepoReviewBusy:"gitHost.window ? (gitHost.window.tomographGithubRepoReviewBusy ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\"",
        githubRepoProfileBusy:"gitHost.window ? (gitHost.window.tomographGithubRepoProfileBusy ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\"",
        githubPullsBusy:"gitHost.window ? (gitHost.window.tomographGithubPullsBusy ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\"",
        githubIssuesBusy:"gitHost.window ? (gitHost.window.tomographGithubIssuesBusy ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\"",
        githubProjectsBusy:"gitHost.window ? (gitHost.window.tomographGithubProjectsBusy ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\"",
        githubWorkflowAction:"gitHost.window ? (gitHost.window.tomographGithubWorkflowAction ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\"",
        githubWorkflowFactory:"gitHost.window ? (gitHost.window.tomographGithubWorkflowFactory ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\"",
        githubWorkflowInspector:"gitHost.window ? (gitHost.window.tomographGithubWorkflowInspector ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\"",
        githubWorkflowEvidence:"gitHost.window ? (gitHost.window.tomographGithubWorkflowEvidence ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\"",
        githubWorkflowRefresh:"gitHost.window ? (gitHost.window.tomographGithubWorkflowRefresh ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\"",
        gitTransferBusy:"gitHost.window ? (gitHost.window.tomographGitTransferBusy ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\"",
        gitTransferPreview:"gitHost.window ? (gitHost.window.tomographGitTransferPreview ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\"",
        gitConflictBusy:"gitHost.window ? (gitHost.window.tomographGitConflictBusy ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\"",
        gitConflictLoading:"gitHost.window ? (gitHost.window.tomographGitConflictLoading ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\"",
        gitRecoveryBusy:"gitHost.window ? (gitHost.window.tomographGitRecoveryBusy ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\"",
        gitSnapshotBusy:"gitHost.window ? (gitHost.window.tomographGitSnapshotBusy ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\"",
        gitBranchAction:"gitHost.window ? (gitHost.window.tomographGitBranchAction ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\"",
        gitBranchRefresh:"gitHost.window ? (gitHost.window.tomographGitBranchRefresh ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\"",
        gitChangesAction:"gitHost.window ? (gitHost.window.tomographGitChangesAction ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\"",
        gitChangesHunk:"gitHost.window ? (gitHost.window.tomographGitChangesHunk ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\"",
        gitChangesPreview:"gitHost.window ? (gitHost.window.tomographGitChangesPreview ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\"",
        gitChangesRefresh:"gitHost.window ? (gitHost.window.tomographGitChangesRefresh ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\"",
        gitBlameBusy:"gitHost.window ? (gitHost.window.tomographGitBlameBusy ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\"",
        gitHistoryAction:"gitHost.window ? (gitHost.window.tomographGitHistoryAction ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\"",
        gitHistoryReflog:"gitHost.window ? (gitHost.window.tomographGitHistoryReflog ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\"",
        gitHistoryQuery:"gitHost.window ? (gitHost.window.tomographGitHistoryQuery ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\"",
        gitHistoryDiff:"gitHost.window ? (gitHost.window.tomographGitHistoryDiff ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\"",
        gitHistoryDetail:"gitHost.window ? (gitHost.window.tomographGitHistoryDetail ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\"",
        gitHistoryRefresh:"gitHost.window ? (gitHost.window.tomographGitHistoryRefresh ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\"",
        gitRepositoryAction:"gitHost.window ? (gitHost.window.tomographGitRepositoryAction ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\"",
        gitRepositoryRefresh:"gitHost.window ? (gitHost.window.tomographGitRepositoryRefresh ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\"",
        gitControlAction:"gitHost.window ? (gitHost.window.tomographGitControlAction ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\"",
        gitRefreshRead:"gitHost.window ? (gitHost.window.tomographGitRefreshRead ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\"",
        gitDiscovery:"gitHost.window ? (gitHost.window.tomographGitDiscovery ? \"SET\" : \"CLEAR\") : \"NOT_MOUNTED\"",
        socialBrowserInspectionBusy:"messagingWindow.browserWindowInspectionBusy",
        socialExternalHeaderPhase:"messagingWindow.tomographExternalHeaderPhase",
        companyVectorBridgeState:"companyNetworkWindow.tomographVectorBridgeState",
        companyHubStorage:"companyNetworkWindow.tomographHubStorage",
        companyVectorSidecarStatus:"companyNetworkWindow.tomographVectorSidecarStatus",
        trashResearchBusy:"trashWindow.researchBusy",
        trashSnapshotBusy:"trashWindow.snapshotBusy",
        trashArchiveChainBusy:"trashWindow.archiveChainBusy",
        trashArchiveV2Busy:"trashWindow.archiveV2Busy",
        trashArchiveBusy:"trashWindow.archiveBusy",
        trashGioBusy:"trashWindow.busy",
        cameraZoomWebBusy:"cameraWindow.zoomWebBusy",
        cameraCommandBusy:"cameraWindow.busy",
        shelfFileEditRunning:"shelfWindow.tomographFileEditRunning",
        shelfFileBrowseBusy:"shelfWindow.tomographFileBrowseBusy",
        shelfMediaBrowseBusy:"shelfWindow.tomographMediaBrowseBusy",
        appRemoteScan:"appControlHost.window ? (appControlHost.window.remoteScanLoading ? \"BUSY\" : \"CLEAR\") : \"NOT_MOUNTED\"",
        appFileSearch:"appControlHost.window ? (appControlHost.window.fileSearchLoading ? \"BUSY\" : \"CLEAR\") : \"NOT_MOUNTED\"",
        appFileScan:"appControlHost.window ? (appControlHost.window.fileScanLoading ? \"BUSY\" : \"CLEAR\") : \"NOT_MOUNTED\"",
        hifiSharedMpdBusy:"sharedMediaDock.systemMonitorDeck.tomographSharedMpdBusy",
        hifiOpticalMpdBusy:"sharedMediaDock.systemMonitorDeck.tomographOpticalMpdBusy",
        hifiRadioMpdBusy:"sharedMediaDock.systemMonitorDeck.tomographRadioMpdBusy",
        hifiOwnedMpdBusy:"sharedMediaDock.systemMonitorDeck.tomographOwnedMpdBusy",
        hifiOpticalPhase:"sharedMediaDock.systemMonitorDeck.tomographOpticalPhase",
        hifiRadioPhase:"sharedMediaDock.systemMonitorDeck.tomographRadioPhase",
        hifiLibraryPhase:"sharedMediaDock.systemMonitorDeck.tomographLibraryPhase",
        apolloCordLayoutLoading:"apolloSongLayouts.loading",
        hardwareNameplateBusy:"sharedHardwareNameplates.busy",
        audioOutputPolicy:"sharedVolumeDock.tomographOutputPolicy",
        networkInternetPolicy:"sharedNetworkDock.tomographInternetPolicy",
        networkEthernetLink:"sharedNetworkDock.tomographEthernetLink",
        networkWifiLink:"sharedNetworkDock.tomographWifiLink",
        timeMachineAutoRestoreBusy:"timewWindow.machineAutoRestoreBusy",
        timeMachineApplyBusy:"timewWindow.machineApplyBusy",
        timeMachineConfirmationBusy:"timewWindow.machineConfirmationBusy",
        timeMachineV2ReviewBusy:"timewWindow.machineV2ReviewBusy",
        timeMachineLocalPreviewBusy:"timewWindow.machineM5PreviewBusy",
        timeMachineMoveReviewBusy:"timewWindow.machineMoveReviewBusy",
        timeMachineResolverBusy:"timewWindow.machineResolverBusy",
        timeMachineStoreBusy:"timewWindow.machineStoreBusy",
        timeMachineCaptureBusy:"timewWindow.machineCaptureBusy",
        timeMachineSaveBusy:"timewWindow.machineSaveBridgeBusy",
        hospitalAssignmentOrchestrating:"hospitalWindow.tomographHospitalAssignmentOrchestrating",
        hospitalAssignmentWriting:"hospitalWindow.tomographHospitalAssignmentWriting",
        hospitalAssignmentLoading:"hospitalWindow.tomographHospitalAssignmentLoading",
        hospitalReportCatalogLoading:"hospitalWindow.tomographHospitalReportCatalogLoading",
        hospitalReportLoading:"hospitalWindow.tomographHospitalReportLoading",
        hospitalDispatchBusy:"hospitalWindow.tomographHospitalDispatchBusy",
        hospitalRuntimeFeedbackRunning:"hospitalWindow.tomographHospitalRuntimeFeedbackRunning",
        hospitalRuntimeQuickRunning:"hospitalWindow.tomographHospitalRuntimeQuickRunning",
        hospitalRuntimeCancelling:"hospitalWindow.tomographHospitalRuntimeCancelling",
        hospitalRuntimeRefreshing:"hospitalWindow.tomographHospitalRuntimeRefreshing",
        hospitalRuntimeOperating:"hospitalWindow.tomographHospitalRuntimeOperating",
        forestResidencyStatus:"forestWindow.tomographForestResidencyStatus",
        forestInventoryStatus:"forestWindow.tomographForestInventoryStatus",
        forestPreferencesStatus:"forestWindow.tomographForestPreferencesStatus",
        hifiDesktopMediaBusy:"sharedMediaDock.systemMonitorDeck.tomographDesktopMediaBusy",
        hifiLayoutStorage:"sharedMediaDock.systemMonitorDeck.tomographLayoutStorage",
        hifiCuePhase:"sharedMediaDock.systemMonitorDeck.tomographCuePhase",
        resourceStorageAlert:"resourcePressureNotice.storageAlertLevel",
        resourceMemoryAlert:"resourcePressureNotice.memoryAlertLevel",
        notificationFavoritesHealth:"notificationsHealthNotice.state.favorites || \"unknown\"",
        notificationPolicyHealth:"notificationsHealthNotice.state.policy || \"unknown\"",
        notificationHistoryHealth:"notificationsHealthNotice.state.history || \"unknown\"",
        telemetryNoticeHealth:"telemetryHealthNotice.state.health",
        financeSecPriceState:"financeWidgetHost.window ? financeWidgetHost.window.tomographFinanceSecPriceState : \"NOT_MOUNTED\"",
        financeSecDocumentState:"financeWidgetHost.window ? financeWidgetHost.window.tomographFinanceSecDocumentState : \"NOT_MOUNTED\"",
        financeSecState:"financeWidgetHost.window ? financeWidgetHost.window.tomographFinanceSecState : \"NOT_MOUNTED\"",
        financeCrawlState:"financeWidgetHost.window ? financeWidgetHost.window.tomographFinanceCrawlState : \"NOT_MOUNTED\"",
        financeMarketState:"financeWidgetHost.window ? financeWidgetHost.window.tomographFinanceMarketState : \"NOT_MOUNTED\"",
        financeBudgetState:"financeWidgetHost.window ? financeWidgetHost.window.tomographFinanceBudgetState : \"NOT_MOUNTED\"",
        socialAccountStorage:"cameraWindow.tomographSocialAccountStorage",
        socialIdentityStorage:"cameraWindow.tomographSocialIdentityStorage",
        taskStartupRoute:"ApolloHubTodoStore.startupRouteR3p7",
        updateOfferActivity:"softwareUpdateOffers.tomographActivity",
        displaySettingsBusy:"swayDisplaySettings.busy",
        cherryRuntimeOutcome:"hyperVoiceReader.tomographCherryRuntimeOutcome",
        voiceSessionPhase:"hyperVoiceReader.tomographVoiceSessionPhase",
        voiceCoordinatorState:"hyperVoiceReader.tomographVoiceCoordinatorState",
        weatherRadioPhase:"weatherStationWindow.tomographRadioPhase",
        weatherRadioBusy:"weatherStationWindow.tomographRadioBusy",
        weatherRadioPlayback:"weatherStationWindow.tomographRadioPlayback",
        applicationAudioLoading:"team6AudioOwner.loading",
        connectionsBrokerStatus:"TomographReports.OwnerReports.brokerStatus",
        gitJournalState:'gitHost.window ? gitHost.window.tomographJournalState : "NOT_MOUNTED"',
        widgetGeometryStorage:"widgetGeometryStore.storageState",
        swayOutputStatus:"swayOutputObserver.status",
        weatherCacheStorage:"weatherPersistentCache.storageState",
        weatherPlaceCacheStorage:"weatherPlaceCache.storageState",
        weatherHistoryStorage:"weatherLiveHistory.storageState",
        weatherEventArchiveStorage:"weatherEventArchive.storageState",
        weatherDossierStorage:"weatherDossierArchive.storageState"
    };
    for(const [channel,owner] of Object.entries(bindings)){
        assert.ok(shell.includes(channel+": "+owner));
        assert.ok(w.includes("property var "+channel+": null"));
        assert.ok(w.includes('recordActivity("'+channel+'", root.'+channel+')'));
        assert.ok(w.includes("on"+channel[0].toUpperCase()+channel.slice(1)+"Changed: recordActivity"));
    }
    const v=read("modules/HyperVoice.qml"), weather=read("widgets/weather/WeatherStationW.qml");
    assert.match(v,/tomographCherryRuntimeOutcome: developmentRuntimeLoader.item\s*\? developmentRuntimeLoader.item.outcome : "NOT_MOUNTED"/);
    assert.match(v,/tomographVoiceSessionPhase: voiceSession.phase/);
    assert.match(v,/tomographVoiceCoordinatorState: compactAudioCoordinator.held/);
    assert.match(weather,/tomographRadioPhase: ownedWeatherRadio.phase/);
    assert.match(weather,/tomographRadioBusy: ownedWeatherRadio.busy/);
    assert.match(weather,/tomographRadioPlayback: ownedWeatherRadio.deckObservation.state/);
    assert.doesNotMatch(w,/Process\s*\{|Timer\s*\{|FileView\s*\{|pendingTranscript|reviewedText|runtimeIdentity|sinkInputs/);
});

test("infrastructure status does not initialize a probe, load or writer",()=>{
    const observe=O.infrastructureObservation;
    for(const status of ["NOT CHECKED","CHECKING","SERVICE_ACQUIRED","SERVICE_NOT_RUNNING","DBUS_PROBE_TOOL_MISSING","SESSION_BUS_UNAVAILABLE","UNEXPECTED_DBUS_RESPONSE","UNVERIFIED"])
        assert.equal(observe("connections-broker",status).health,"UNKNOWN");
    assert.equal(observe("connections-broker","private key"),null);
    assert.equal(observe("git-journal-client",null,"NOT_MOUNTED").activity,"NOT MOUNTED");
    assert.equal(observe("git-journal-client",null,"LOAD_REQUESTED").health,"UNKNOWN");
    assert.equal(observe("git-journal-client",null,"ERROR_REPORTED").health,"OWNER REPORTS JOURNAL ERROR");
    assert.equal(observe("git-journal-client",null,"private repository"),null);
    assert.equal(observe("widget-geometry-store",null,null,"ready").health,"UNKNOWN");
    assert.equal(observe("widget-geometry-store",null,null,"unsupported").health,"OWNER REPORTS UNSUPPORTED FORMAT");
    assert.equal(observe("widget-geometry-store",null,null,"/private/file"),null);
    assert.equal(observe("sway-output-observer",null,null,null,"sampled").health,"UNKNOWN");
    assert.equal(observe("sway-output-observer",null,null,null,"unavailable").health,"LAST SAMPLE UNAVAILABLE");
    assert.equal(observe("sway-output-observer",null,null,null,"private output"),null);
    const registry=read("services/connections/ConnectionsRegistry.qml"),mailbox=read("services/tomograph/OwnerReports.qml");
    assert.match(registry,/onTomographBrokerStatusChanged: publishTomographBrokerStatus\(\)/);
    assert.match(registry,/publishBrokerStatus\(tomographBrokerStatus\)/);
    assert.match(registry,/tomographBrokerStatus: ConnectionsBroker.status/);
    assert.match(mailbox,/readonly property var brokerStatus: _brokerStatus/);
    assert.doesNotMatch(mailbox,/Process\s*\{|Timer\s*\{|FileView\s*\{|ConnectionsBroker\.checkAvailability/);
    const git=read("widgets/GitW.qml");
    assert.match(git,/tomographJournalState: operationJournalService.reviewAvailability !== "AVAILABLE"/);
    assert.match(git,/operationJournalService.storageError \? "ERROR_REPORTED"/);
    assert.doesNotMatch(read("widgets/TomographW.qml"),/\.ensureLoaded\(|\.checkAvailability\(|\.refresh\(\)|\.save\(.*widgetGeometry/);
});

test("weather cache and archival stores stay distinct from each other and from acquisition",()=>{
    const observe=O.weatherStorageObservation;
    assert.equal(observe("weather-cache-store","ready","error","saving","unsupported","empty").activity,"STORE READY");
    assert.equal(observe("weather-place-cache-store","ready","error","saving","unsupported","empty").health,"OWNER REPORTS STORAGE ERROR");
    assert.equal(observe("weather-history-store","ready","error","saving","unsupported","empty").activity,"STORE SAVING");
    assert.equal(observe("weather-event-archive-store","ready","error","saving","unsupported","empty").health,"OWNER REPORTS UNSUPPORTED FORMAT");
    assert.equal(observe("weather-dossier-archive-store","ready","error","saving","unsupported","empty").activity,"STORE EMPTY");
    assert.equal(observe("weather-service","ready","error","saving","unsupported","empty"),null);
    assert.equal(observe("weather-place-cache-store","ready",null,"saving","unsupported","empty"),null);
    assert.equal(observe("weather-place-cache-store","ready","private coordinates","saving","unsupported","empty"),null);
    const w=read("widgets/TomographW.qml");
    assert.match(w,/weatherStorageObservation\(modelData.id/);
    assert.doesNotMatch(w,/weatherPlaceCache\.document|weatherDossierArchive\.document|weatherHistoryStorage\.document/);
});

test("the actual Tomograph menu JS selects each new subject and exposes its overview and activity lane",()=>{
    const vm=require("node:vm");
    const source=read("widgets/TomographW.qml");
    const extract=name=>{
        const start=source.indexOf("    function "+name+"(");
        assert.ok(start>=0,name);
        const end=source.indexOf("\n    }",start);
        assert.ok(end>start,name);
        return source.slice(start,end+6);
    };
    const context=vm.createContext({
        Catalog:C,
        Observation:O,
        root:{githubRepoReviewBusy:"SET",githubRepoProfileBusy:"SET",githubPullsBusy:"SET",githubIssuesBusy:"SET",githubProjectsBusy:"SET",githubWorkflowAction:"SET",githubWorkflowFactory:"SET",githubWorkflowInspector:"SET",githubWorkflowEvidence:"SET",githubWorkflowRefresh:"SET",gitTransferBusy:"SET",gitTransferPreview:"SET",gitConflictBusy:"SET",gitConflictLoading:"SET",gitRecoveryBusy:"SET",gitSnapshotBusy:"SET",gitBranchAction:"SET",gitBranchRefresh:"SET",gitChangesAction:"SET",gitChangesHunk:"SET",gitChangesPreview:"SET",gitChangesRefresh:"SET",gitBlameBusy:"SET",gitHistoryAction:"SET",gitHistoryReflog:"SET",gitHistoryQuery:"SET",gitHistoryDiff:"SET",gitHistoryDetail:"SET",gitHistoryRefresh:"SET",gitRepositoryAction:"SET",gitRepositoryRefresh:"SET",gitControlAction:"SET",gitRefreshRead:"SET",gitDiscovery:"SET",socialBrowserInspectionBusy:true,socialExternalHeaderPhase:"PROBING",companyVectorBridgeState:"WIRE_BOUND",companyHubStorage:"loading",companyVectorSidecarStatus:"RUNTIME NOT CHECKED",trashResearchBusy:true,trashSnapshotBusy:true,trashArchiveChainBusy:true,trashArchiveV2Busy:true,trashArchiveBusy:true,trashGioBusy:true,cameraZoomWebBusy:true,cameraCommandBusy:true,shelfFileEditRunning:true,shelfFileBrowseBusy:true,shelfMediaBrowseBusy:true,appRemoteScan:"BUSY",appFileSearch:"BUSY",appFileScan:"BUSY",hifiSharedMpdBusy:true,hifiOpticalMpdBusy:true,hifiRadioMpdBusy:true,hifiOwnedMpdBusy:true,hifiOpticalPhase:"RESTARTING",hifiRadioPhase:"RESTARTING",hifiLibraryPhase:"RESTARTING",apolloCordLayoutLoading:true,hardwareNameplateBusy:true,audioOutputPolicy:"up",networkInternetPolicy:"reachable",networkEthernetLink:"up",networkWifiLink:"up",timeMachineAutoRestoreBusy:true,timeMachineApplyBusy:true,timeMachineConfirmationBusy:true,timeMachineV2ReviewBusy:true,timeMachineLocalPreviewBusy:true,timeMachineMoveReviewBusy:true,timeMachineResolverBusy:true,timeMachineStoreBusy:true,timeMachineCaptureBusy:true,timeMachineSaveBusy:true,hospitalAssignmentOrchestrating:true,hospitalAssignmentWriting:true,hospitalAssignmentLoading:true,hospitalReportCatalogLoading:true,hospitalReportLoading:true,hospitalDispatchBusy:true,hospitalRuntimeFeedbackRunning:true,hospitalRuntimeQuickRunning:true,hospitalRuntimeCancelling:true,hospitalRuntimeRefreshing:true,hospitalRuntimeOperating:true,forestResidencyStatus:"CHECKING",forestInventoryStatus:"CHECKING",forestPreferencesStatus:"LOADING",hifiDesktopMediaBusy:true,hifiLayoutStorage:"loading",hifiCuePhase:"starting",resourceStorageAlert:"NO_ACTIVE_ALERT",resourceMemoryAlert:"NO_ACTIVE_ALERT",notificationFavoritesHealth:"healthy",notificationPolicyHealth:"healthy",notificationHistoryHealth:"healthy",telemetryNoticeHealth:"healthy",financeSecPriceState:"idle",financeSecDocumentState:"idle",financeSecState:"idle",financeCrawlState:"idle",financeMarketState:"idle",financeBudgetState:"idle",socialAccountStorage:"ready",socialIdentityStorage:"ready",taskStartupRoute:"LEGACY",updateOfferActivity:"SCANNING",displaySettingsBusy:true,cherryRuntimeOutcome:"RUNNING",voiceSessionPhase:"THINKING",
          voiceCoordinatorState:"TALK",weatherRadioPhase:"ready",weatherRadioBusy:false,
          weatherRadioPlayback:"play",applicationAudioLoading:true,connectionsBrokerStatus:"SERVICE_ACQUIRED",
          gitJournalState:"LOAD_REQUESTED",widgetGeometryStorage:"saving",swayOutputStatus:"sampled",
          weatherCacheStorage:"ready",weatherPlaceCacheStorage:"empty",weatherHistoryStorage:"saving",
          weatherEventArchiveStorage:"error",weatherDossierStorage:"unsupported"},
        selectedServiceId:"",
        historyView:false,
        resourcesView:false,
        historyFilter:"ALL"
    });
    context.Catalog=new Function(read("services/tomograph/ServiceCatalog.js")+";return {entries,evidenceLinks,find};")();
    vm.runInContext("function selectHistoryFilter(filter){historyFilter=filter;}\n"+["chooseSubject","chooseMode","observationText"].map(extract).join("\n"),context);
    for(const [id,,lane] of sources){
        context.chooseSubject(id);
        assert.equal(context.selectedServiceId,id);
        assert.equal(context.historyFilter,lane);
        context.chooseMode("ACTIVITY");
        assert.equal(context.historyView,true);
        assert.equal(context.selectedServiceId,id);
        context.chooseMode("OVERVIEW");
        assert.equal(context.historyView,false);
        const rendered=context.observationText(context.Catalog.find(id));
        assert.match(rendered,/INSTANCE \/\/ /);
        assert.match(rendered,/ACTIVITY \/\/ /);
        assert.doesNotMatch(rendered,/INSTANCE \/ ACTIVITY \/ HEALTH \/\/ UNKNOWN/);
    }
    context.chooseSubject("unknown-subject");
    assert.equal(context.selectedServiceId,"weather-dossier-archive-store");
});

test("new owner lifecycle states never claim permission, read private data, or initialize services",()=>{
    const observe=O.additionalOwnerObservation;
    assert.equal(observe("finance-budget",{financeBudgetState:"NOT_MOUNTED"}).instance,"FINANCE LAZY HOST");
    assert.equal(observe("finance-market",{financeMarketState:"ready"}).health,"UNKNOWN");
    assert.equal(observe("finance-sec",{financeSecState:"setup"}).activity,"SETUP");
    assert.equal(observe("finance-sec-price",{financeSecPriceState:"setup"}).health,"UNKNOWN");
    assert.equal(observe("finance-budget",{financeBudgetState:"private amount"}),null);
    assert.equal(observe("social-identity-store",{socialIdentityStorage:"unsupported"}).health,"OWNER REPORTS UNSUPPORTED FORMAT");
    assert.equal(observe("social-account-details-store",{socialAccountStorage:"private alias"}),null);
    assert.equal(observe("task-production-startup-gate",{taskStartupRoute:"SQLITE"}).health,"UNKNOWN");
    assert.equal(observe("task-production-startup-gate",{taskStartupRoute:"BLOCKED"}).health,"OWNER REPORTS STORAGE ROUTE BLOCKED");
    assert.equal(observe("software-update-offers",{updateOfferActivity:"SCANNING"}).health,"UNKNOWN");
    assert.equal(observe("sway-display-settings",{displaySettingsBusy:true}).health,"UNKNOWN");
    assert.equal(observe("sway-display-settings",{displaySettingsBusy:"true"}),null);
    const fin=read("widgets/FinanceW.qml"),cam=read("widgets/CameraW.qml"), updates=read("services/notifications/SoftwareUpdateOfferNotificationProducer.qml");
    assert.match(fin,/tomographFinanceBudgetState: financeBudget.state/);
    assert.match(fin,/tomographFinanceSecPriceState: secPriceService.state/);
    assert.match(cam,/tomographSocialIdentityStorage: SocialIdentityStore.storageState/);
    assert.match(cam,/tomographSocialAccountStorage: SocialAccountDetailsStore.state/);
    assert.match(updates,/tomographActivity: scanProcess.running/);
    assert.match(read("services/hub/ApolloHubTodoStore.qml"),/startupRouteR3p7: startupGate.route/);
});

test("notification and Hi-Fi projections preserve policy meaning and refuse private or absent states",()=>{
    const O2=O.policyMediaObservation;
    assert.equal(O2("telemetry-health-producer",{telemetryNoticeHealth:"healthy"}).health,"UNKNOWN");
    assert.equal(O2("telemetry-health-producer",{telemetryNoticeHealth:"failed"}).health,"OWNER REPORTS ERROR");
    assert.equal(O2("notification-persistence-health",{notificationHistoryHealth:"healthy",notificationPolicyHealth:"failed",notificationFavoritesHealth:"unknown"}).health,"OWNER REPORTS ERROR");
    assert.equal(O2("notification-persistence-health",{notificationHistoryHealth:"healthy",notificationPolicyHealth:"failed"}),null);
    assert.equal(O2("resource-pressure-producer",{resourceMemoryAlert:"UNKNOWN",resourceStorageAlert:"NO_ACTIVE_ALERT"}).health,"UNKNOWN");
    assert.equal(O2("resource-pressure-producer",{resourceMemoryAlert:"WARNING",resourceStorageAlert:"CRITICAL"}).health,"OWNER POLICY REPORTS CRITICAL ALERT");
    assert.equal(O2("resource-pressure-producer",{resourceMemoryAlert:95,resourceStorageAlert:"UNKNOWN"}),null);
    assert.equal(O2("hifi-cue-route",{hifiCuePhase:"live"}).health,"UNKNOWN");
    assert.equal(O2("hifi-cue-route",{hifiCuePhase:"lost"}).health,"OWNER REPORTS ROUTE LOST");
    assert.equal(O2("hifi-layout-store",{hifiLayoutStorage:"DISABLED"}).health,"UNKNOWN");
    assert.equal(O2("hifi-layout-store",{hifiLayoutStorage:"invalid"}).health,"OWNER REPORTS INVALID LAYOUT");
    assert.equal(O2("hifi-desktop-media-bridge",{hifiDesktopMediaBusy:true}).health,"UNKNOWN");
    assert.equal(O2("hifi-desktop-media-bridge",{hifiDesktopMediaBusy:"/private/file"}),null);
    const deck=read("widgets/MediaDeckW.qml"),pressure=read("services/notifications/ResourcePressureNotificationProducer.qml");
    assert.match(deck,/tomographCuePhase: cueMonitorRoute.phase/);
    assert.match(deck,/tomographLayoutStorage: dockedLayout.enabled \? dockedLayout.state : "DISABLED"/);
    assert.match(deck,/tomographDesktopMediaBusy: desktopMediaStore.busy/);
    const snippet=pressure.slice(pressure.indexOf("    function alertLevel("),pressure.indexOf("    readonly property string memoryAlertLevel:"));
    const report=new Function(snippet+";return alertLevel;")();
    assert.equal(report({lastSampleMs:0,sent:0}),"UNKNOWN");
    assert.equal(report({lastSampleMs:123,sent:0}),"NO_ACTIVE_ALERT");
    assert.equal(report({lastSampleMs:123,sent:1}),"WARNING");
    assert.equal(report({lastSampleMs:123,sent:2}),"CRITICAL");
});

test("Forest existing owners distinguish preference, inventory and residency from permission",()=>{
    const observe=O.additionalOwnerObservation;
    assert.equal(observe("forest-preferences",{forestPreferencesStatus:"READY"}).health,"UNKNOWN");
    assert.equal(observe("forest-preferences",{forestPreferencesStatus:"FAILED"}).health,"OWNER REPORTS ERROR");
    assert.equal(observe("forest-inventory",{forestInventoryStatus:"REACHABLE"}).health,"UNKNOWN");
    assert.equal(observe("forest-residency",{forestResidencyStatus:"STALE"}).activity,"STALE");
    assert.equal(observe("forest-residency",{forestResidencyStatus:"private model"}),null);
    assert.equal(observe("forest-inventory",{forestInventoryStatus:null}),null);
    const forest=read("widgets/ForestW.qml");
    assert.match(forest,/tomographForestPreferencesStatus: fixtureOnly \? null : preferenceStore.status/);
    assert.match(forest,/tomographForestInventoryStatus: fixtureOnly \? null : localInventory.status/);
    assert.match(forest,/tomographForestResidencyStatus: fixtureOnly \? null : modelResidency.status/);
});

test("Hospital and Time Machine report only existing workflow flags, not identity or authority",()=>{
    const obs=O.workflowOwnerObservation;
    const doctor={hospitalRuntimeOperating:true,hospitalRuntimeRefreshing:false,hospitalRuntimeCancelling:false,hospitalRuntimeQuickRunning:true,hospitalRuntimeFeedbackRunning:false};
    assert.equal(obs("hospital-doctor-runtime",doctor).health,"UNKNOWN");
    assert.match(obs("hospital-doctor-runtime",doctor).activity,/OPERATING \/ FLAG SET/);
    assert.equal(obs("hospital-doctor-runtime",{...doctor,hospitalRuntimeOperating:"private worker"}),null);
    assert.equal(obs("hospital-assignment-service",{hospitalAssignmentLoading:true,hospitalAssignmentWriting:false,hospitalAssignmentOrchestrating:false}).health,"UNKNOWN");
    assert.equal(obs("hospital-persistent-dispatch",{hospitalDispatchBusy:false}).health,"UNKNOWN");
    assert.equal(obs("time-machine-restore",{timeMachineApplyBusy:false,timeMachineAutoRestoreBusy:true}).health,"UNKNOWN");
    assert.equal(obs("time-machine-review",{timeMachineResolverBusy:true}),null);
    assert.equal(obs("time-machine-capture",{timeMachineCaptureBusy:false}).health,"UNKNOWN");
    const hosp=read("widgets/HospitalW.qml"),time=read("widgets/TimeW.qml");
    assert.match(hosp,/tomographHospitalRuntimeOperating: doctorRuntimeService.operating/);
    assert.match(hosp,/tomographHospitalAssignmentOrchestrating: assignmentService.orchestrating/);
    assert.match(time,/property bool machineAutoRestoreBusy: false/);
    assert.match(time,/property bool machineV2ReviewBusy: false/);
    const tm=read("widgets/TomographW.qml");
    assert.doesNotMatch(tm,/activePid|lastActivityText|pendingBody|lastStatusPayload|machineSavedCheckpoints|machineStorePayload|\.machineRequest|\.machineCaptureProcess|\.dispatch\(/);
});

test("network/audio policy and independent Hi-Fi owners expose only last status or busy flags",()=>{
    const obs=O.connectivityMediaObservation;
    assert.equal(obs("network-link-policy",{networkWifiLink:"PAUSED",networkEthernetLink:"up"}).health,"UNKNOWN");
    assert.equal(obs("network-link-policy",{networkWifiLink:"private SSID",networkEthernetLink:"up"}),null);
    assert.equal(obs("network-internet-policy",{networkInternetPolicy:"impaired"}).health,"UNKNOWN");
    assert.equal(obs("audio-output-policy",{audioOutputPolicy:"down"}).health,"UNKNOWN");
    assert.equal(obs("hifi-managed-library",{hifiLibraryPhase:"NOT_OBSERVING"}).activity,"OWNER PHASE / NOT_OBSERVING");
    assert.equal(obs("hifi-managed-radio",{hifiRadioPhase:"ready"}).health,"UNKNOWN");
    assert.equal(obs("hifi-managed-optical",{hifiOpticalPhase:"private peer"}),null);
    assert.equal(obs("hifi-headless-media-controllers",{hifiOwnedMpdBusy:true,hifiRadioMpdBusy:false,hifiOpticalMpdBusy:false,hifiSharedMpdBusy:true}).health,"UNKNOWN");
    const deck=read("widgets/MediaDeckW.qml");
    const start=deck.indexOf("    function tomographPlayerPhase("),end=deck.indexOf("\n    }",start);
    const phase=new Function(deck.slice(start,end+6)+";return tomographPlayerPhase;")();
    assert.equal(phase({observing:false,state:"ready"}),"NOT_OBSERVING");
    assert.equal(phase({observing:true,restarting:true,state:"ready"}),"RESTARTING");
    assert.equal(phase({observing:true,starting:true,state:"idle"}),"STARTING");
    assert.equal(phase({observing:true,state:"existing-unverified"}),"existing-unverified");
    assert.equal(phase({observing:true,state:"private peer"}),"UNKNOWN");
    assert.match(deck,/tomographLibraryPhase: tomographPlayerPhase\(managedLibrary\)/);
    assert.match(deck,/tomographRadioMpdBusy: splitRadioMpd.busy/);
    assert.match(read("modules/Network.qml"),/tomographWifiLink: networkPollPaused/);
    assert.match(read("modules/Volumebar.qml"),/tomographOutputPolicy: \(outputHealthNotice.state/);
});

test("file and optional workspace owners preserve unmounted, distinct roles and private custody",()=>{
    const observe=O.workspaceOwnerObservation;
    assert.equal(observe("appcontrol-file-owner",{appFileScan:"NOT_MOUNTED",appFileSearch:"NOT_MOUNTED"}).instance,"OWNER NOT MOUNTED");
    assert.equal(observe("appcontrol-file-owner",{appFileScan:"BUSY",appFileSearch:"CLEAR"}).health,"UNKNOWN");
    assert.equal(observe("appcontrol-file-owner",{appFileScan:"/private/file",appFileSearch:"CLEAR"}),null);
    assert.equal(observe("shelf-media-browser",{shelfMediaBrowseBusy:true}).health,"UNKNOWN");
    assert.equal(observe("shelf-ordinary-browser",{shelfMediaBrowseBusy:true}),null);
    assert.equal(observe("trash-archive-workflows",{trashArchiveBusy:true,trashArchiveV2Busy:false,trashArchiveChainBusy:true,trashSnapshotBusy:false}).health,"UNKNOWN");
    assert.equal(observe("trash-research-owner",{trashResearchBusy:"private record"}),null);
    assert.equal(observe("company-vector-sidecar",{companyVectorSidecarStatus:"NOT_MOUNTED"}).instance,"OWNER NOT MOUNTED");
    assert.equal(observe("company-vector-sidecar",{companyVectorSidecarStatus:"STARTED / NATIVE WINDOW UNVERIFIED"}).health,"UNKNOWN");
    assert.equal(observe("company-vector-bridge",{companyVectorBridgeState:"WIRE_BOUND"}).health,"UNKNOWN");
    assert.equal(observe("social-external-header",{socialExternalHeaderPhase:"HOLD"}).health,"UNKNOWN");
    assert.equal(observe("social-browser-inspection",{socialBrowserInspectionBusy:true}).health,"UNKNOWN");
    const shelf=read("widgets/CredenzaW.qml"),company=read("widgets/CompanyNetworkW.qml"),coverage=read("widgets/CompanyCoveragePane.qml"),social=read("widgets/messanger/MessagingW.qml");
    assert.match(shelf,/tomographMediaBrowseBusy: ordinaryFiles.scanLoading && ordinaryFiles.scanShelfMedia/);
    assert.match(shelf,/tomographFileBrowseBusy: ordinaryFiles.scanLoading && !ordinaryFiles.scanShelfMedia/);
    assert.match(shelf,/tomographFileEditRunning: fileEditProcess.running/);
    assert.match(company,/tomographVectorSidecarStatus: coverageLoader.item/);
    assert.match(coverage,/tomographVectorSidecarStatus: vectorController.status/);
    assert.match(coverage,/tomographHubStorage: hubStore.state/);
    assert.match(social,/tomographExternalHeaderPhase: headerOwner.phase/);
    assert.doesNotMatch(read("widgets/TomographW.qml"),/browserActiveIdentityId|archiveRows|cameraCleanupQueueCount|selectedPath|fileEntries|remoteEntries|frameRect|bridgeObject/);
});

test("cold Git owners distinguish unmounted and do not expose repository contents or authority",()=>{
    const obs=O.gitOwnerObservation;
    const inactive={gitDiscovery:"NOT_MOUNTED",gitRefreshRead:"NOT_MOUNTED",gitControlAction:"NOT_MOUNTED"};
    assert.equal(obs("git-control-reader",inactive).activity,"NOT MOUNTED");
    assert.equal(obs("git-control-reader",{gitDiscovery:"SET",gitRefreshRead:"CLEAR",gitControlAction:"CLEAR"}).health,"UNKNOWN");
    assert.equal(obs("git-control-reader",{...inactive,gitDiscovery:"SET"}),null);
    assert.equal(obs("git-blame-owner",{gitBlameBusy:"private file"}),null);
    assert.equal(obs("github-work-items-owner",{githubIssuesBusy:"SET",githubPullsBusy:"CLEAR"}).health,"UNKNOWN");
    assert.equal(obs("git-conflict-editor",{gitConflictLoading:"SET",gitConflictBusy:"CLEAR"}).health,"UNKNOWN");
    assert.match(read("widgets/GitW.qml"),/tomographGitRefreshRead: gitService.refreshReadBusy/);
    assert.match(read("widgets/GitW.qml"),/tomographGithubPullsBusy: githubWorkItemsService.pullsBusy/);
    assert.doesNotMatch(read("widgets/TomographW.qml"),/repoRoot|originUrl|repositoryPath|selectedRunStatus|localJournalLoadRequested|\.execute\(|\.refresh\(\)/);
});
