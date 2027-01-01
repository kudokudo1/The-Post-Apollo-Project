// Session-local, fixed-capacity owner flag transition history.
// Sequence is the ordering authority; wall time is display evidence only.
function create() {
    return { slots: new Array(256), start: 0, size: 0, sequence: 0, last: Object.create(null) };
}
function valid(id, value) {
    if (id === "githubRepoReviewBusy") return ["NOT_MOUNTED","SET","CLEAR"].includes(value);
    if (id === "githubRepoProfileBusy") return ["NOT_MOUNTED","SET","CLEAR"].includes(value);
    if (id === "githubPullsBusy") return ["NOT_MOUNTED","SET","CLEAR"].includes(value);
    if (id === "githubIssuesBusy") return ["NOT_MOUNTED","SET","CLEAR"].includes(value);
    if (id === "githubProjectsBusy") return ["NOT_MOUNTED","SET","CLEAR"].includes(value);
    if (id === "githubWorkflowAction") return ["NOT_MOUNTED","SET","CLEAR"].includes(value);
    if (id === "githubWorkflowFactory") return ["NOT_MOUNTED","SET","CLEAR"].includes(value);
    if (id === "githubWorkflowInspector") return ["NOT_MOUNTED","SET","CLEAR"].includes(value);
    if (id === "githubWorkflowEvidence") return ["NOT_MOUNTED","SET","CLEAR"].includes(value);
    if (id === "githubWorkflowRefresh") return ["NOT_MOUNTED","SET","CLEAR"].includes(value);
    if (id === "gitTransferBusy") return ["NOT_MOUNTED","SET","CLEAR"].includes(value);
    if (id === "gitTransferPreview") return ["NOT_MOUNTED","SET","CLEAR"].includes(value);
    if (id === "gitConflictBusy") return ["NOT_MOUNTED","SET","CLEAR"].includes(value);
    if (id === "gitConflictLoading") return ["NOT_MOUNTED","SET","CLEAR"].includes(value);
    if (id === "gitRecoveryBusy") return ["NOT_MOUNTED","SET","CLEAR"].includes(value);
    if (id === "gitSnapshotBusy") return ["NOT_MOUNTED","SET","CLEAR"].includes(value);
    if (id === "gitBranchAction") return ["NOT_MOUNTED","SET","CLEAR"].includes(value);
    if (id === "gitBranchRefresh") return ["NOT_MOUNTED","SET","CLEAR"].includes(value);
    if (id === "gitChangesAction") return ["NOT_MOUNTED","SET","CLEAR"].includes(value);
    if (id === "gitChangesHunk") return ["NOT_MOUNTED","SET","CLEAR"].includes(value);
    if (id === "gitChangesPreview") return ["NOT_MOUNTED","SET","CLEAR"].includes(value);
    if (id === "gitChangesRefresh") return ["NOT_MOUNTED","SET","CLEAR"].includes(value);
    if (id === "gitBlameBusy") return ["NOT_MOUNTED","SET","CLEAR"].includes(value);
    if (id === "gitHistoryAction") return ["NOT_MOUNTED","SET","CLEAR"].includes(value);
    if (id === "gitHistoryReflog") return ["NOT_MOUNTED","SET","CLEAR"].includes(value);
    if (id === "gitHistoryQuery") return ["NOT_MOUNTED","SET","CLEAR"].includes(value);
    if (id === "gitHistoryDiff") return ["NOT_MOUNTED","SET","CLEAR"].includes(value);
    if (id === "gitHistoryDetail") return ["NOT_MOUNTED","SET","CLEAR"].includes(value);
    if (id === "gitHistoryRefresh") return ["NOT_MOUNTED","SET","CLEAR"].includes(value);
    if (id === "gitRepositoryAction") return ["NOT_MOUNTED","SET","CLEAR"].includes(value);
    if (id === "gitRepositoryRefresh") return ["NOT_MOUNTED","SET","CLEAR"].includes(value);
    if (id === "gitControlAction") return ["NOT_MOUNTED","SET","CLEAR"].includes(value);
    if (id === "gitRefreshRead") return ["NOT_MOUNTED","SET","CLEAR"].includes(value);
    if (id === "gitDiscovery") return ["NOT_MOUNTED","SET","CLEAR"].includes(value);
    if (id === "socialBrowserInspectionBusy") return typeof value === "boolean";
    if (id === "socialExternalHeaderPhase") return ["IDLE","PROBING","RELEASING","REDOCKING","ADMITTING","ACTIVE","REVOKING","RESTORING","HOLD"].includes(value);
    if (id === "companyVectorBridgeState") return ["DISABLED","WIRE_BOUND","NOT_BOUND","OPTIONAL_BRIDGE_UNAVAILABLE"].includes(value);
    if (id === "companyHubStorage") return ["NOT_MOUNTED","loading","ready","saving","error"].includes(value);
    if (id === "companyVectorSidecarStatus") return ["NOT_MOUNTED","RUNTIME NOT CHECKED","LAUNCHING","CLOSING","STARTED / NATIVE WINDOW UNVERIFIED","CLOSED","NOT INSTALLED","LAUNCH FAILED","HOST QT UNVERIFIED","QTLOCATION BUNDLE UNVERIFIED","HOST RUNTIME UNVERIFIED","RUNTIME IDENTITY REFUSED","EXITED / CHECK NATIVE INSTALL"].includes(value);
    if (id === "trashResearchBusy") return typeof value === "boolean";
    if (id === "trashSnapshotBusy") return typeof value === "boolean";
    if (id === "trashArchiveChainBusy") return typeof value === "boolean";
    if (id === "trashArchiveV2Busy") return typeof value === "boolean";
    if (id === "trashArchiveBusy") return typeof value === "boolean";
    if (id === "trashGioBusy") return typeof value === "boolean";
    if (id === "cameraZoomWebBusy") return typeof value === "boolean";
    if (id === "cameraCommandBusy") return typeof value === "boolean";
    if (id === "shelfFileEditRunning") return typeof value === "boolean";
    if (id === "shelfFileBrowseBusy") return typeof value === "boolean";
    if (id === "shelfMediaBrowseBusy") return typeof value === "boolean";
    if (id === "appRemoteScan") return ["NOT_MOUNTED","BUSY","CLEAR"].includes(value);
    if (id === "appFileSearch") return ["NOT_MOUNTED","BUSY","CLEAR"].includes(value);
    if (id === "appFileScan") return ["NOT_MOUNTED","BUSY","CLEAR"].includes(value);
    if (id === "hifiSharedMpdBusy") return typeof value === "boolean";
    if (id === "hifiOpticalMpdBusy") return typeof value === "boolean";
    if (id === "hifiRadioMpdBusy") return typeof value === "boolean";
    if (id === "hifiOwnedMpdBusy") return typeof value === "boolean";
    if (id === "hifiOpticalPhase") return ["NOT_OBSERVING","RESTARTING","STARTING","idle","starting","ready","unavailable","existing-unverified","UNKNOWN"].includes(value);
    if (id === "hifiRadioPhase") return ["NOT_OBSERVING","RESTARTING","STARTING","idle","starting","ready","unavailable","existing-unverified","UNKNOWN"].includes(value);
    if (id === "hifiLibraryPhase") return ["NOT_OBSERVING","RESTARTING","STARTING","idle","starting","ready","unavailable","existing-unverified","UNKNOWN"].includes(value);
    if (id === "apolloCordLayoutLoading") return typeof value === "boolean";
    if (id === "hardwareNameplateBusy") return typeof value === "boolean";
    if (id === "audioOutputPolicy") return ["unknown","up","down"].includes(value);
    if (id === "networkInternetPolicy") return ["unknown","reachable","impaired","NO_VERIFIED_LINK"].includes(value);
    if (id === "networkEthernetLink") return ["unknown","up","down","PAUSED"].includes(value);
    if (id === "networkWifiLink") return ["unknown","up","down","PAUSED"].includes(value);
    if (id === "timeMachineAutoRestoreBusy") return typeof value === "boolean";
    if (id === "timeMachineApplyBusy") return typeof value === "boolean";
    if (id === "timeMachineConfirmationBusy") return typeof value === "boolean";
    if (id === "timeMachineV2ReviewBusy") return typeof value === "boolean";
    if (id === "timeMachineLocalPreviewBusy") return typeof value === "boolean";
    if (id === "timeMachineMoveReviewBusy") return typeof value === "boolean";
    if (id === "timeMachineResolverBusy") return typeof value === "boolean";
    if (id === "timeMachineStoreBusy") return typeof value === "boolean";
    if (id === "timeMachineCaptureBusy") return typeof value === "boolean";
    if (id === "timeMachineSaveBusy") return typeof value === "boolean";
    if (id === "hospitalAssignmentOrchestrating") return typeof value === "boolean";
    if (id === "hospitalAssignmentWriting") return typeof value === "boolean";
    if (id === "hospitalAssignmentLoading") return typeof value === "boolean";
    if (id === "hospitalReportCatalogLoading") return typeof value === "boolean";
    if (id === "hospitalReportLoading") return typeof value === "boolean";
    if (id === "hospitalDispatchBusy") return typeof value === "boolean";
    if (id === "hospitalRuntimeFeedbackRunning") return typeof value === "boolean";
    if (id === "hospitalRuntimeQuickRunning") return typeof value === "boolean";
    if (id === "hospitalRuntimeCancelling") return typeof value === "boolean";
    if (id === "hospitalRuntimeRefreshing") return typeof value === "boolean";
    if (id === "hospitalRuntimeOperating") return typeof value === "boolean";
    if (id === "forestResidencyStatus") return ["NOT_CHECKED","CHECKING","OBSERVED","UNAVAILABLE","STALE"].includes(value);
    if (id === "forestInventoryStatus") return ["NOT_CHECKED","CHECKING","REACHABLE","UNAVAILABLE"].includes(value);
    if (id === "forestPreferencesStatus") return ["NOT_LOADED","LOADING","SAVING","READY","FAILED"].includes(value);
    if (id === "hifiDesktopMediaBusy") return typeof value === "boolean";
    if (id === "hifiLayoutStorage") return ["DISABLED","loading","empty","ready","saving","invalid","error"].includes(value);
    if (id === "hifiCuePhase") return ["off","starting","live","lost"].includes(value);
    if (id === "resourceStorageAlert") return ["UNKNOWN","NO_ACTIVE_ALERT","WARNING","CRITICAL"].includes(value);
    if (id === "resourceMemoryAlert") return ["UNKNOWN","NO_ACTIVE_ALERT","WARNING","CRITICAL"].includes(value);
    if (id === "notificationFavoritesHealth") return ["unknown","healthy","failed"].includes(value);
    if (id === "notificationPolicyHealth") return ["unknown","healthy","failed"].includes(value);
    if (id === "notificationHistoryHealth") return ["unknown","healthy","failed"].includes(value);
    if (id === "telemetryNoticeHealth") return ["unknown","healthy","failed"].includes(value);
    if (id === "appSupportHealth") return ["UNKNOWN","NO_ACTIVE_EVIDENCE","WARNING","PENDING_CLEARED","STALE"].includes(value);
    if (id === "financeSecPriceState") return ["NOT_MOUNTED","idle","loading","ready","failed","busy","setup"].includes(value);
    if (id === "financeSecDocumentState") return ["NOT_MOUNTED","idle","loading","ready","failed","busy"].includes(value);
    if (id === "financeSecState") return ["NOT_MOUNTED","idle","loading","ready","failed","setup"].includes(value);
    if (id === "financeCrawlState") return ["NOT_MOUNTED","idle","loading","ready","failed","missing"].includes(value);
    if (id === "financeMarketState") return ["NOT_MOUNTED","idle","loading","ready","failed"].includes(value);
    if (id === "financeBudgetState") return ["NOT_MOUNTED","idle","loading","ready","failed"].includes(value);
    if (id === "socialAccountStorage") return ["loading","ready","saving","error"].includes(value);
    if (id === "socialIdentityStorage") return ["loading","ready","empty","saving","unsupported","error"].includes(value);
    if (id === "taskStartupRoute") return ["CHECKING","LEGACY","SQLITE","BLOCKED"].includes(value);
    if (id === "updateOfferActivity") return ["IDLE","SCANNING","DEFERRING","SCAN_AND_DEFER"].includes(value);
    if (id === "displaySettingsBusy") return typeof value === "boolean";
    if (["weatherCacheStorage","weatherPlaceCacheStorage","weatherHistoryStorage","weatherEventArchiveStorage","weatherDossierStorage"].includes(id))
        return ["loading","ready","empty","saving","unsupported","error"].includes(value);
    if (id === "connectionsBrokerStatus") return ["NOT CHECKED","CHECKING","SERVICE_ACQUIRED","SERVICE_NOT_RUNNING","DBUS_PROBE_TOOL_MISSING","SESSION_BUS_UNAVAILABLE","UNEXPECTED_DBUS_RESPONSE","UNVERIFIED"].includes(value);
    if (id === "gitJournalState") return ["NOT_MOUNTED","REVIEW_UNAVAILABLE","ERROR_REPORTED","LOAD_REQUESTED","LOAD_NOT_REQUESTED"].includes(value);
    if (id === "widgetGeometryStorage") return ["loading","ready","empty","saving","unsupported","error"].includes(value);
    if (id === "swayOutputStatus") return ["idle","reading","sampled","unavailable"].includes(value);
    if (id === "cherryRuntimeOutcome") return ["NOT_MOUNTED","NEW","STARTING","RUNNING","ENDING","CLOSED","UNKNOWN_HOLD","UNREAPED"].includes(value);
    if (id === "voiceSessionPhase") return ["IDLE","LISTENING","THINKING","SPEAKING","PAUSED","CLOSING","HELD"].includes(value);
    if (id === "voiceCoordinatorState") return ["IDLE","TALK","TRANSCRIBE","READ","HELD","REVOKING","TRANSITIONING","RESOLVING_REPLY"].includes(value);
    if (id === "weatherRadioPhase") return ["shared","starting","ready","unavailable"].includes(value);
    if (id === "weatherRadioBusy") return typeof value === "boolean";
    if (id === "weatherRadioPlayback") return ["idle","play","pause"].includes(value);
    if (id === "applicationAudioLoading") return typeof value === "boolean";
    if (id === "knowledgeOutcome") return ["RUNNING","DRAINING","READY","FAILED","INVALID_RESPONSE","CANCELLED","TIMED_OUT"].includes(value);
    if (["connectionsPublicSources","connectionsKeyRequired","connectionsUnverifiedAccounts"].includes(id)) return Number.isSafeInteger(value) && value>=0;
    if (["soundBusy","soundLoaded","systemLoading","weatherLoading","weatherAqiLoading","spaceLoading"].includes(id)) return typeof value === "boolean";
    if (id==="hubLayoutIssue") return ["","INVALID_JSON","INVALID_LAYOUT","UNSUPPORTED_VERSION"].includes(value);
    if (["spatialRegistrations","favoriteMemberships","favoriteDetailMemberships","favoriteMonitorMemberships","favoriteTaskMemberships"].includes(id)) return Number.isSafeInteger(value) && value>=0;
    if (id === "todoStorage" || id === "notesStorage" || id === "placeStorage") return ["unchecked","loading","ready","empty","saving","unsupported","error"].includes(value);
    if (id === "notificationStorage") return ["loading","saving","clearing","parse-error","ready","new","load-error","saved","save-error"].includes(value);
    if (id === "alarmStorage") return ["loading","ready","empty","saving","error"].includes(value);
    if (id === "voiceState") return ["IDLE","STARTING","SPEAKING","STOPPING","FAILED"].includes(value);
    return ["voiceBusy","killEnabled","snapshotLoading","miniLoading","diagnosticBusy","diagnosticFaulted","archiveBusy","workflowBusy","memoryBusy","memoryWaiting","notificationActive","notificationHistoryEnabled","alarmEnabled","alarmRinging","notesAttachmentBusy"].includes(id) && typeof value === "boolean";
}
function append(bank, id, value, atMs) {
    if (!valid(id,value) || !Number.isSafeInteger(atMs) || atMs < 0 || bank.last[id] === value) return false;
    const initial = !Object.prototype.hasOwnProperty.call(bank.last,id);
    bank.last[id] = value;
    const row = {sequence: ++bank.sequence, id, value, atMs, initial};
    if (bank.size < bank.slots.length) {
        bank.slots[(bank.start + bank.size) % bank.slots.length] = row;
        bank.size++;
    } else {
        bank.slots[bank.start] = row;
        bank.start = (bank.start + 1) % bank.slots.length;
    }
    return true;
}
function snapshot(bank) {
    const rows = [];
    for (let i = 0; i < bank.size; i++) {
        const row = bank.slots[(bank.start+i)%bank.slots.length];
        rows.push({sequence:row.sequence,id:row.id,value:row.value,atMs:row.atMs,initial:row.initial});
    }
    return rows;
}

// Physical slot mapping. A group click selects its newest retained event.
function groupEvent(bank, group) {
    if (!Number.isInteger(group) || group < 0 || group >= 64) return null;
    let newest = null;
    for (let i=group*4;i<group*4+4;i++) {
        const row=bank.slots[i];
        if(row && (!newest || row.sequence>newest.sequence)) newest=row;
    }
    return newest ? {sequence:newest.sequence,id:newest.id,value:newest.value,atMs:newest.atMs,initial:newest.initial} : null;
}

// Constant-time lookup by stable sequence, never by shifting list index.
function eventAt(bank, sequence) {
    if (!bank || !Number.isSafeInteger(sequence) || sequence < 1
            || sequence > bank.sequence || sequence <= bank.sequence-bank.size) return null;
    const row=bank.slots[(sequence-1)%bank.slots.length];
    if (!row || row.sequence!==sequence) return null;
    return {sequence:row.sequence,id:row.id,value:row.value,atMs:row.atMs,initial:row.initial};
}
function stepEvent(bank, sequence, direction) {
    if (!bank || !bank.size || (direction!==-1 && direction!==1)) return null;
    if (sequence===0) return eventAt(bank, direction<0 ? bank.sequence : bank.sequence-bank.size+1);
    if (!eventAt(bank,sequence)) return null;
    return eventAt(bank,sequence+direction);
}

// Fixed service mapping; filtering never moves or removes physical slots.
function serviceFor(id) {
    if (id === "githubRepoReviewBusy") return "GITHUB_REPO_PROFILE";
    if (id === "githubRepoProfileBusy") return "GITHUB_REPO_PROFILE";
    if (id === "githubPullsBusy") return "GITHUB_WORK_ITEMS";
    if (id === "githubIssuesBusy") return "GITHUB_WORK_ITEMS";
    if (id === "githubProjectsBusy") return "GITHUB_PROJECTS";
    if (id === "githubWorkflowAction") return "GITHUB_WORKFLOW";
    if (id === "githubWorkflowFactory") return "GITHUB_WORKFLOW";
    if (id === "githubWorkflowInspector") return "GITHUB_WORKFLOW";
    if (id === "githubWorkflowEvidence") return "GITHUB_WORKFLOW";
    if (id === "githubWorkflowRefresh") return "GITHUB_WORKFLOW";
    if (id === "gitTransferBusy") return "GIT_TRANSFER";
    if (id === "gitTransferPreview") return "GIT_TRANSFER";
    if (id === "gitConflictBusy") return "GIT_CONFLICT";
    if (id === "gitConflictLoading") return "GIT_CONFLICT";
    if (id === "gitRecoveryBusy") return "GIT_RECOVERY";
    if (id === "gitSnapshotBusy") return "GIT_SNAPSHOT";
    if (id === "gitBranchAction") return "GIT_BRANCH_WORKSPACE";
    if (id === "gitBranchRefresh") return "GIT_BRANCH_WORKSPACE";
    if (id === "gitChangesAction") return "GIT_CHANGES";
    if (id === "gitChangesHunk") return "GIT_CHANGES";
    if (id === "gitChangesPreview") return "GIT_CHANGES";
    if (id === "gitChangesRefresh") return "GIT_CHANGES";
    if (id === "gitBlameBusy") return "GIT_BLAME";
    if (id === "gitHistoryAction") return "GIT_HISTORY";
    if (id === "gitHistoryReflog") return "GIT_HISTORY";
    if (id === "gitHistoryQuery") return "GIT_HISTORY";
    if (id === "gitHistoryDiff") return "GIT_HISTORY";
    if (id === "gitHistoryDetail") return "GIT_HISTORY";
    if (id === "gitHistoryRefresh") return "GIT_HISTORY";
    if (id === "gitRepositoryAction") return "GIT_REPOSITORY";
    if (id === "gitRepositoryRefresh") return "GIT_REPOSITORY";
    if (id === "gitControlAction") return "GIT_CONTROL";
    if (id === "gitRefreshRead") return "GIT_CONTROL";
    if (id === "gitDiscovery") return "GIT_CONTROL";
    if (id === "socialBrowserInspectionBusy") return "SOCIAL_BROWSER_READ";
    if (id === "socialExternalHeaderPhase") return "SOCIAL_HEADER";
    if (id === "companyVectorBridgeState") return "COMPANY_BRIDGE";
    if (id === "companyHubStorage") return "COMPANY_HUB";
    if (id === "companyVectorSidecarStatus") return "COMPANY_VECTOR";
    if (id === "trashResearchBusy") return "TRASH_RESEARCH";
    if (id === "trashSnapshotBusy") return "TRASH_ARCHIVE";
    if (id === "trashArchiveChainBusy") return "TRASH_ARCHIVE";
    if (id === "trashArchiveV2Busy") return "TRASH_ARCHIVE";
    if (id === "trashArchiveBusy") return "TRASH_ARCHIVE";
    if (id === "trashGioBusy") return "TRASH_GIO";
    if (id === "cameraZoomWebBusy") return "CAMERA_OWNER";
    if (id === "cameraCommandBusy") return "CAMERA_OWNER";
    if (id === "shelfFileEditRunning") return "SHELF_EDIT";
    if (id === "shelfFileBrowseBusy") return "SHELF_FILES";
    if (id === "shelfMediaBrowseBusy") return "SHELF_MEDIA";
    if (id === "appRemoteScan") return "APP_REMOTE";
    if (id === "appFileSearch") return "APP_FILES";
    if (id === "appFileScan") return "APP_FILES";
    if (id === "hifiSharedMpdBusy") return "HIFI_CONTROLLERS";
    if (id === "hifiOpticalMpdBusy") return "HIFI_CONTROLLERS";
    if (id === "hifiRadioMpdBusy") return "HIFI_CONTROLLERS";
    if (id === "hifiOwnedMpdBusy") return "HIFI_CONTROLLERS";
    if (id === "hifiOpticalPhase") return "HIFI_OPTICAL";
    if (id === "hifiRadioPhase") return "HIFI_RADIO";
    if (id === "hifiLibraryPhase") return "HIFI_LIBRARY";
    if (id === "apolloCordLayoutLoading") return "CORD_LAYOUT";
    if (id === "hardwareNameplateBusy") return "HARDWARE_NAMES";
    if (id === "audioOutputPolicy") return "AUDIO_OUTPUT";
    if (id === "networkInternetPolicy") return "NETWORK_INTERNET";
    if (id === "networkEthernetLink") return "NETWORK_LINK";
    if (id === "networkWifiLink") return "NETWORK_LINK";
    if (id === "timeMachineAutoRestoreBusy") return "TIME_RESTORE";
    if (id === "timeMachineApplyBusy") return "TIME_RESTORE";
    if (id === "timeMachineConfirmationBusy") return "TIME_REVIEW";
    if (id === "timeMachineV2ReviewBusy") return "TIME_REVIEW";
    if (id === "timeMachineLocalPreviewBusy") return "TIME_REVIEW";
    if (id === "timeMachineMoveReviewBusy") return "TIME_REVIEW";
    if (id === "timeMachineResolverBusy") return "TIME_REVIEW";
    if (id === "timeMachineStoreBusy") return "TIME_STORE";
    if (id === "timeMachineCaptureBusy") return "TIME_CAPTURE";
    if (id === "timeMachineSaveBusy") return "TIME_SAVE";
    if (id === "hospitalAssignmentOrchestrating") return "HOSPITAL_ASSIGNMENT";
    if (id === "hospitalAssignmentWriting") return "HOSPITAL_ASSIGNMENT";
    if (id === "hospitalAssignmentLoading") return "HOSPITAL_ASSIGNMENT";
    if (id === "hospitalReportCatalogLoading") return "HOSPITAL_REPORT_CATALOG";
    if (id === "hospitalReportLoading") return "HOSPITAL_REPORT";
    if (id === "hospitalDispatchBusy") return "HOSPITAL_DISPATCH";
    if (id === "hospitalRuntimeFeedbackRunning") return "HOSPITAL_RUNTIME";
    if (id === "hospitalRuntimeQuickRunning") return "HOSPITAL_RUNTIME";
    if (id === "hospitalRuntimeCancelling") return "HOSPITAL_RUNTIME";
    if (id === "hospitalRuntimeRefreshing") return "HOSPITAL_RUNTIME";
    if (id === "hospitalRuntimeOperating") return "HOSPITAL_RUNTIME";
    if (id === "forestResidencyStatus") return "FOREST_RESIDENCY";
    if (id === "forestInventoryStatus") return "FOREST_INVENTORY";
    if (id === "forestPreferencesStatus") return "FOREST_PREFS";
    if (id === "hifiDesktopMediaBusy") return "HIFI_DESKTOP_MEDIA";
    if (id === "hifiLayoutStorage") return "HIFI_LAYOUT";
    if (id === "hifiCuePhase") return "HIFI_CUE";
    if (id === "resourceStorageAlert") return "PRESSURE_ALERT";
    if (id === "resourceMemoryAlert") return "PRESSURE_ALERT";
    if (id === "notificationFavoritesHealth") return "NOTIFY_HEALTH";
    if (id === "notificationPolicyHealth") return "NOTIFY_HEALTH";
    if (id === "notificationHistoryHealth") return "NOTIFY_HEALTH";
    if (id === "telemetryNoticeHealth") return "TELEMETRY_HEALTH";
    if (id === "appSupportHealth") return "APP_SUPPORT_HEALTH";
    if (id === "financeSecPriceState") return "FINANCE_SEC_PRICE";
    if (id === "financeSecDocumentState") return "FINANCE_SEC_DOCUMENT";
    if (id === "financeSecState") return "FINANCE_SEC";
    if (id === "financeCrawlState") return "FINANCE_CRAWL";
    if (id === "financeMarketState") return "FINANCE_MARKET";
    if (id === "financeBudgetState") return "FINANCE_BUDGET";
    if (id === "socialAccountStorage") return "SOCIAL_ACCOUNT";
    if (id === "socialIdentityStorage") return "SOCIAL_IDENTITY";
    if (id === "taskStartupRoute") return "TASK_STARTUP";
    if (id === "updateOfferActivity") return "UPDATE_OFFERS";
    if (id === "displaySettingsBusy") return "DISPLAY_SETTINGS";
    if (id === "weatherCacheStorage") return "WX_CACHE";
    if (id === "weatherPlaceCacheStorage") return "WX_PLACE_CACHE";
    if (id === "weatherHistoryStorage") return "WX_HISTORY";
    if (id === "weatherEventArchiveStorage") return "WX_EVENT_ARCHIVE";
    if (id === "weatherDossierStorage") return "WX_DOSSIER_ARCHIVE";
    if (id === "connectionsBrokerStatus") return "CREDENTIAL_PROBE";
    if (id === "gitJournalState") return "GIT_JOURNAL";
    if (id === "widgetGeometryStorage") return "GEOMETRY_STORE";
    if (id === "swayOutputStatus") return "OUTPUT_OBSERVER";
    if (id === "cherryRuntimeOutcome") return "CHERRY_RUNTIME";
    if (id === "voiceSessionPhase") return "VOICE_SESSION";
    if (id === "voiceCoordinatorState") return "VOICE_MODES";
    if (id === "weatherRadioPhase") return "WEATHER_RADIO";
    if (id === "weatherRadioBusy") return "WEATHER_RADIO";
    if (id === "weatherRadioPlayback") return "WEATHER_RADIO";
    if (id === "applicationAudioLoading") return "APP_AUDIO";
    if (id === "knowledgeOutcome") return "KNOWLEDGE";
    if (id==="voiceState" || id==="voiceBusy") return "VOICE";
    if (id==="killEnabled") return "KILL";
    if (id==="snapshotLoading" || id==="miniLoading") return "TELEMETRY";
    if (["diagnosticBusy","diagnosticFaulted","archiveBusy","workflowBusy"].includes(id)) return "DIAG";
    if (id==="memoryBusy" || id==="memoryWaiting") return "MEMORY";
    if (["notificationActive","notificationHistoryEnabled","notificationStorage"].includes(id)) return "NOTIFY";
    if (["alarmEnabled","alarmRinging","alarmStorage"].includes(id)) return "ALARM";
    if (id==="todoStorage") return "TODO";
    if (id==="notesStorage" || id==="notesAttachmentBusy") return "NOTES";
    if (id==="placeStorage") return "PLACE";
    if (id==="spatialRegistrations") return "SPATIAL";
    if (["favoriteMemberships","favoriteDetailMemberships","favoriteMonitorMemberships","favoriteTaskMemberships"].includes(id)) return "FAVORITES";
    if (id==="hubLayoutIssue") return "HUB";
    if (["connectionsPublicSources","connectionsKeyRequired","connectionsUnverifiedAccounts"].includes(id)) return "CONNECT";
    if (id==="systemLoading") return "SYSTEM";
    if (id==="spaceLoading") return "SPACE";
    if (["weatherLoading","weatherAqiLoading"].includes(id)) return "WEATHER";
    if (["soundBusy","soundLoaded"].includes(id)) return "SOUND";
    return "";
}
function filters() { return ["ALL","GITHUB_REPO_PROFILE","GITHUB_WORK_ITEMS","GITHUB_PROJECTS","GITHUB_WORKFLOW","GIT_TRANSFER","GIT_CONFLICT","GIT_RECOVERY","GIT_SNAPSHOT","GIT_BRANCH_WORKSPACE","GIT_CHANGES","GIT_BLAME","GIT_HISTORY","GIT_REPOSITORY","GIT_CONTROL","SOCIAL_BROWSER_READ","SOCIAL_HEADER","COMPANY_BRIDGE","COMPANY_HUB","COMPANY_VECTOR","TRASH_RESEARCH","TRASH_ARCHIVE","TRASH_GIO","CAMERA_OWNER","SHELF_EDIT","SHELF_FILES","SHELF_MEDIA","APP_REMOTE","APP_FILES","HIFI_CONTROLLERS","HIFI_OPTICAL","HIFI_RADIO","HIFI_LIBRARY","CORD_LAYOUT","HARDWARE_NAMES","AUDIO_OUTPUT","NETWORK_INTERNET","NETWORK_LINK","TIME_RESTORE","TIME_REVIEW","TIME_STORE","TIME_CAPTURE","TIME_SAVE","HOSPITAL_ASSIGNMENT","HOSPITAL_REPORT_CATALOG","HOSPITAL_REPORT","HOSPITAL_DISPATCH","HOSPITAL_RUNTIME","FOREST_RESIDENCY","FOREST_INVENTORY","FOREST_PREFS","HIFI_DESKTOP_MEDIA","HIFI_LAYOUT","HIFI_CUE","PRESSURE_ALERT","NOTIFY_HEALTH","TELEMETRY_HEALTH","FINANCE_SEC_PRICE","FINANCE_SEC_DOCUMENT","FINANCE_SEC","FINANCE_CRAWL","FINANCE_MARKET","FINANCE_BUDGET","SOCIAL_ACCOUNT","SOCIAL_IDENTITY","TASK_STARTUP","UPDATE_OFFERS","DISPLAY_SETTINGS","VOICE","KILL","TELEMETRY","DIAG","MEMORY","NOTIFY","ALARM","TODO","NOTES","PLACE","SPATIAL","FAVORITES","HUB","CONNECT","SOUND","SYSTEM","WEATHER","SPACE","KNOWLEDGE","CHERRY_RUNTIME","VOICE_SESSION","VOICE_MODES","WEATHER_RADIO","APP_AUDIO","CREDENTIAL_PROBE","GIT_JOURNAL","GEOMETRY_STORE","OUTPUT_OBSERVER","WX_CACHE","WX_PLACE_CACHE","WX_HISTORY","WX_EVENT_ARCHIVE","WX_DOSSIER_ARCHIVE"]; }
function matches(row, filter) {
    return !!row && filters().includes(filter) && (filter==="ALL" || serviceFor(row.id)===filter);
}
// Read only while the activity face is mounted. One bounded scan, no row copies.
function filterSummary(bank, filter) {
    const groups=new Array(64).fill(0);
    let count=0, first=0, last=0;
    if (bank) for(let i=0;i<bank.slots.length;i++) {
        const row=bank.slots[i];
        if (!matches(row,filter)) continue;
        groups[Math.floor(i/4)]++;
        count++;
        if (!first || row.sequence<first) first=row.sequence;
        if (row.sequence>last) last=row.sequence;
    }
    return {groups,count,first,last};
}
function filteredGroup(bank, group, filter) {
    if (!bank || !Number.isInteger(group) || group<0 || group>=64) return null;
    let newest=0;
    for(let i=group*4;i<group*4+4;i++) {
        const row=bank.slots[i];
        if(matches(row,filter) && row.sequence>newest) newest=row.sequence;
    }
    return eventAt(bank,newest);
}
function filteredStep(bank, sequence, direction, filter) {
    if (!bank || !bank.size || !filters().includes(filter) || (direction!==-1 && direction!==1)) return null;
    const first=bank.sequence-bank.size+1, last=bank.sequence;
    if(sequence!==0 && !eventAt(bank,sequence)) return null;
    for(let n=sequence===0?(direction<0?last:first):sequence+direction;n>=first&&n<=last;n+=direction) {
        const row=bank.slots[(n-1)%bank.slots.length];
        if(row && row.sequence===n && matches(row,filter)) return eventAt(bank,n);
    }
    return null;
}

// Ordered event marks, not time-scaled intervals or measured CPU occupancy.
// Keep the full retained sequence domain even when a service filter is active.
function timeline(bank, filter) {
    const marks=[];
    const first=bank && bank.size ? bank.sequence-bank.size+1 : 0;
    const last=first ? bank.sequence : 0;
    if(first) for(let n=first;n<=last;n++) {
        const row=bank.slots[(n-1)%bank.slots.length];
        if(row && row.sequence===n && matches(row,filter))
            marks.push({sequence:n,lane:serviceFor(row.id),initial:row.initial});
    }
    return {first,last,marks};
}
// Pick the nearest mark on the clicked lane, never invent an observation.
function timelinePick(model,lane,fraction,tolerance) {
    if(!model || !filters().slice(1).includes(lane) || !Number.isFinite(fraction)
            || fraction<0 || fraction>1 || !Number.isFinite(tolerance) || tolerance<0) return 0;
    let best=0,distance=Infinity;
    const span=model.last-model.first+1;
    if(span<=0)return 0;
    for(const mark of model.marks) {
        if(mark.lane!==lane)continue;
        const d=Math.abs((mark.sequence-model.first+0.5)/span-fraction);
        if(d<=tolerance && (d<distance || (d===distance && mark.sequence>best))) {
            best=mark.sequence;distance=d;
        }
    }
    return best;
}

// Constant-time structural read. No event copies, no heap-byte estimate.
// Fixed scalar accounting for existing observation boundaries, never a new poll.
function createSelfAccounting() {
    return {reports:0,accepted:0,ignored:0,reads:0,reportTiming:newTiming(),readTiming:newTiming(),projectionTiming:newTiming(),frameTiming:newTiming(),paintTiming:newTiming()};
}
function newTiming() {
    return {count:0,totalMs:0,maxMs:null,lastMs:null,clockRejects:0};
}
function accountElapsed(timing, startedMs, endedMs) {
    const elapsed=endedMs-startedMs;
    if(!Number.isSafeInteger(elapsed)||elapsed<0) {
        timing.lastMs=null;
        timing.clockRejects++;
        return;
    }
    timing.count++;
    timing.totalMs+=elapsed;
    timing.lastMs=elapsed;
    timing.maxMs=timing.maxMs===null?elapsed:Math.max(timing.maxMs,elapsed);
}
function accountReport(accounting, accepted, startedMs, endedMs) {
    accounting.reports++;
    if(accepted)accounting.accepted++;
    else accounting.ignored++;
    accountElapsed(accounting.reportTiming,startedMs,endedMs);
}
function accountRead(accounting, startedMs, endedMs) {
    accounting.reads++;
    accountElapsed(accounting.readTiming,startedMs,endedMs);
}
function selfAccountingReport(accounting) {
    const copy=t=>({count:t.count,totalMs:t.totalMs,maxMs:t.maxMs,lastMs:t.lastMs,clockRejects:t.clockRejects});
    return {reports:accounting.reports,accepted:accounting.accepted,ignored:accounting.ignored,
        reads:accounting.reads,reportTiming:copy(accounting.reportTiming),readTiming:copy(accounting.readTiming),
        projectionTiming:copy(accounting.projectionTiming),frameTiming:copy(accounting.frameTiming),paintTiming:copy(accounting.paintTiming)};
}
function resourceUsage(bank) {
    if (!bank) return {status:"not-initialized",usage:null};
    return {status:"observed",usage:{
        allocatedSlots:bank.slots.length,
        occupiedSlots:bank.size,
        totalRecorded:bank.sequence,
        overwrittenEvents:bank.sequence-bank.size,
        observedChannels:Object.keys(bank.last).length,
        heapBytes:null
    }};
}

// A bounded time projection of retained reports. A line means last reported
// state, not process liveness. No extrapolation before the first retained report.
// Wall-clock reversals start a new display epoch; sequence remains authoritative.
function timeHistory(bank, filter, now, windowMs) {
    const rows = snapshot(bank || create());
    const end = Number.isSafeInteger(now) && now >= 0 ? now : 0;
    const span = Number.isSafeInteger(windowMs) && windowMs > 0 ? windowMs : 60000;
    const start = Math.max(0,end-span);
    let epoch = 0;
    for (let i=0;i<rows.length;i++) {
        if (i>0 && rows[i].atMs<rows[i-1].atMs) epoch=i;
        if (rows[i].atMs>end) epoch=i+1;
    }
    const lanes = filter==="ALL" ? filters().slice(1) : filters().slice(1).includes(filter) ? [filter] : [];
    const channels = Object.create(null);
    for (const row of rows.slice(epoch)) {
        if (!matches(row,filter) || row.atMs>end) continue;
        if (!channels[row.id]) channels[row.id]=[];
        channels[row.id].push(row);
    }
    const tracks=[], marks=[];
    for (const id of Object.keys(channels)) {
        const events=channels[id], segments=[];
        for (let i=0;i<events.length;i++) {
            const row=events[i], stop=i+1<events.length?events[i+1].atMs:end;
            if (stop>=start && row.atMs<=end)
                segments.push({from:Math.max(start,row.atMs),to:stop,value:row.value,sequence:row.sequence});
            if (row.atMs>=start) marks.push({atMs:row.atMs,sequence:row.sequence,id,lane:serviceFor(id),initial:row.initial});
        }
        tracks.push({id,lane:serviceFor(id),segments});
    }
    return {start,end,lanes,tracks,marks,clockDiscontinuity:epoch>0};
}
function timePick(model,lane,fraction,tolerance) {
    if (!model || (!model.lanes.includes(lane) && !model.tracks.some(t=>t.id===lane)) || !Number.isFinite(fraction) || fraction<0 || fraction>1 || !Number.isFinite(tolerance) || tolerance<0) return 0;
    const span=model.end-model.start;
    if(span<=0)return 0;
    let best=0,distance=Infinity;
    for(const mark of model.marks) {
        if(mark.lane!==lane && mark.id!==lane)continue;
        const d=Math.abs((mark.atMs-model.start)/span-fraction);
        if(d<=tolerance && (d<distance || (d===distance && mark.sequence>best))) {best=mark.sequence;distance=d;}
    }
    return best;
}

function timeTracks(model) {
    const rows=[];
    for (const lane of model.lanes) {
        const tracks=model.tracks.filter(t=>t.lane===lane);
        if (!tracks.length) rows.push({id:"",lane,segments:[]});
        else for(const t of tracks) rows.push(t);
    }
    return rows;
}
function channelLabel(id) {
    return id.replace(/([a-z0-9])([A-Z])/g,"$1 $2").toUpperCase();
}

 // Fixed channel identities are independent of data updates and time windows.
function channelIds(filter) {
    return ["displaySettingsBusy","githubRepoReviewBusy","githubRepoProfileBusy","githubPullsBusy","githubIssuesBusy","githubProjectsBusy","githubWorkflowAction","githubWorkflowFactory","githubWorkflowInspector","githubWorkflowEvidence","githubWorkflowRefresh","gitTransferBusy","gitTransferPreview","gitConflictBusy","gitConflictLoading","gitRecoveryBusy","gitSnapshotBusy","gitBranchAction","gitBranchRefresh","gitChangesAction","gitChangesHunk","gitChangesPreview","gitChangesRefresh","gitBlameBusy","gitHistoryAction","gitHistoryReflog","gitHistoryQuery","gitHistoryDiff","gitHistoryDetail","gitHistoryRefresh","gitRepositoryAction","gitRepositoryRefresh","gitControlAction","gitRefreshRead","gitDiscovery","socialBrowserInspectionBusy","socialExternalHeaderPhase","companyVectorBridgeState","companyHubStorage","companyVectorSidecarStatus","trashResearchBusy","trashSnapshotBusy","trashArchiveChainBusy","trashArchiveV2Busy","trashArchiveBusy","trashGioBusy","cameraZoomWebBusy","cameraCommandBusy","shelfFileEditRunning","shelfFileBrowseBusy","shelfMediaBrowseBusy","appRemoteScan","appFileSearch","appFileScan","hifiSharedMpdBusy","hifiOpticalMpdBusy","hifiRadioMpdBusy","hifiOwnedMpdBusy","hifiOpticalPhase","hifiRadioPhase","hifiLibraryPhase","apolloCordLayoutLoading","hardwareNameplateBusy","audioOutputPolicy","networkInternetPolicy","networkEthernetLink","networkWifiLink","timeMachineAutoRestoreBusy","timeMachineApplyBusy","timeMachineConfirmationBusy","timeMachineV2ReviewBusy","timeMachineLocalPreviewBusy","timeMachineMoveReviewBusy","timeMachineResolverBusy","timeMachineStoreBusy","timeMachineCaptureBusy","timeMachineSaveBusy","hospitalAssignmentOrchestrating","hospitalAssignmentWriting","hospitalAssignmentLoading","hospitalReportCatalogLoading","hospitalReportLoading","hospitalDispatchBusy","hospitalRuntimeFeedbackRunning","hospitalRuntimeQuickRunning","hospitalRuntimeCancelling","hospitalRuntimeRefreshing","hospitalRuntimeOperating","forestResidencyStatus","forestInventoryStatus","forestPreferencesStatus","hifiDesktopMediaBusy","hifiLayoutStorage","hifiCuePhase","resourceStorageAlert","resourceMemoryAlert","notificationFavoritesHealth","notificationPolicyHealth","notificationHistoryHealth","telemetryNoticeHealth","appSupportHealth","financeSecPriceState","financeSecDocumentState","financeSecState","financeCrawlState","financeMarketState","financeBudgetState","socialAccountStorage","socialIdentityStorage","taskStartupRoute","updateOfferActivity","voiceState","voiceBusy","killEnabled","snapshotLoading","miniLoading","diagnosticBusy","diagnosticFaulted","archiveBusy","workflowBusy","memoryBusy","memoryWaiting","notificationActive","notificationHistoryEnabled","notificationStorage","alarmEnabled","alarmRinging","alarmStorage","todoStorage","notesStorage","notesAttachmentBusy","placeStorage","spatialRegistrations","favoriteMemberships","favoriteDetailMemberships","favoriteMonitorMemberships","favoriteTaskMemberships","hubLayoutIssue","connectionsPublicSources","connectionsKeyRequired","connectionsUnverifiedAccounts","soundBusy","soundLoaded","systemLoading","weatherLoading","weatherAqiLoading","spaceLoading","knowledgeOutcome","cherryRuntimeOutcome","voiceSessionPhase","voiceCoordinatorState","weatherRadioPhase","weatherRadioBusy","weatherRadioPlayback","applicationAudioLoading","connectionsBrokerStatus","gitJournalState","widgetGeometryStorage","swayOutputStatus","weatherCacheStorage","weatherPlaceCacheStorage","weatherHistoryStorage","weatherEventArchiveStorage","weatherDossierStorage"].filter(id=>filter==="ALL" || serviceFor(id)===filter);
}
function graphTrack(model,id) {
    const t=model.tracks.find(t=>t.id===id);
    return t || {id,lane:serviceFor(id),segments:[]};
}
// Explicit time geometry; retain missing intervals and exact step transitions.
// Strings are categorical reports, never invented numerical values.
function graphRuns(track,start,end,width,height) {
    if (!(end>start && width>0 && height>6)) return [];
    const segments=track.segments;
    const numbers=segments.filter(s=>typeof s.value==="number").map(s=>s.value);
    const max=Math.max(1,...numbers);
    const x=t=>Math.max(0,Math.min(width,(t-start)/(end-start)*width));
    const y=v=>typeof v==="boolean" ? (v?4:height-4) : typeof v==="number" ? height-4-v/max*(height-8) : height/2;
    const runs=[];
    for(let i=0;i<segments.length;i++){
        const s=segments[i], prev=segments[i-1];
        const points=[];
        if(prev && prev.to===s.from && typeof s.value!=="string" && typeof prev.value!=="string")
            points.push({x:x(s.from),y:y(prev.value)});
        points.push({x:x(s.from),y:y(s.value)},{x:x(s.to),y:y(s.value)});
        runs.push({points,value:s.value});
    }
    return runs;
}

 // Paint input contains only visible geometry, not the changing wall clock.
 // A stable string prevents redundant QML repaint notifications.
function paintFrame(model,id,width,height,selectedSequence) {
    const span=model.end-model.start;
    if(!(span>0 && width>0 && height>6))return JSON.stringify({runs:[],marks:[]});
    const runs=graphRuns(graphTrack(model,id),model.start,model.end,width,height);
    const marks=model.marks.filter(m=>m.id===id).map(m=>({
        x:Math.min(width-1,Math.max(0,(m.atMs-model.start)/span*width)),
        selected:m.sequence===selectedSequence
    }));
    return JSON.stringify({runs,marks});
}

 // Both snapshots belong to the same resident Tomograph owner.
function selfInterval(before, after) {
    const invalid=status=>({status:status,elapsedMs:null,rows:[]});
    if(!before||!after||!before.observation||!after.observation)return invalid("no-pair");
    const elapsed=after.atMs-before.atMs;
    if(!Number.isSafeInteger(before.atMs)||!Number.isSafeInteger(after.atMs)||!Number.isSafeInteger(elapsed)||elapsed<=0)return invalid("invalid-clock");
    const delta=(a,b,k)=>Number.isSafeInteger(a[k])&&Number.isSafeInteger(b[k])&&a[k]>=0&&b[k]>=a[k]?b[k]-a[k]:null;
    const a=before.observation,b=after.observation;
    const counts={};
    for(const k of ["reports","accepted","ignored","reads"]) {
        counts[k]=delta(a,b,k);
        if(counts[k]===null)return invalid("counter-reset");
    }
    if(counts.accepted+counts.ignored!==counts.reports)return invalid("counter-reset");
    const rows=[];
    for(const k of ["reportTiming","readTiming","projectionTiming","frameTiming","paintTiming"]) {
        const x=a[k],y=b[k];
        if(!x||!y){rows.push({id:k,count:null,totalMs:null,clockRejects:null,rate:null});continue;}
        const count=delta(x,y,"count"), total=delta(x,y,"totalMs"), rejects=delta(x,y,"clockRejects");
        if(count===null||total===null||rejects===null||(count===0&&total!==0))return invalid("counter-reset");
        rows.push({id:k,count:count,totalMs:count>0?total:null,clockRejects:rejects,rate:(count+rejects)*1000/elapsed});
    }
    return {status:"observed",elapsedMs:elapsed,counts:counts,rows:rows};
}

 // Selection depends on fixed channel identity, never on report arrival.
function selectedChannel(ids, requested) {
    return ids.includes(requested) ? requested : ids.length ? ids[0] : "";
}
function displayChannels(ids, requested, showAll) {
    if(showAll)return ids;
    const selected=selectedChannel(ids,requested);
    return selected?[selected]:[];
}
function channelDescription(id) {
    const descriptions={
        displaySettingsBusy:"Existing display settings operation busy flag; no display data or action.",
        updateOfferActivity:"Existing offer scan/defer child activity only; no offer tokens, packages or update action.",
        taskStartupRoute:"Existing one-shot storage route selection, not provider availability or write authority.",
        socialIdentityStorage:"Local identity storage state only; not identity contents, authentication or credentials.",
        socialAccountStorage:"Local account alias metadata storage lifecycle only; no account names, credentials or sign-in status.",
        financeBudgetState:"Existing Finance reader lifecycle only; no records, requests, amounts, credentials, or activation.",
        financeMarketState:"Existing Finance reader lifecycle only; no records, requests, amounts, credentials, or activation.",
        financeCrawlState:"Existing Finance reader lifecycle only; no records, requests, amounts, credentials, or activation.",
        financeSecState:"Existing Finance reader lifecycle only; no records, requests, amounts, credentials, or activation.",
        financeSecDocumentState:"Existing Finance reader lifecycle only; no records, requests, amounts, credentials, or activation.",
        financeSecPriceState:"Existing Finance reader lifecycle only; no records, requests, amounts, credentials, or activation.",
        telemetryNoticeHealth:"Existing completed-sample health policy; not a new sample or current hardware health.",
        appSupportHealth:"Latest bounded GTK portal timeout/pending evidence only; no raw journal, request tokens, application-health verdict or service action.",
        notificationHistoryHealth:"Last observed storage outcome per history, policy and favorites; not a new load or save.",
        notificationPolicyHealth:"Last observed storage outcome per history, policy and favorites; not a new load or save.",
        notificationFavoritesHealth:"Last observed storage outcome per history, policy and favorites; not a new load or save.",
        resourceMemoryAlert:"Existing sustained notification policy state; not utilization, capacity or live pressure measurement.",
        resourceStorageAlert:"Existing sustained notification policy state; not utilization, capacity or live pressure measurement.",
        hifiCuePhase:"Existing CUE lease phase only; no output device or track content, no lease action.",
        hifiLayoutStorage:"Existing presentation storage lifecycle only, without geometry or display identifiers.",
        hifiDesktopMediaBusy:"Existing explicit bridge request busy flag only; no file paths, contents, receipts or placement.",
        forestPreferencesStatus:"Existing local preference owner lifecycle only; no preferences, model identities, or runtime authority.",
        forestInventoryStatus:"Existing explicit inventory observation status; not inference readiness or a fresh scan.",
        forestResidencyStatus:"Existing residency observation status, including expiry; not model identities, resource use, or permission.",
        hospitalRuntimeOperating:"Selected Hospital runtime owner flags only; not a roster, clinical records, process IDs or proof of live authority.",
        hospitalRuntimeRefreshing:"Selected Hospital runtime owner flags only; not a roster, clinical records, process IDs or proof of live authority.",
        hospitalRuntimeCancelling:"Selected Hospital runtime owner flags only; not a roster, clinical records, process IDs or proof of live authority.",
        hospitalRuntimeQuickRunning:"Selected Hospital runtime owner flags only; not a roster, clinical records, process IDs or proof of live authority.",
        hospitalRuntimeFeedbackRunning:"Selected Hospital runtime owner flags only; not a roster, clinical records, process IDs or proof of live authority.",
        hospitalDispatchBusy:"Existing dispatch busy flag only; no room, session, message, specialist, result or command.",
        hospitalReportLoading:"Existing room report-list loading flag only; no reports, counts, identities or new read.",
        hospitalReportCatalogLoading:"Existing report catalog loading flag only; no catalog rows or receipt content.",
        hospitalAssignmentLoading:"Existing assignment read/write/orchestration flags only; no assignment content, operation names, permissions or dispatch.",
        hospitalAssignmentWriting:"Existing assignment read/write/orchestration flags only; no assignment content, operation names, permissions or dispatch.",
        hospitalAssignmentOrchestrating:"Existing assignment read/write/orchestration flags only; no assignment content, operation names, permissions or dispatch.",
        timeMachineSaveBusy:"Existing Save Bridge workflow busy flag only; no save actions, checkpoint content, geometry or keys.",
        timeMachineCaptureBusy:"Existing capture workflow busy flag only; no windows, display topology, paths or capture action.",
        timeMachineStoreBusy:"Existing checkpoint-store operation busy flag only; no stored records or operation details.",
        timeMachineResolverBusy:"Distinct existing resolver, move review, local preview, V2 review and confirmation operation flags; not authority, applied geometry or checkpoint content.",
        timeMachineMoveReviewBusy:"Distinct existing resolver, move review, local preview, V2 review and confirmation operation flags; not authority, applied geometry or checkpoint content.",
        timeMachineLocalPreviewBusy:"Distinct existing resolver, move review, local preview, V2 review and confirmation operation flags; not authority, applied geometry or checkpoint content.",
        timeMachineV2ReviewBusy:"Distinct existing resolver, move review, local preview, V2 review and confirmation operation flags; not authority, applied geometry or checkpoint content.",
        timeMachineConfirmationBusy:"Distinct existing resolver, move review, local preview, V2 review and confirmation operation flags; not authority, applied geometry or checkpoint content.",
        timeMachineApplyBusy:"Existing single-apply and automatic restore operation flags, not success, launch permission or desktop state.",
        timeMachineAutoRestoreBusy:"Existing single-apply and automatic restore operation flags, not success, launch permission or desktop state.",
        networkWifiLink:"Last local Wi-Fi/Ethernet link policy observations; no network names, addresses, signal metrics, or new polling.",
        networkEthernetLink:"Last local Wi-Fi/Ethernet link policy observations; no network names, addresses, signal metrics, or new polling.",
        networkInternetPolicy:"Existing bounded external-probe policy observation only; not whole-Internet health, a gateway measurement or a new probe.",
        audioOutputPolicy:"Last default-output readiness policy observation; no sink name, volume, control or new sample.",
        hardwareNameplateBusy:"Existing presentation-cache worker busy flag only; no model, hardware handle, fingerprint or resource measurement.",
        apolloCordLayoutLoading:"Existing cord layout worker/roster loading flag only; no cord positions, assignments or mutations.",
        hifiLibraryPhase:"Role-specific managed library owner state; stopped observation is distinct from ready/idle. No peer, media path, track or start action.",
        hifiRadioPhase:"Role-specific managed radio owner state; no peer, station, audio route or restart action.",
        hifiOpticalPhase:"Role-specific managed optical owner state; no disc, file, peer or start action.",
        hifiOwnedMpdBusy:"Four distinct existing non-snapshot command busy flags; no playback payload, route identifiers, queue, media path or request.",
        hifiRadioMpdBusy:"Four distinct existing non-snapshot command busy flags; no playback payload, route identifiers, queue, media path or request.",
        hifiOpticalMpdBusy:"Four distinct existing non-snapshot command busy flags; no playback payload, route identifiers, queue, media path or request.",
        hifiSharedMpdBusy:"Four distinct existing non-snapshot command busy flags; no playback payload, route identifiers, queue, media path or request.",
        appFileScan:"Existing cold App Control file service scan/search flags only; no directories, queries, contents, activation or access grant.",
        appFileSearch:"Existing cold App Control file service scan/search flags only; no directories, queries, contents, activation or access grant.",
        appRemoteScan:"Existing cold remote inventory scan flag only; no hosts, account names, SSH parameters or connection action.",
        shelfMediaBrowseBusy:"Existing descriptor-pinned media browse scan flag, distinct from ordinary files; no paths or records.",
        shelfFileBrowseBusy:"Existing ordinary-file browse scan flag, distinct from media; no directory identity, paths or entries.",
        shelfFileEditRunning:"Existing explicit edit worker running flag; no edit request, receipt, file path, filename or write authority.",
        cameraCommandBusy:"Existing Camera command and Zoom web helper busy flags only. No recording status assertion, media data, paths, capture or browser control.",
        cameraZoomWebBusy:"Existing Camera command and Zoom web helper busy flags only. No recording status assertion, media data, paths, capture or browser control.",
        trashGioBusy:"Existing GIO Trash request busy flag only; no paths, revision, entries, recovery receipt, restore or destructive operation.",
        trashArchiveBusy:"Existing independent index, copy index, chain audit and snapshot request flags only. No record bodies, copy identifiers, audit result, or snapshot authority.",
        trashArchiveV2Busy:"Existing independent index, copy index, chain audit and snapshot request flags only. No record bodies, copy identifiers, audit result, or snapshot authority.",
        trashArchiveChainBusy:"Existing independent index, copy index, chain audit and snapshot request flags only. No record bodies, copy identifiers, audit result, or snapshot authority.",
        trashSnapshotBusy:"Existing independent index, copy index, chain audit and snapshot request flags only. No record bodies, copy identifiers, audit result, or snapshot authority.",
        trashResearchBusy:"Existing managed research-copy request busy flag only. No content, IDs, burn scope, deletion or revision access.",
        companyVectorSidecarStatus:"Existing loaded Company Coverage sidecar status, not native embedding or child authority; optional Coverage unmounted distinct.",
        companyHubStorage:"Existing optional Coverage hub storage lifecycle; no locations, hub records, identities, permissions or new load.",
        companyVectorBridgeState:"Existing optional bridge enabled/wire-bound projection; no geometry, native child PID, launch intent, input admission or pixel verification.",
        socialExternalHeaderPhase:"Existing header transition phase, including HOLD; no external window identifiers, identity, geometry or operation.",
        socialBrowserInspectionBusy:"Existing read-only browser-inspection busy flag; no authentication state, account, browser identity, host window or new inspection.",
        gitDiscovery:"Existing cold Git repository discovery, settled refresh and action flags; no repository path, command, credentials or new request.",
        gitRefreshRead:"Existing cold Git repository discovery, settled refresh and action flags; no repository path, command, credentials or new request.",
        gitControlAction:"Existing cold Git repository discovery, settled refresh and action flags; no repository path, command, credentials or new request.",
        gitRepositoryRefresh:"Existing repository view refresh and action flags only; no remotes, paths, action names or permission.",
        gitRepositoryAction:"Existing repository view refresh and action flags only; no remotes, paths, action names or permission.",
        gitHistoryRefresh:"Existing history, detail, diff, query, reflog and action flags only; no revision, commit, diff, query, or write content.",
        gitHistoryDetail:"Existing history, detail, diff, query, reflog and action flags only; no revision, commit, diff, query, or write content.",
        gitHistoryDiff:"Existing history, detail, diff, query, reflog and action flags only; no revision, commit, diff, query, or write content.",
        gitHistoryQuery:"Existing history, detail, diff, query, reflog and action flags only; no revision, commit, diff, query, or write content.",
        gitHistoryReflog:"Existing history, detail, diff, query, reflog and action flags only; no revision, commit, diff, query, or write content.",
        gitHistoryAction:"Existing history, detail, diff, query, reflog and action flags only; no revision, commit, diff, query, or write content.",
        gitBlameBusy:"Existing blame read busy flag; no author, file, line or commit data.",
        gitChangesRefresh:"Existing changes refresh, preview, hunk and action flags only; no diff, file, stage or write action.",
        gitChangesPreview:"Existing changes refresh, preview, hunk and action flags only; no diff, file, stage or write action.",
        gitChangesHunk:"Existing changes refresh, preview, hunk and action flags only; no diff, file, stage or write action.",
        gitChangesAction:"Existing changes refresh, preview, hunk and action flags only; no diff, file, stage or write action.",
        gitBranchRefresh:"Existing branch-workspace refresh/action flags only; no branch name, repository path or operation authority.",
        gitBranchAction:"Existing branch-workspace refresh/action flags only; no branch name, repository path or operation authority.",
        gitSnapshotBusy:"Existing repository snapshot busy flag only; no checkpoint, repository or snapshot content.",
        gitRecoveryBusy:"Existing recovery owner busy flag only; no journal record, recovery target or restore action.",
        gitConflictLoading:"Existing conflict editor loading and operation flags only; no conflict payload or file content.",
        gitConflictBusy:"Existing conflict editor loading and operation flags only; no conflict payload or file content.",
        gitTransferPreview:"Existing transfer preview and operation flags only; no source/target, patch or transfer receipt.",
        gitTransferBusy:"Existing transfer preview and operation flags only; no source/target, patch or transfer receipt.",
        githubWorkflowRefresh:"Existing workflow refresh, evidence, inspector, factory and operation flags only; no repository, run, logs, credentials or new workflow action.",
        githubWorkflowEvidence:"Existing workflow refresh, evidence, inspector, factory and operation flags only; no repository, run, logs, credentials or new workflow action.",
        githubWorkflowInspector:"Existing workflow refresh, evidence, inspector, factory and operation flags only; no repository, run, logs, credentials or new workflow action.",
        githubWorkflowFactory:"Existing workflow refresh, evidence, inspector, factory and operation flags only; no repository, run, logs, credentials or new workflow action.",
        githubWorkflowAction:"Existing workflow refresh, evidence, inspector, factory and operation flags only; no repository, run, logs, credentials or new workflow action.",
        githubProjectsBusy:"Existing projects owner busy flag only; no project, organization, records or provider call.",
        githubIssuesBusy:"Existing issue and pull request list flags only; no records, comments, repository names or new read.",
        githubPullsBusy:"Existing issue and pull request list flags only; no records, comments, repository names or new read.",
        githubRepoProfileBusy:"Existing profile and review owner busy flags only; no repository identity, contents, profile or authority.",
        githubRepoReviewBusy:"Existing profile and review owner busy flags only; no repository identity, contents, profile or authority.",
        weatherCacheStorage:"The existing persistent weather cache's storage state; not a live provider request or record contents.",
        weatherPlaceCacheStorage:"The existing per-place cache's storage state; no coordinates or location records.",
        weatherHistoryStorage:"The bounded live-history writer's storage state; no weather observations or historical payloads.",
        weatherEventArchiveStorage:"The Weather event archive's storage state; no events, identifiers or records.",
        weatherDossierStorage:"The Weather dossier archive's storage state; no reports, paths or dossier content.",
        connectionsBrokerStatus:"Broker's existing capability-probe result; no credential unlock, grant or new probe.",
        gitJournalState:"Git's current journal client availability and load request report; not evidence of a successful read or durable write.",
        widgetGeometryStorage:"Shell-owned widget geometry store reports its storage state; no saved coordinates or records.",
        swayOutputStatus:"Sway output observer reports request state; not live output or placement proof.",
        cherryRuntimeOutcome:"Cherry development loader's reported runtime outcome; not whole-Forest process health.",
        voiceSessionPhase:"Reported conversational audio session phase; no transcript or model request content.",
        voiceCoordinatorState:"Reported Cherry audio coordination mode or transition; does not grant audio custody.",
        weatherRadioPhase:"Weather-owned radio controller phase, not a station identity.",
        weatherRadioBusy:"Weather radio owner reports work in progress, not measured resource usage.",
        weatherRadioPlayback:"Bounded Weather-owned deck playback state; not proof of audible output.",
        applicationAudioLoading:"Hub's existing application-audio owner reports its refresh loading flag.",
        voiceState:"Speech synthesis lifecycle reported by Hyper Voice.",
        voiceBusy:"Whether the speech owner reports work in progress.",
        killEnabled:"Whether process collection is admitted; not proof that a collector is running.",
        snapshotLoading:"Whether the primary process census reports a collection in progress.",
        miniLoading:"Whether the primary short-history sampler reports collection in progress.",
        diagnosticBusy:"Whether the APOLLO CONSOLE diagnostic capture reports work in progress.",
        diagnosticFaulted:"Whether the diagnostic owner reports a fault.",
        archiveBusy:"Whether diagnostic archive work is reported in progress.",
        workflowBusy:"Whether workflow catalog work is reported in progress.",
        memoryBusy:"Whether a memory operation is reported in progress.",
        memoryWaiting:"Whether a memory operation reports waiting for authorization.",
        notificationActive:"Whether active notifications are reported present.",
        notificationHistoryEnabled:"Whether notification history is enabled.",
        notificationStorage:"Reported notification history storage state.",
        alarmEnabled:"Whether the alarm is armed.",
        alarmRinging:"Whether the alarm owner reports ringing.",
        alarmStorage:"Reported alarm storage state.",
        todoStorage:"Reported checklist storage state.",
        notesStorage:"Reported notes storage state.",
        notesAttachmentBusy:"Whether a notes attachment operation reports work in progress.",
        placeStorage:"Reported location-context storage state.",
        spatialRegistrations:"Number of registered widget entries, not running processes.",
        favoriteMemberships:"Number of general favorite memberships.",
        favoriteDetailMemberships:"Number of detail favorite memberships.",
        favoriteMonitorMemberships:"Number of monitor favorite memberships.",
        favoriteTaskMemberships:"Number of task favorite memberships.",
        hubLayoutIssue:"Reported Hub layout validation issue; empty means no issue reported.",
        connectionsPublicSources:"Count of registered public connection sources.",
        connectionsKeyRequired:"Count of connection entries requiring keys.",
        connectionsUnverifiedAccounts:"Count of accounts reported as unverified.",
        knowledgeOutcome:"Owner-reported retrieval lifecycle; not service health or CPU occupancy.",
        soundBusy:"Whether the sound library reports work in progress.",
        soundLoaded:"Whether the sound catalog is reported loaded.",
        systemLoading:"Existing shared system collector acquisition loading flag; not CPU occupancy.",
        weatherLoading:"Shared primary or fallback weather request loading flag.",
        weatherAqiLoading:"Shared air-quality request loading flag.",
        spaceLoading:"At least one existing shared Space Weather request is loading."
    };
    return descriptions[id]||"No channel description available.";
}
function channelValueText(id, value) {
    if(value===undefined||value===null)return "No report in this window";
    if(typeof value==="number")return String(value)+" entries";
    if(typeof value==="string")return value||"No issue reported";
    if(typeof value==="boolean"){
        const labels={
            weatherRadioBusy:["No work reported","Busy"],applicationAudioLoading:["Not refreshing","Refreshing"],
            voiceBusy:["Not busy","Busy"],killEnabled:["Collection disabled","Collection enabled"],
            snapshotLoading:["Not loading","Loading"],miniLoading:["Not loading","Loading"],
            diagnosticBusy:["Not busy","Busy"],diagnosticFaulted:["No fault reported","Fault reported"],
            archiveBusy:["Not busy","Busy"],workflowBusy:["Not busy","Busy"],
            memoryBusy:["Not busy","Busy"],memoryWaiting:["Not waiting","Waiting"],
            notificationActive:["None reported","Present"],notificationHistoryEnabled:["Disabled","Enabled"],
            alarmEnabled:["Disarmed","Armed"],alarmRinging:["Not ringing","Ringing"],
            notesAttachmentBusy:["Not busy","Busy"],soundBusy:["Not busy","Busy"],soundLoaded:["Not loaded","Loaded"],systemLoading:["Not acquiring","Acquiring"],weatherLoading:["Not acquiring","Acquiring"],weatherAqiLoading:["Not acquiring","Acquiring"],spaceLoading:["Not acquiring","Acquiring"]
        };
        const pair=labels[id]||["False","True"];
        return pair[value?1:0];
    }
    return "Unsupported report";
}

function selfComparisonReadings(reference,latest) {
    const a=reference&&reference.observation,b=latest&&latest.observation;
    const interval=selfInterval(reference,latest);
    const valid=interval.status==="observed";
    const value=(o,k)=>o&&Number.isSafeInteger(o[k])?o[k]:null;
    const rows=[{label:"REPORT COUNTS",status:interval.status,rate:null,metrics:
        [["Reports received","reports"],["Recorded reports","accepted"],["Ignored reports","ignored"],["Completed accounting reads","reads"]].map(pair=>({label:pair[0],unit:"",reference:value(a,pair[1]),latest:value(b,pair[1]),difference:valid?interval.counts[pair[1]]:null}))}];
    const time=t=>t&&t.count>0?t.totalMs:null;
    const labels={reportTiming:"REPORT HANDLER",readTiming:"ACCOUNTING READ",projectionTiming:"TIMELINE PROJECTION",frameTiming:"GRAPH FRAME BUILD",paintTiming:"TRACE PAINT"};
    for(const k of Object.keys(labels)){
        const x=a&&a[k],y=b&&b[k],d=interval.rows.find(row=>row.id===k);
        rows.push({label:labels[k],status:interval.status,rate:d?d.rate:null,metrics:[
            {label:"Timed calls",unit:"",reference:value(x,"count"),latest:value(y,"count"),difference:d?d.count:null},
            {label:"Measured duration",unit:"ms",reference:time(x),latest:time(y),difference:d?d.totalMs:null},
            {label:"Rejected clock samples",unit:"",reference:value(x,"clockRejects"),latest:value(y,"clockRejects"),difference:d?d.clockRejects:null}
        ]});
    }
    return rows;
}
