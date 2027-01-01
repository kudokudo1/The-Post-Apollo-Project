// Read-only interpretation of owner-reported lifecycle, not process liveness.
// IDLE does not establish health; FAILED reports a failed request, not a diagnosis.
function voiceObservation(state, busy) {
    if (typeof busy !== "boolean" || ["IDLE","STARTING","SPEAKING","STOPPING","FAILED"].indexOf(state) < 0)
        return null;
    const expectedBusy = state === "STARTING" || state === "SPEAKING" || state === "STOPPING";
    if (busy !== expectedBusy) return null;
    return {
        instance: "OWNER CONNECTED",
        activity: state,
        health: state === "FAILED" ? "REQUEST FAILED" : "UNKNOWN"
    };
}
// Scalar observations only. Collection admission is not proof of execution.
// Telemetry refers only to KillStore's exposed primary sampler, not its detail sampler.
function sharedObservation(id, enabled, snapshot, mini, diagnostic, fault, archive, workflow, memory, waiting) {
    const valid = values => values.every(value => typeof value === "boolean");
    const row = (activity, health, instance) => ({
        instance: instance || "OWNER CONNECTED", activity, health: health || "UNKNOWN"
    });
    if (id === "kill-store" && valid([enabled]))
        return row(enabled ? "COLLECTION ENABLED" : "COLLECTION DISABLED");
    if (id === "process-telemetry" && valid([snapshot, mini]))
        return row(snapshot && mini ? "SNAPSHOT + MINI LOADING" : snapshot ? "SNAPSHOT LOADING" : mini ? "MINI LOADING" : "NO PRIMARY LOAD REPORTED",
                   "UNKNOWN", "PRIMARY SAMPLER ONLY");
    if (id === "cpuplus-diagnostics" && valid([diagnostic, fault, archive, workflow])) {
        const active = [];
        if (diagnostic) active.push("CAPTURE BUSY");
        if (archive) active.push("ARCHIVE BUSY");
        if (workflow) active.push("WORKFLOW CATALOG BUSY");
        return row(active.length ? active.join(" + ") : "NO BUSY FLAG REPORTED",
                   fault ? "OWNER REPORTS FAULT" : "UNKNOWN");
    }
    if (id === "memory-operation" && valid([memory, waiting]) && (!waiting || memory))
        return row(waiting ? "WAITING FOR AUTH AGENT" : memory ? "OPERATION BUSY" : "IDLE");
    return null;
}
function describe(id, state, busy, enabled, snapshot, mini, diagnostic, fault, archive, workflow, memory, waiting, notificationActive, notificationHistoryEnabled, notificationStorage, alarmEnabled, alarmRinging, alarmStorage, todoStorage, notesStorage, notesAttachmentBusy, placeStorage, spatialRegistrations, favoriteMemberships, favoriteDetailMemberships, favoriteMonitorMemberships, favoriteTaskMemberships, hubLayoutIssue, connectionsPublicSources, connectionsKeyRequired, connectionsUnverifiedAccounts, soundBusy, soundLoaded, knowledgeOutcome) {
    const row = id === "hyper-voice" ? voiceObservation(state, busy)
        : sharedObservation(id, enabled, snapshot, mini, diagnostic, fault, archive, workflow, memory, waiting)
          || extraObservation(id, notificationActive, notificationHistoryEnabled, notificationStorage, alarmEnabled, alarmRinging, alarmStorage)
          || storageObservation(id, todoStorage, notesStorage, notesAttachmentBusy, placeStorage)
          || registryObservation(id, spatialRegistrations, favoriteMemberships, favoriteDetailMemberships, favoriteMonitorMemberships, favoriteTaskMemberships)
          || hubLayoutObservation(id, hubLayoutIssue)
          || passiveOwnerObservation(id, connectionsPublicSources, connectionsKeyRequired, connectionsUnverifiedAccounts, soundBusy, soundLoaded)
          || knowledgeObservation(id, knowledgeOutcome);
    return row ? "INSTANCE // " + row.instance + "\nACTIVITY // " + row.activity + "\nHEALTH // " + row.health
        : "INSTANCE / ACTIVITY / HEALTH // UNKNOWN";
}

// Storage states are owner reports, not an inference of whole-service health.
function extraObservation(id, active, historyEnabled, notificationStorage, armed, ringing, alarmStorage) {
    if(id==="notifications-service" && typeof active==="boolean" && typeof historyEnabled==="boolean"
        && ["loading","saving","clearing","parse-error","ready","new","load-error","saved","save-error"].includes(notificationStorage))
        return {instance:"OWNER CONNECTED",activity:(active?"ACTIVE NOTIFICATIONS PRESENT":"NO ACTIVE NOTIFICATIONS")+" / HISTORY "+(historyEnabled?"ENABLED":"DISABLED")+" / STORE "+notificationStorage.toUpperCase(),health:["parse-error","load-error","save-error"].includes(notificationStorage)?"OWNER REPORTS STORAGE ERROR":"UNKNOWN"};
    if(id==="alarm-service" && typeof armed==="boolean" && typeof ringing==="boolean"
        && ["loading","ready","empty","saving","error"].includes(alarmStorage))
        return {instance:"OWNER CONNECTED",activity:(ringing?"RINGING":armed?"ARMED":"DISARMED")+" / STORE "+alarmStorage.toUpperCase(),health:alarmStorage==="error"?"OWNER REPORTS STORAGE ERROR":"UNKNOWN"};
    return null;
}

// Only lifecycle tokens, never documents, counts, paths or error text.
function storageObservation(id, todoStorage, notesStorage, notesAttachmentBusy, placeStorage) {
    const state=id==="apollo-hub-todo-store"?todoStorage:id==="apollo-hub-notes-store"?notesStorage:id==="place-registry"?placeStorage:null;
    if(!["unchecked","loading","ready","empty","saving","unsupported","error"].includes(state))return null;
    if(id==="apollo-hub-notes-store" && typeof notesAttachmentBusy!=="boolean")return null;
    return {instance:"OWNER CONNECTED",activity:"STORE "+state.toUpperCase()+
        (id==="apollo-hub-notes-store"?(notesAttachmentBusy?" / ATTACHMENT BUSY":" / NO ATTACHMENT BUSY FLAG"):""),
        health:state==="error"?"OWNER REPORTS STORAGE ERROR":state==="unsupported"?"OWNER REPORTS UNSUPPORTED FORMAT":"UNKNOWN"};
}

// Membership counts describe registered data, not execution or service health.
function registryObservation(id, registrations, favorites, detail, monitor, task) {
    const count = n => Number.isSafeInteger(n) && n>=0;
    if(id==="spatial-widget-registry" && count(registrations))
        return {instance:"SHELL REGISTRY CONNECTED",activity:"REGISTERED ENTRIES "+registrations,health:"UNKNOWN"};
    if(id==="favorites-service" && [favorites,detail,monitor,task].every(count))
        return {instance:"BACKING STORE CONNECTED",activity:"MEMBERSHIPS // GENERAL "+favorites+" / DETAIL "+detail+" / MONITOR "+monitor+" / TASK "+task,health:"UNKNOWN"};
    return null;
}

// Existing Hub consumer validation, not FileView readiness or durability.
function hubLayoutObservation(id, issue) {
    if(id!=="apollo-hub-store" || !["","INVALID_JSON","INVALID_LAYOUT","UNSUPPORTED_VERSION"].includes(issue))return null;
    return {instance:"HUB CONSUMER CONNECTED",activity:issue ? "LAYOUT READ ONLY / "+issue : "NO LAYOUT VALIDATION ISSUE REPORTED",health:issue?"CONSUMER REPORTS LAYOUT REJECTION":"UNKNOWN"};
}

// Passive reports are not activation, liveness or health evidence.
function passiveOwnerObservation(id, publicSources, keyRequired, unverifiedAccounts, busy, loaded) {
    const count = n => Number.isSafeInteger(n) && n>=0;
    if (id==="connections-registry" && [publicSources,keyRequired,unverifiedAccounts].every(count))
        return {instance:"OWNER REPORTED",activity:"PUBLIC SOURCES "+publicSources+" / KEYS REQUIRED "+keyRequired+" / UNVERIFIED ACCOUNTS "+unverifiedAccounts,health:"UNKNOWN"};
    if (id==="sound-library-service" && typeof busy==="boolean" && typeof loaded==="boolean")
        return {instance:"OWNER REPORTED",activity:(busy?"BUSY":"NO BUSY FLAG REPORTED")+" / "+(loaded?"CATALOG LOADED":"CATALOG NOT LOADED"),health:"UNKNOWN"};
    return null;
}

// A bounded owner report, not a liveness or resource measurement.
function knowledgeObservation(id, outcome) {
    if (id !== "knowledge-execution" || !["RUNNING","DRAINING","READY","FAILED","INVALID_RESPONSE","CANCELLED","TIMED_OUT"].includes(outcome)) return null;
    return {instance:"OWNER REPORTED",activity:outcome,health:["FAILED","INVALID_RESPONSE","TIMED_OUT"].includes(outcome)?"LAST REQUEST FAILED":"UNKNOWN"};
}

// Narrow readouts from existing mounted owners. No operation is requested here.
function instrumentObservation(id, runtime, session, coordinator, radioPhase, radioBusy, radioPlayback, audioLoading) {
    const result = (instance,activity,health) => ({instance, activity, health:health || "UNKNOWN"});
    if (id === "cherry-development-runtime"
            && ["NOT_MOUNTED","NEW","STARTING","RUNNING","ENDING","CLOSED","UNKNOWN_HOLD","UNREAPED"].includes(runtime))
        return result(runtime === "NOT_MOUNTED" ? "CHERRY DEVELOPMENT LOADER" : "CHERRY DEVELOPMENT INSTANCE REPORTED",
            runtime === "NOT_MOUNTED" ? "NOT MOUNTED" : runtime,
            ["UNKNOWN_HOLD","UNREAPED"].includes(runtime) ? "OWNER REPORTS RETIREMENT HOLD" : "UNKNOWN");
    if (id === "hyper-voice-session"
            && ["IDLE","LISTENING","THINKING","SPEAKING","PAUSED","CLOSING","HELD"].includes(session))
        return result("CHERRY SESSION CONNECTED",session);
    if (id === "hyper-voice-mode-coordinator"
            && ["IDLE","TALK","TRANSCRIBE","READ","HELD","REVOKING","TRANSITIONING","RESOLVING_REPLY"].includes(coordinator))
        return result("CHERRY COORDINATOR CONNECTED",coordinator);
    if (id === "weather-radio-owner" && ["shared","starting","ready","unavailable"].includes(radioPhase)
            && typeof radioBusy === "boolean" && ["idle","play","pause"].includes(radioPlayback))
        return result("WEATHER OWNER CONNECTED",radioPhase.toUpperCase()
            + " / " + (radioBusy ? "BUSY" : "NO BUSY FLAG REPORTED") + " / DECK " + radioPlayback.toUpperCase());
    if (id === "hub-application-audio" && typeof audioLoading === "boolean")
        return result("HUB AUDIO OWNER CONNECTED",audioLoading ? "REFRESH LOADING" : "NO REFRESH LOADING REPORTED");
    return null;
}

// Existing infrastructure owners report only their scalar state. Never check
// the keyring, load a journal, read coordinates or take a compositor sample.
function infrastructureObservation(id, brokerStatus, journalState, geometryState, swayStatus) {
    const result = (instance,activity,health) => ({instance,activity,health:health || "UNKNOWN"});
    if (id === "connections-broker" && ["NOT CHECKED","CHECKING","SERVICE_ACQUIRED","SERVICE_NOT_RUNNING",
            "DBUS_PROBE_TOOL_MISSING","SESSION_BUS_UNAVAILABLE","UNEXPECTED_DBUS_RESPONSE","UNVERIFIED"].includes(brokerStatus))
        return result("REGISTRY REPORTED","CAPABILITY PROBE / " + brokerStatus);
    if (id === "git-journal-client" && ["NOT_MOUNTED","REVIEW_UNAVAILABLE","ERROR_REPORTED","LOAD_REQUESTED","LOAD_NOT_REQUESTED"].includes(journalState))
        return result(journalState === "NOT_MOUNTED" ? "GIT LAZY HOST" : "GIT JOURNAL CLIENT CONNECTED",
            journalState === "NOT_MOUNTED" ? "NOT MOUNTED" : journalState,
            journalState === "ERROR_REPORTED" ? "OWNER REPORTS JOURNAL ERROR" : "UNKNOWN");
    if (id === "widget-geometry-store" && ["loading","ready","empty","saving","unsupported","error"].includes(geometryState))
        return result("SHELL GEOMETRY STORE CONNECTED","STORE " + geometryState.toUpperCase(),
            geometryState === "error" ? "OWNER REPORTS STORAGE ERROR" : geometryState === "unsupported" ? "OWNER REPORTS UNSUPPORTED FORMAT" : "UNKNOWN");
    if (id === "sway-output-observer" && ["idle","reading","sampled","unavailable"].includes(swayStatus))
        return result("SHELL OUTPUT OBSERVER CONNECTED",swayStatus.toUpperCase(),
            swayStatus === "unavailable" ? "LAST SAMPLE UNAVAILABLE" : "UNKNOWN");
    return null;
}

// Weather's source collectors and five persistent owners are distinct.
// Only the storage lifecycle is reported, not payloads, counts or resource use.
function weatherStorageObservation(id, cache, placeCache, history, events, dossiers) {
    const state = id === "weather-cache-store" ? cache : id === "weather-place-cache-store" ? placeCache
        : id === "weather-history-store" ? history : id === "weather-event-archive-store" ? events
        : id === "weather-dossier-archive-store" ? dossiers : null;
    if (!["loading","ready","empty","saving","unsupported","error"].includes(state)) return null;
    return {instance:"SHELL WEATHER STORE CONNECTED",activity:"STORE " + state.toUpperCase(),
        health:state === "error" ? "OWNER REPORTS STORAGE ERROR" : state === "unsupported" ? "OWNER REPORTS UNSUPPORTED FORMAT" : "UNKNOWN"};
}

// Existing owner states; no new acquisition, content or authorization.
function additionalOwnerObservation(id, reports) {
    const definitions = {
        "forest-preferences": ["forestPreferencesStatus",["NOT_LOADED","LOADING","SAVING","READY","FAILED"],"Resident Forest owner"],
        "forest-inventory": ["forestInventoryStatus",["NOT_CHECKED","CHECKING","REACHABLE","UNAVAILABLE"],"Resident Forest owner"],
        "forest-residency": ["forestResidencyStatus",["NOT_CHECKED","CHECKING","OBSERVED","UNAVAILABLE","STALE"],"Resident Forest owner"],
        "sway-display-settings": ["displaySettingsBusy",["boolean"],"Shell-owned instance"],
        "software-update-offers": ["updateOfferActivity",["IDLE","SCANNING","DEFERRING","SCAN_AND_DEFER"],"Shell-owned instance"],
        "task-production-startup-gate": ["taskStartupRoute",["CHECKING","LEGACY","SQLITE","BLOCKED"],"Shared owner projection"],
        "social-identity-store": ["socialIdentityStorage",["loading","ready","empty","saving","unsupported","error"],"Shared singleton"],
        "social-account-details-store": ["socialAccountStorage",["loading","ready","saving","error"],"Shared singleton"],
        "finance-budget": ["financeBudgetState",["NOT_MOUNTED","idle","loading","ready","failed"],"Lazy owner projection"],
        "finance-market": ["financeMarketState",["NOT_MOUNTED","idle","loading","ready","failed"],"Lazy owner projection"],
        "finance-crawl": ["financeCrawlState",["NOT_MOUNTED","idle","loading","ready","failed","missing"],"Lazy owner projection"],
        "finance-sec": ["financeSecState",["NOT_MOUNTED","idle","loading","ready","failed","setup"],"Lazy owner projection"],
        "finance-sec-document": ["financeSecDocumentState",["NOT_MOUNTED","idle","loading","ready","failed","busy"],"Lazy owner projection"],
        "finance-sec-price": ["financeSecPriceState",["NOT_MOUNTED","idle","loading","ready","failed","busy","setup"],"Lazy owner projection"],
    };
    if (!Object.prototype.hasOwnProperty.call(definitions,id)) return null;
    const [channel, allowed, instance] = definitions[id];
    const value = reports[channel];
    if (allowed[0] === "boolean" ? typeof value !== "boolean" : !allowed.includes(value)) return null;
    const health = value === "FAILED" || value === "failed" || value === "error" ? "OWNER REPORTS ERROR"
        : value === "unsupported" ? "OWNER REPORTS UNSUPPORTED FORMAT"
        : value === "BLOCKED" ? "OWNER REPORTS STORAGE ROUTE BLOCKED" : "UNKNOWN";
    const activity = typeof value === "boolean" ? (value ? "OPERATION BUSY" : "NO BUSY FLAG REPORTED")
        : value === "NOT_MOUNTED" ? "NOT MOUNTED" : value.toUpperCase();
    return {instance:value === "NOT_MOUNTED" ? "FINANCE LAZY HOST" : instance.toUpperCase(),activity,health};
}

// Notification policy outcomes and Hi-Fi owner lifecycle, not new measurement.
function policyMediaObservation(id, reports) {
    const definitions = {
        "telemetry-health-producer": [["telemetryNoticeHealth",["unknown","healthy","failed"]]],
        "app-support-health-producer": [["appSupportHealth",["UNKNOWN","NO_ACTIVE_EVIDENCE","WARNING","PENDING_CLEARED","STALE"]]],
        "notification-persistence-health": [["notificationHistoryHealth",["unknown","healthy","failed"]],["notificationPolicyHealth",["unknown","healthy","failed"]],["notificationFavoritesHealth",["unknown","healthy","failed"]]],
        "resource-pressure-producer": [["resourceMemoryAlert",["UNKNOWN","NO_ACTIVE_ALERT","WARNING","CRITICAL"]],["resourceStorageAlert",["UNKNOWN","NO_ACTIVE_ALERT","WARNING","CRITICAL"]]],
        "hifi-cue-route": [["hifiCuePhase",["off","starting","live","lost"]]],
        "hifi-layout-store": [["hifiLayoutStorage",["DISABLED","loading","empty","ready","saving","invalid","error"]]],
        "hifi-desktop-media-bridge": [["hifiDesktopMediaBusy",["boolean"]]],
    };
    if (!Object.prototype.hasOwnProperty.call(definitions,id)) return null;
    const rows = definitions[id];
    const values = rows.map(row=>reports[row[0]]);
    if (!rows.every((row,i)=>row[1][0] === "boolean"
            ? typeof values[i] === "boolean" : row[1].includes(values[i]))) return null;
    const text = value=>typeof value === "boolean" ? (value ? "BUSY" : "NO BUSY FLAG REPORTED") : value.toUpperCase();
    const activity = rows.map((row,i)=>row[0].replace(/([a-z0-9])([A-Z])/g,"$1 $2").toUpperCase()+" / "+text(values[i])).join(" / ");
    const health = values.includes("failed") || values.includes("error") ? "OWNER REPORTS ERROR"
        : values.includes("invalid") ? "OWNER REPORTS INVALID LAYOUT"
        : values.includes("lost") ? "OWNER REPORTS ROUTE LOST"
        : values.includes("CRITICAL") ? "OWNER POLICY REPORTS CRITICAL ALERT"
        : values.includes("WARNING") ? "OWNER POLICY REPORTS WARNING ALERT" : "UNKNOWN";
    return {instance:"EXISTING OWNER CONNECTED",activity,health};
}

// Existing widget-owned workflow flags. No controls, records or authority.
function workflowOwnerObservation(id, reports) {
    const definitions = {
        "hospital-doctor-runtime": [["hospitalRuntimeOperating","OPERATING"],["hospitalRuntimeRefreshing","REFRESHING"],["hospitalRuntimeCancelling","CANCELLING"],["hospitalRuntimeQuickRunning","QUICK OPERATION"],["hospitalRuntimeFeedbackRunning","FEEDBACK"]],
        "hospital-persistent-dispatch": [["hospitalDispatchBusy","DISPATCH"]],
        "hospital-room-report-reader": [["hospitalReportLoading","REPORT LIST"]],
        "hospital-report-catalog": [["hospitalReportCatalogLoading","REPORT CATALOG"]],
        "hospital-assignment-service": [["hospitalAssignmentLoading","LIST"],["hospitalAssignmentWriting","WRITE"],["hospitalAssignmentOrchestrating","ORCHESTRATION"]],
        "time-machine-save-bridge": [["timeMachineSaveBusy","SAVE BRIDGE"]],
        "time-machine-capture": [["timeMachineCaptureBusy","CAPTURE"]],
        "time-machine-store": [["timeMachineStoreBusy","STORE"]],
        "time-machine-review": [["timeMachineResolverBusy","RESOLVER"],["timeMachineMoveReviewBusy","MOVE REVIEW"],["timeMachineLocalPreviewBusy","LOCAL PREVIEW"],["timeMachineV2ReviewBusy","V2 REVIEW"],["timeMachineConfirmationBusy","CONFIRMATION"]],
        "time-machine-restore": [["timeMachineApplyBusy","APPLY ONE"],["timeMachineAutoRestoreBusy","AUTO RESTORE"]],
    };
    if (!Object.prototype.hasOwnProperty.call(definitions,id)) return null;
    const rows=definitions[id];
    if (!rows.every(row=>typeof reports[row[0]] === "boolean")) return null;
    const activity=rows.map(row=>row[1]+" / "+(reports[row[0]] ? "FLAG SET" : "FLAG CLEAR")).join(" / ");
    return {instance:"EXISTING WIDGET OWNER CONNECTED",activity,health:"UNKNOWN"};
}

// Existing connectivity policy and independent media owner states; no authority.
function connectivityMediaObservation(id, reports) {
    const definitions = {
        "network-link-policy": [["networkWifiLink","WI-FI",["unknown","up","down","PAUSED"]],["networkEthernetLink","ETHERNET",["unknown","up","down","PAUSED"]]],
        "network-internet-policy": [["networkInternetPolicy","LAST POLICY",["unknown","reachable","impaired","NO_VERIFIED_LINK"]]],
        "audio-output-policy": [["audioOutputPolicy","LAST POLICY",["unknown","up","down"]]],
        "hardware-nameplate-cache": [["hardwareNameplateBusy","CACHE WORK",["boolean"]]],
        "apollo-song-layout": [["apolloCordLayoutLoading","LAYOUT WORK",["boolean"]]],
        "hifi-managed-library": [["hifiLibraryPhase","OWNER PHASE",["NOT_OBSERVING","RESTARTING","STARTING","idle","starting","ready","unavailable","existing-unverified","UNKNOWN"]]],
        "hifi-managed-radio": [["hifiRadioPhase","OWNER PHASE",["NOT_OBSERVING","RESTARTING","STARTING","idle","starting","ready","unavailable","existing-unverified","UNKNOWN"]]],
        "hifi-managed-optical": [["hifiOpticalPhase","OWNER PHASE",["NOT_OBSERVING","RESTARTING","STARTING","idle","starting","ready","unavailable","existing-unverified","UNKNOWN"]]],
        "hifi-headless-media-controllers": [["hifiOwnedMpdBusy","OWNED LIBRARY",["boolean"]],["hifiRadioMpdBusy","SPLIT RADIO",["boolean"]],["hifiOpticalMpdBusy","OPTICAL",["boolean"]],["hifiSharedMpdBusy","SHARED",["boolean"]]],
    };
    if (!Object.prototype.hasOwnProperty.call(definitions,id)) return null;
    const rows=definitions[id];
    const values=rows.map(row=>reports[row[0]]);
    if (!rows.every((row,i)=>row[2][0] === "boolean"
            ? typeof values[i] === "boolean" : row[2].includes(values[i]))) return null;
    const activity=rows.map((row,i)=>row[1]+" / "+(typeof values[i] === "boolean"
        ? values[i] ? "BUSY FLAG SET" : "BUSY FLAG CLEAR" : values[i].toUpperCase())).join(" / ");
    return {instance:"EXISTING OWNER CONNECTED",activity,health:"UNKNOWN"};
}

// Existing file, workspace and optional companion owner activity only.
function workspaceOwnerObservation(id, reports) {
    const definitions = {
        "appcontrol-file-owner": [["appFileScan","BROWSE",["NOT_MOUNTED","BUSY","CLEAR"]],["appFileSearch","SEARCH",["NOT_MOUNTED","BUSY","CLEAR"]]],
        "appcontrol-remote-owner": [["appRemoteScan","INVENTORY",["NOT_MOUNTED","BUSY","CLEAR"]]],
        "shelf-media-browser": [["shelfMediaBrowseBusy","BROWSE",["boolean"]]],
        "shelf-ordinary-browser": [["shelfFileBrowseBusy","BROWSE",["boolean"]]],
        "shelf-file-edit": [["shelfFileEditRunning","ATTACHED EDIT WORKER",["boolean"]]],
        "camera-workflow": [["cameraCommandBusy","CAMERA COMMAND",["boolean"]],["cameraZoomWebBusy","ZOOM WEB HELPER",["boolean"]]],
        "trash-gio-owner": [["trashGioBusy","GIO REQUEST",["boolean"]]],
        "trash-archive-workflows": [["trashArchiveBusy","SOURCE INDEX",["boolean"]],["trashArchiveV2Busy","COPY INDEX",["boolean"]],["trashArchiveChainBusy","CHAIN AUDIT",["boolean"]],["trashSnapshotBusy","SNAPSHOT REQUEST",["boolean"]]],
        "trash-research-owner": [["trashResearchBusy","RESEARCH COPY",["boolean"]]],
        "company-vector-sidecar": [["companyVectorSidecarStatus","SIDECAR STATUS",["NOT_MOUNTED","RUNTIME NOT CHECKED","LAUNCHING","CLOSING","STARTED / NATIVE WINDOW UNVERIFIED","CLOSED","NOT INSTALLED","LAUNCH FAILED","HOST QT UNVERIFIED","QTLOCATION BUNDLE UNVERIFIED","HOST RUNTIME UNVERIFIED","RUNTIME IDENTITY REFUSED","EXITED / CHECK NATIVE INSTALL"]]],
        "company-hub-store": [["companyHubStorage","STORE",["NOT_MOUNTED","loading","ready","saving","error"]]],
        "company-vector-bridge": [["companyVectorBridgeState","BRIDGE",["DISABLED","WIRE_BOUND","NOT_BOUND","OPTIONAL_BRIDGE_UNAVAILABLE"]]],
        "social-external-header": [["socialExternalHeaderPhase","HEADER PHASE",["IDLE","PROBING","RELEASING","REDOCKING","ADMITTING","ACTIVE","REVOKING","RESTORING","HOLD"]]],
        "social-browser-inspection": [["socialBrowserInspectionBusy","INSPECTION",["boolean"]]],
    };
    if (!Object.prototype.hasOwnProperty.call(definitions,id)) return null;
    const rows=definitions[id];
    const values=rows.map(row=>reports[row[0]]);
    if (!rows.every((row,i)=>row[2][0] === "boolean"
            ? typeof values[i] === "boolean" : row[2].includes(values[i]))) return null;
    const activity=rows.map((row,i)=>row[1]+" / "+(typeof values[i] === "boolean"
        ? values[i] ? "FLAG SET" : "FLAG CLEAR" : values[i].toUpperCase())).join(" / ");
    const mounted = !values.every(value=>value === "NOT_MOUNTED");
    return {instance:mounted ? "EXISTING OWNER CONNECTED" : "OWNER NOT MOUNTED",activity,health:"UNKNOWN"};
}

// Cold GitW owner flags, never a request, repo identity or permission.
function gitOwnerObservation(id, reports) {
    const definitions = {
        "git-control-reader": [["gitDiscovery","DISCOVERY"],["gitRefreshRead","REFRESH"],["gitControlAction","ACTION"]],
        "git-repository-owner": [["gitRepositoryRefresh","REFRESH"],["gitRepositoryAction","ACTION"]],
        "git-history-owner": [["gitHistoryRefresh","REFRESH"],["gitHistoryDetail","DETAIL"],["gitHistoryDiff","DIFF"],["gitHistoryQuery","QUERY"],["gitHistoryReflog","REFLOG"],["gitHistoryAction","ACTION"]],
        "git-blame-owner": [["gitBlameBusy","BLAME"]],
        "git-changes-owner": [["gitChangesRefresh","REFRESH"],["gitChangesPreview","PREVIEW"],["gitChangesHunk","HUNK"],["gitChangesAction","ACTION"]],
        "git-branch-workspace": [["gitBranchRefresh","REFRESH"],["gitBranchAction","ACTION"]],
        "git-repository-snapshot": [["gitSnapshotBusy","SNAPSHOT"]],
        "git-operation-recovery": [["gitRecoveryBusy","RECOVERY"]],
        "git-conflict-editor": [["gitConflictLoading","LOAD"],["gitConflictBusy","OPERATION"]],
        "git-change-transfer": [["gitTransferPreview","PREVIEW"],["gitTransferBusy","TRANSFER"]],
        "github-workflow-owner": [["githubWorkflowRefresh","REFRESH"],["githubWorkflowEvidence","EVIDENCE"],["githubWorkflowInspector","INSPECTOR"],["githubWorkflowFactory","FACTORY"],["githubWorkflowAction","ACTION"]],
        "github-projects-owner": [["githubProjectsBusy","PROJECTS"]],
        "github-work-items-owner": [["githubIssuesBusy","ISSUES"],["githubPullsBusy","PULLS"]],
        "github-repository-profile": [["githubRepoProfileBusy","PROFILE"],["githubRepoReviewBusy","REVIEW"]],
    };
    if (!Object.prototype.hasOwnProperty.call(definitions,id)) return null;
    const rows=definitions[id];
    const values=rows.map(row=>reports[row[0]]);
    if (!values.every(value=>["NOT_MOUNTED","SET","CLEAR"].includes(value))) return null;
    if (values.every(value=>value === "NOT_MOUNTED"))
        return {instance:"GIT LAZY HOST",activity:"NOT MOUNTED",health:"UNKNOWN"};
    if (values.includes("NOT_MOUNTED")) return null;
    const activity=rows.map((row,i)=>row[1]+" / FLAG "+values[i]).join(" / ");
    return {instance:"EXISTING GIT OWNER CONNECTED",activity,health:"UNKNOWN"};
}
