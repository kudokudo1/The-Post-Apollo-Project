pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../../components" as Shared
import "TimeSettingsPolicy.js" as Policy
import "TimeAutoCheckPolicy.js" as AutoCheck
import "WorldZoneSearch.js" as ZoneSearch
import "WorldFavoritesPolicy.js" as Favorites

// Shared time configuration owner. CLOCK is the first consumer; CPU++ can
// import qs.services.time without borrowing a window or creating another
// filesystem writer. Neither calibration nor refresh edits Linux system time.
Scope {
    id: timeSettings

    readonly property string storagePath:
        Quickshell.dataDir + "/time-settings-v1.json"
    // Favorites are a separate document owned by this shared TIME service.
    // The display-calibration v1 schema and Linux time are never touched.
    readonly property string worldFavoritesPath:
        Quickshell.dataDir + "/time-world-favorites-v1.json"
    property string storageState: "loading"
    property string errorCode: ""
    property var document: Policy.initialDocument()
    // One in-flight atomic write plus the latest queued adjustment. A burst
    // of button clicks updates the display immediately without concurrent
    // FileView writes, and the last accepted offset wins on disk.
    property var pendingDocument: null
    property var queuedDocument: null

    // Durable, independent auto-reference preference. Never reuses the
    // display-calibration v1 document or privileged RESYNC confirmation flow.
    readonly property string autoCheckStoragePath:
        Quickshell.dataDir + "/time-auto-check-v1.json"
    property string autoCheckStorageState: "loading"
    property string autoCheckErrorCode: ""
    property var autoCheckDocument: AutoCheck.initialDocument()
    property var autoCheckPendingDocument: null
    property var autoCheckQueuedDocument: null
    property double autoLastStartedAtMs: 0
    // One reload-trigger per instantiated Quickshell service, not per save.
    property bool autoCheckReloadHandled: false
    property bool autoCheckOpenPendingWhileLoading: false
    property bool autoCheckInFlight: false
    property bool autoCheckResultSeen: false
    property bool autoCheckExited: false
    property bool autoCheckExitOk: false
    property string autoCheckResult: "NO AUTOMATIC MEASUREMENT"
    readonly property bool autoCheckEnabled:
        !!autoCheckDocument.enabled
    readonly property int autoCheckIntervalHours:
        Number(autoCheckDocument.intervalHours || 6)
    readonly property bool autoCheckOnReload:
        autoCheckDocument.checkOnReload !== false
    readonly property bool autoCheckOnClockOpen:
        autoCheckDocument.checkOnClockOpen !== false
    readonly property double autoCheckLastAttemptAtMs:
        Math.max(autoLastStartedAtMs, Number(autoCheckDocument.lastAttemptAtMs || 0))
    readonly property double autoCheckNextDueAtMs:
        AutoCheck.nextDueAtMs(autoCheckDocument, autoLastStartedAtMs)
    readonly property bool autoCheckCanEdit:
        autoCheckStorageState === "ready" || autoCheckStorageState === "empty"
        || autoCheckStorageState === "saving"

    // Independent, opt-in system correction on a real graphical login.
    // The runtime claim is held by TimeHostControl, not a QML reload flag.
    readonly property string loginSyncPath: Quickshell.dataDir + "/time-login-sync-v1.json"
    property bool loginSyncEnabled: false
    property bool loginSyncReady: false
    property bool loginSyncPendingSave: false
    property bool loginSyncTarget: false
    property bool loginSyncStartupHandled: false
    property bool loginSyncStartupComplete: false
    property string loginSyncReceivedStatus: ""
    property bool loginSyncOutputSeen: false
    property bool loginSyncExitSeen: false
    property bool loginSyncExitOk: false
    readonly property bool ntpWorking: ntpProcess.running
    property string loginSyncMessage: "LOGIN SYNC OFF"
    property bool loginSyncAuth: false
        property bool ntpAuthPending: false
    property bool ntpConfirmRequired: false
    property string ntpMessage: ""
    readonly property bool loginSyncCanEdit: loginSyncReady && !loginSyncPendingSave
    function setLoginSync(enabled) {
        if (!loginSyncCanEdit || typeof enabled !== "boolean") return;
        ntpMessage = "";
        loginSyncTarget = enabled;
        loginSyncPendingSave = true;
        loginSyncFile.setText(JSON.stringify({version:1, enabled:enabled}) + "\n");
    }
    function startLoginSync() {
        if (loginSyncStartupHandled || !loginSyncReady) return;
        loginSyncStartupHandled = true;
        loginSyncMessage = loginSyncEnabled ? "CHECKING LOGIN SYNC..." : "LOGIN SYNC OFF";
        loginSyncProcess.exec(["python3","-B","-I",
            Quickshell.shellPath("services/time/TimeHostControl.py"),
            "login-sync",loginSyncEnabled ? "on" : "off"]);
    }
    function completeLoginProcess() {
        if (!loginSyncOutputSeen || !loginSyncExitSeen || loginSyncStartupComplete) return;
        loginSyncStartupComplete=true;
        if (!loginSyncExitOk) loginSyncMessage="LOGIN CHECK FAILED";
        else if (loginSyncReceivedStatus==="auth-required") admitLoginAuthorization();
        else if (["requested","service-managed"].includes(loginSyncReceivedStatus)) {
            refreshHostStatus();
            checkTimeAccuracy();
        }
        completeLoginStartup();
    }
    function completeLoginStartup() {
        loginSyncStartupComplete=true;
        if (autoCheckReloadHandled) {
            maybeAutoCheckTime("reload");
            maybeAutoCheckTime();
        }
    }
    function admitLoginAuthorization() {
        if (!loginSyncEnabled || referenceChecking || externalSystemAuthBusy || authSessionActive
                || resyncProcess.running || resyncAuthPending || resyncConfirmRequired) {
            loginSyncMessage = "LOGIN AUTH BUSY // USE RESYNC OR ENABLE SYSTEM NTP";
            return;
        }
        loginSyncAuth = true;
        resyncConfirmRequired = true;
        requestResync();
    }
    function prepareEnableNtp() {
        if (referenceChecking || externalSystemAuthBusy || authSessionActive || hostInfo.ntpEnabled !== "no") return;
        ntpConfirmRequired = true;
        ntpMessage = "CONFIRM ENABLE SYSTEM NTP";
    }
    function cancelEnableNtp() { ntpConfirmRequired = false; ntpMessage = "NTP CHANGE CANCELLED"; }
    function requestEnableNtp() {
        if (!ntpConfirmRequired || referenceChecking || externalSystemAuthBusy || authSessionActive
                || hostInfo.ntpEnabled !== "no") return;
        ntpConfirmRequired = false;
        authSessionActive = true;
        authFlowStage = "WAITING FOR AUTHENTICATION REQUEST";
        authActionId = "";
        ntpAuthPending = true;
        ntpMessage = "PREPARING SYSTEM NTP AUTHORIZATION...";
        authRegistrationFallback.restart();
    }
    function launchNtpAfterAgentReady(nativeRegistered) {
        if (!ntpAuthPending || ntpProcess.running || !authSessionActive) return;
        authRegistrationFallback.stop();
        ntpAuthPending = false;
        ntpMessage = "AUTHENTICATE TO ENABLE SYSTEM NTP...";
        ntpProcess.exec(["python3","-B","-I",
            Quickshell.shellPath("services/time/TimeHostControl.py"),"enable-ntp"]);
    }

    readonly property int displayOffsetMs:
        queuedDocument !== null ? Number(queuedDocument.displayOffsetMs)
        : pendingDocument !== null ? Number(pendingDocument.displayOffsetMs)
        : document ? Number(document.displayOffsetMs || 0) : 0
    readonly property string displayOffsetLabel:
        Policy.formatOffset(displayOffsetMs)
    readonly property bool canEdit:
        storageState === "ready" || storageState === "empty"
        || storageState === "saving"

    // Evidence-based attention for the dock. An unapplied zone choice or
    // disabled NTP alone does NOT prove the host clock is inaccurate.
    readonly property bool displayDeviationActive: displayOffsetMs !== 0
    // Explicit reference checks only: disabled NTP and a pending timezone
    // choice are not evidence that the computer's time is wrong.
    property bool referenceChecking: false
    property string referenceStatus: "unchecked"
    property string referenceMessage: "NO EXTERNAL MEASUREMENT"
    property double referenceOffsetMs: 0
    property double referenceUncertaintyMs: 0
    property string referenceSource: "NONE"
    property double referenceCheckedAtMs: 0
    // Tracks manual checks and post-RESYNC verification as well as AUTO.
    // This is session-only; automatic attempts also have a durable timestamp.
    property double referenceLastAttemptAtMs: 0
    property bool postResyncVerificationPending: false
    readonly property int referenceMaxAgeMs: 15 * 60 * 1000
    readonly property int referenceWarningThresholdMs: 1000

    function hasFreshReference(nowEpochMs) {
        return referenceStatus === "measured"
               && Number.isFinite(nowEpochMs)
               && nowEpochMs >= referenceCheckedAtMs
               && nowEpochMs - referenceCheckedAtMs <= referenceMaxAgeMs;
    }

    function dockZoneOffsetMismatch(nowEpochMs) {
        if (hostInfo.status !== "ready" || !Number.isFinite(nowEpochMs))
            return false;
        const text = String(hostInfo.utcOffset || "");
        const match = /^UTC([+-])(\d{2}):(\d{2})$/.exec(text);
        if (!match)
            return false; // Unknown is not evidence of mismatch.
        const hostMinutes =
            (match[1] === "-" ? -1 : 1)
            * (Number(match[2]) * 60 + Number(match[3]));
        const qmlMinutes = -new Date(nowEpochMs).getTimezoneOffset();
        return hostMinutes !== qmlMinutes;
    }

    function referenceIsOutOfSync(nowEpochMs) {
        // Only the portion of the estimate that exceeds its source error
        // bound can count as evidence that the host clock is wrong.
        return hasFreshReference(nowEpochMs)
               && Math.abs(referenceOffsetMs) - referenceUncertaintyMs
                  >= referenceWarningThresholdMs;
    }

    function referenceIsUncertain(nowEpochMs) {
        return hasFreshReference(nowEpochMs)
               && !referenceIsOutOfSync(nowEpochMs)
               && Math.abs(referenceOffsetMs) + referenceUncertaintyMs
                  >= referenceWarningThresholdMs;
    }

    // The Clock header and dock use identical evidence and expiry. A
    // successful command is not proof of accuracy; NTP=off is not a fault.
    function clockAccuracyState(nowEpochMs) {
        if (resyncStatus === "working" || resyncStatus === "auth-preparing")
            return "syncing";
        if (referenceChecking)
            return "checking";
        if (referenceIsOutOfSync(nowEpochMs))
            return "out-of-sync";
        if (referenceIsUncertain(nowEpochMs))
            return "uncertain";
        if (dockZoneOffsetMismatch(nowEpochMs))
            return "zone-mismatch";
        if (displayDeviationActive)
            return "dirty";
        if (hasFreshReference(nowEpochMs))
            return "in-sync";
        if (resyncStatus === "failed" || resyncStatus === "cancelled"
                || resyncStatus === "unavailable")
            return "sync-error";
        return "unverified";
    }

    function clockAccuracyLabel(nowEpochMs) {
        switch (clockAccuracyState(nowEpochMs)) {
        case "syncing": return "SYNCING";
        case "checking": return "CHECKING";
        case "out-of-sync": return "OUT OF SYNC";
        case "uncertain": return "UNCERTAIN";
        case "zone-mismatch": return "ZONE DIFF";
        case "dirty": return "DIRTY";
        case "in-sync": return "IN SYNC";
        case "sync-error": return "SYNC ERROR";
        default: return "UNCHECKED";
        }
    }

    function clockAccuracyDetail(nowEpochMs) {
        const state = clockAccuracyState(nowEpochMs);
        if (state === "syncing")
            return "CHRONY / AUTH";
        if (state === "checking")
            return "REFERENCE";
        if (state === "uncertain")
            return "ERROR BOUND";
        if (state === "out-of-sync" || state === "in-sync") {
            if (referenceSource === "CHRONY_TRACKING")
                return "TRACKING EST.";
            return "ERR " + (Math.abs(referenceOffsetMs) / 1000).toFixed(2) + "S";
        }
        if (state === "zone-mismatch")
            return "OFFSET DIFF";
        if (state === "dirty")
            return "CAL " + displayOffsetLabel;
        if (state === "sync-error")
            return "SEE SETTINGS";
        return "NO FRESH REF";
    }

    function dockTimeUnderlined(nowEpochMs) {
        return displayDeviationActive
               || dockZoneOffsetMismatch(nowEpochMs)
               || referenceIsOutOfSync(nowEpochMs);
    }

    function runPostResyncVerification() {
        if (!postResyncVerificationPending || resyncProcess.running
                || authSessionActive)
            return;
        postResyncVerificationPending = false;
        checkTimeAccuracy();
    }

    function checkTimeAccuracy() {
        if (referenceChecking || authSessionActive || !loginSyncStartupComplete)
            return false;
        referenceChecking = true;
        referenceStatus = "checking";
        referenceMessage = "CHECKING CONFIGURED CHRONY REFERENCE...";
        referenceCheckedAtMs = 0;
        referenceUncertaintyMs = 0;
        referenceSource = "NONE";
        referenceLastAttemptAtMs = Date.now();
        referenceProcess.exec([
            "python3", "-B", "-I",
            Quickshell.shellPath("services/time/TimeHostControl.py"), "measure"
        ]);
        return true;
    }

    function writeAutoCheck(next) {
        autoCheckPendingDocument = next;
        autoCheckStorageState = "saving";
        autoCheckFile.setText(JSON.stringify(next, null, 2) + "\n");
    }

    function saveAutoCheck(next) {
        if (!autoCheckCanEdit)
            return false;
        if (autoCheckPendingDocument !== null)
            autoCheckQueuedDocument = next;
        else
            writeAutoCheck(next);
        return true;
    }

    function setAutoCheckEnabled(enabled) {
        if (!autoCheckCanEdit || typeof enabled !== "boolean")
            return false;
        const base = autoCheckQueuedDocument || autoCheckPendingDocument
                     || autoCheckDocument;
        const next = AutoCheck.withSchedule(base, enabled, base.intervalHours);
        if (!next.ok)
            return false;
        return saveAutoCheck(next.document);
    }

    function setAutoCheckIntervalHours(hours) {
        if (!autoCheckCanEdit)
            return false;
        const base = autoCheckQueuedDocument || autoCheckPendingDocument
                     || autoCheckDocument;
        const next = AutoCheck.withSchedule(base, base.enabled, Number(hours));
        if (!next.ok)
            return false;
        return saveAutoCheck(next.document);
    }

    function setAutoCheckTrigger(name, enabled) {
        if (!autoCheckCanEdit || typeof enabled !== "boolean")
            return false;
        const base = autoCheckQueuedDocument || autoCheckPendingDocument
                     || autoCheckDocument;
        const next = AutoCheck.withTrigger(base, name, enabled);
        if (!next.ok)
            return false;
        return saveAutoCheck(next.document);
    }

    function checkOnClockOpened() {
        if (autoCheckStorageState === "loading") {
            autoCheckOpenPendingWhileLoading = true;
            return false;
        }
        return maybeAutoCheckTime("clock-open");
    }

    function maybeAutoCheckTime(trigger) {
        const reason = trigger || "interval";
        // Use the latest accepted edit, so a toggle immediately suppresses
        // its trigger even while its atomic save is still in flight.
        const active = autoCheckQueuedDocument || autoCheckPendingDocument
                       || autoCheckDocument;
        if (!autoCheckCanEdit || !AutoCheck.triggerEnabled(active, reason)
                || autoCheckInFlight || referenceChecking || authSessionActive
                || resyncAuthPending || resyncProcess.running)
            return false;
        const now = Date.now();
        if (!AutoCheck.canStartAutomaticCheck(active, reason, now,
                                              autoLastStartedAtMs,
                                              referenceLastAttemptAtMs))
            return false;
        if (!checkTimeAccuracy())
            return false;
        autoLastStartedAtMs = now;
        autoCheckInFlight = true;
        autoCheckResultSeen = false;
        autoCheckExited = false;
        autoCheckExitOk = false;
        autoCheckResult = "CHECKING // " + reason.toUpperCase()
                          + " // CONFIGURED CHRONY REFERENCE";
        const next = AutoCheck.withAttempt(active, now);
        if (next.ok && !saveAutoCheck(next.document))
            autoCheckErrorCode = "SCHEDULE_NOT_SAVED";
        return true;
    }

    function completeAutoReferenceIfReady() {
        if (!autoCheckInFlight || !autoCheckExited
                || (!autoCheckResultSeen && autoCheckExitOk))
            return;
        autoResultDeadline.stop();
        autoCheckInFlight = false;
        // Keep the measured deviation and its uncertainty visible instead
        // of repeating an uninformative OUT OF SYNC label on every open.
        // No second Chrony request is made to format a cached result.
        const offset = (referenceOffsetMs / 1000).toFixed(3) + "S";
        const uncertainty = (referenceUncertaintyMs / 1000).toFixed(3) + "S";
        autoCheckResult = !autoCheckExitOk
                          || referenceStatus !== "measured"
                          ? "UNAVAILABLE // " + referenceMessage
                          : referenceIsOutOfSync(Date.now())
                          ? "OUT OF SYNC // OFFSET " + offset
                            + " // UNCERTAINTY " + uncertainty
                          : "MEASURED // OFFSET " + offset
                            + " // UNCERTAINTY " + uncertainty;
    }

    Timer {
        // A minute-level wakeup avoids a week-long timer being lost to reload.
        // Last attempt is saved separately to survive Quickshell restarts.
        interval: 60 * 1000
        running: true
        repeat: true
        onTriggered: timeSettings.maybeAutoCheckTime()
    }

    Timer {
        id: autoResultDeadline
        interval: 3000
        repeat: false
        onTriggered: {
            if (timeSettings.autoCheckInFlight) {
                timeSettings.autoCheckExitOk = false;
                timeSettings.completeAutoReferenceIfReady();
            }
        }
    }

    property var hostInfo: ({ status: "unavailable", timezone: "UNKNOWN",
                               utcOffset: "UNKNOWN", dstActive: false,
                               ntpEnabled: "unknown",
                               ntpSynchronized: "unknown",
                               rtcLocal: "unknown" })
    property bool hostRefreshing: false
    Shared.RepeatOperationLifecycle { id: hostRead }
    readonly property var hostReadLifecycle: hostRead
    property var hostReadTicket: null
    property var hostReadReceived: null
    property bool hostReadOutputSeen: false
    property bool hostReadExitSeen: false
    property bool hostReadExitOk: false
    property string hostError: ""
    property string resyncStatus: "idle"
    property bool resyncConfirmRequired: false
    // Signal to the root-shell LazyLoader to register a temporary, native
    // Quickshell Polkit authentication agent. Registration must precede pkexec.
    property bool resyncAuthPending: false
    property string resyncAuthPath: "NOT REQUESTED"
    property string resyncMessage: "NOT REQUESTED"
    property string resyncErrorCode: ""
    property bool diagnosticBusy: false
    property string diagnosticMessage: "NOT CHECKED"
    property string diagnosticDetail: ""
    // A stable gate for the whole authorization session. Never unload the
    // Polkit agent in between changing the pending and running properties.
    property bool authSessionActive: false
    // Shared-agent interlock only; not an authorization grant.
    property bool externalSystemAuthBusy: false
    property string authFlowStage: "NO REQUEST RECEIVED"
    property string authActionId: ""

    // Clock Settings reuses the same IANA zone search/parser as TimeW WORLD.
    // All zone data comes from read-only host tzdata; no duplicate writer.
    property var zoneCatalog: []
    property bool zoneCatalogLoading: false
    property bool zoneCatalogLoaded: false
    property bool zoneCatalogFailed: false
    property var zoneCountryNames: ({})
    property string zoneCountryTable: ""
    readonly property var zoneCountryIndex:
        ZoneSearch.parseCountryZones(zoneCountryTable, zoneCountryNames)

    property string worldFavoriteState: "loading"
    property string worldFavoriteError: ""
    property string worldFavoriteMessage: "FAVORITES // LOADING"
    property var worldFavoriteDocument: Favorites.initialDocument()
    property var worldFavoritePendingDocument: null
    property var worldFavoriteQueuedDocument: null
    readonly property var worldFavoriteZones:
        worldFavoriteQueuedDocument !== null ? worldFavoriteQueuedDocument.zones
        : worldFavoritePendingDocument !== null ? worldFavoritePendingDocument.zones
        : worldFavoriteDocument.zones
    readonly property int worldFavoriteLimit: Favorites.MAX_FAVORITES
    readonly property bool worldFavoriteCanEdit:
        worldFavoriteState === "empty" || worldFavoriteState === "ready"
        || worldFavoriteState === "saving"

    function isWorldFavorite(zoneId) {
        return Favorites.contains(worldFavoriteZones, zoneId);
    }

    function beginWorldFavoriteWrite(nextDocument) {
        worldFavoritePendingDocument = nextDocument;
        worldFavoriteState = "saving";
        worldFavoritesFile.setText(JSON.stringify(nextDocument, null, 2) + "\n");
    }

    function toggleWorldFavorite(zoneId, installedZones) {
        if (!worldFavoriteCanEdit) {
            worldFavoriteMessage = "FAVORITES STORE NOT READY";
            return false;
        }
        // WORLD resolves selections only through the installed tzdata list.
        // A stale/hand-edited saved favorite is never blindly put into TZ.
        if (!ZoneSearch.contains(installedZones, zoneId)) {
            worldFavoriteMessage = "ZONE NOT INSTALLED // NOTHING SAVED";
            return false;
        }
        const next = Favorites.toggle(worldFavoriteZones, zoneId);
        if (!next.ok) {
            worldFavoriteMessage = next.reason;
            return false;
        }
        worldFavoriteError = "";
        worldFavoriteMessage = next.added
            ? "STARRED // " + zoneId : "UNSTARRED // " + zoneId;
        if (worldFavoritePendingDocument !== null) {
            // Coalesce rapid star taps; only the latest state is saved.
            worldFavoriteQueuedDocument = next.document;
        } else {
            beginWorldFavoriteWrite(next.document);
        }
        return true;
    }

    function loadWorldFavoriteDocument(raw) {
        if (worldFavoriteState === "saving")
            return;
        const parsed = Favorites.parse(raw);
        if (!parsed.ok) {
            worldFavoriteState =
                parsed.reason === "UNSUPPORTED_VERSION" ? "unsupported" : "error";
            worldFavoriteError = parsed.reason;
            worldFavoriteMessage = "FAVORITES FILE INVALID // NOT OVERWRITTEN";
            return;
        }
        worldFavoriteDocument = parsed.document;
        worldFavoritePendingDocument = null;
        worldFavoriteQueuedDocument = null;
        worldFavoriteState = "ready";
        worldFavoriteError = "";
        worldFavoriteMessage = "FAVORITES READY";
    }

    property string zoneChoice: ""
    property bool timezoneConfirmRequired: false
    property bool timezoneAuthPending: false
    property string timezoneStatus: "idle"
    property string timezoneMessage: "NOT REQUESTED"
    property string timezoneErrorCode: ""

    function adjustedEpochMs(epochMs) {
        return Policy.adjustedEpochMs(epochMs, displayOffsetMs);
    }

    function beginOffsetWrite(nextDocument) {
        pendingDocument = nextDocument;
        storageState = "saving";
        settingsFile.setText(JSON.stringify(pendingDocument, null, 2) + "\n");
    }

    function persistOffset(ms) {
        if (!canEdit) {
            errorCode = "STORAGE_NOT_READY";
            return false;
        }
        const next = Policy.withOffset(document, ms);
        if (!next.ok) {
            errorCode = next.reason;
            return false;
        }
        errorCode = "";
        if (pendingDocument !== null) {
            // Do not invoke FileView.setText while an atomic write is
            // outstanding; coalesce successive clicks into one queued value.
            queuedDocument = next.document;
        } else {
            beginOffsetWrite(next.document);
        }
        return true;
    }

    function adjustDisplayMs(delta) {
        if (!Number.isInteger(delta))
            return false;
        return persistOffset(displayOffsetMs + delta);
    }

    function resetDisplay() {
        return persistOffset(0);
    }

    function acceptSaved(raw) {
        if (storageState === "saving")
            return;
        const parsed = Policy.parse(raw);
        if (!parsed.ok) {
            storageState = parsed.reason === "UNSUPPORTED_VERSION"
                           ? "unsupported" : "error";
            errorCode = parsed.reason;
            return;
        }
        document = parsed.document;
        pendingDocument = null;
        queuedDocument = null;
        storageState = "ready";
        errorCode = "";
    }

    function refreshHostStatus() {
        if (hostRefreshing || hostStatusProcess.running)
            return;
        const ticket = hostRead.begin("host-status");
        if (!ticket)
            return;
        hostReadTicket = ticket;
        hostReadReceived = null;
        hostReadOutputSeen = false;
        hostReadExitSeen = false;
        hostReadExitOk = false;
        hostRefreshing = true;
        hostError = "";
        hostStatusProcess.exec([
            "python3", "-B", "-I",
            Quickshell.shellPath("services/time/TimeHostControl.py"), "status"
        ]);
    }

    function acceptHostReadOutput(raw) {
        if (!hostReadTicket || hostReadOutputSeen)
            return;
        hostReadOutputSeen = true;
        try {
            const value = JSON.parse(raw);
            if (value.status === "ready" && typeof value.timezone === "string"
                    && typeof value.utcOffset === "string" && typeof value.dstActive === "boolean"
                    && typeof value.ntpEnabled === "string" && typeof value.ntpSynchronized === "string"
                    && typeof value.rtcLocal === "string")
                hostReadReceived = value;
        } catch (error) { /* malformed output cannot confirm a read */ }
        completeHostReadIfReady();
    }

    function acceptHostReadExit(code, exitStatus) {
        if (!hostReadTicket || hostReadExitSeen)
            return;
        hostReadExitSeen = true;
        hostReadExitOk = code === 0 && exitStatus === 0;
        completeHostReadIfReady();
    }

    function completeHostReadIfReady() {
        if (!hostReadTicket || !hostReadOutputSeen || !hostReadExitSeen)
            return;
        const ticket = hostReadTicket;
        const success = hostReadExitOk && hostReadReceived !== null;
        if (success) {
            hostInfo = hostReadReceived;
            hostError = "";
        } else {
            hostError = hostReadExitOk ? "HOST STATUS UNAVAILABLE" : "HOST STATUS READ FAILED";
        }
        hostReadTicket = null;
        hostReadReceived = null;
        hostRead.complete(ticket, success ? "success" : "failure");
        hostRefreshing = false;
    }

    function diagnoseResync() {
        if (diagnosticBusy)
            return;
        diagnosticBusy = true;
        diagnosticMessage = "CHECKING CHRONY PREREQUISITES...";
        diagnosticDetail = "";
        diagnosticsProcess.exec([
            "python3", "-B", "-I",
            Quickshell.shellPath("services/time/TimeHostControl.py"), "diagnose"
        ]);
    }

    function prepareResync() {
        if (externalSystemAuthBusy || resyncProcess.running || authSessionActive || resyncAuthPending
                || resyncStatus === "working")
            return;
        loginSyncAuth = false;
        resyncConfirmRequired = true;
        resyncStatus = "confirm";
        resyncMessage = "CONFIRM ONE-SHOT HOST TIME CORRECTION BELOW";
    }

    function cancelResync() {
        if (!resyncConfirmRequired)
            return;
        resyncConfirmRequired = false;
        resyncStatus = "idle";
        resyncMessage = "RESYNC CANCELLED // CLOCK UNCHANGED";
    }

    // The user's CONFIRM click requests auth setup, NOT a direct pkexec.
    // When the native agent registers, or an existing desktop agent is
    // expected, launchResyncAfterAgentReady() starts the original fixed argv.
    function requestResync() {
        if (externalSystemAuthBusy || !resyncConfirmRequired || resyncProcess.running
                || resyncAuthPending || authSessionActive)
            return;
        resyncConfirmRequired = false;
        authSessionActive = true;
        authFlowStage = "WAITING FOR AUTHENTICATION REQUEST";
        authActionId = "";
        resyncAuthPending = true;
        resyncStatus = "auth-preparing";
        resyncAuthPath = "REGISTERING NATIVE POLKIT";
        resyncErrorCode = "";
        resyncMessage = "PREPARING GRAPHICAL POLKIT AUTHORIZATION...";
        // Never show a pre-sync reading as freshly confirmed after a
        // privileged correction or a new burst request.
        referenceStatus = "unchecked";
        referenceCheckedAtMs = 0;
        referenceUncertaintyMs = 0;
        referenceSource = "NONE";
        postResyncVerificationPending = false;
        authRegistrationFallback.restart();
    }

    function launchResyncAfterAgentReady(nativeRegistered) {
        if (!resyncAuthPending || resyncProcess.running)
            return;
        authRegistrationFallback.stop();
        if (loginSyncAuth && nativeRegistered !== true) {
            loginSyncAuth = false; resyncAuthPending = false; authSessionActive = false;
            resyncStatus = "unavailable";
            loginSyncMessage = "LOGIN AUTH WINDOW UNAVAILABLE // ENABLE SYSTEM NTP OR RESYNC MANUALLY";
            resyncMessage = loginSyncMessage;
            return;
        }
        resyncAuthPath = nativeRegistered === true
            ? "NATIVE POLKIT AGENT REGISTERED"
            : "EXISTING SESSION AGENT FALLBACK (UNVERIFIED)";
        // Set running before clearing pending; the root loader is held by
        // authSessionActive until the child process exits.
        resyncStatus = "working";
        resyncAuthPending = false;
        resyncErrorCode = "";
        resyncMessage = "AUTHENTICATE TO REQUEST ONE-SHOT TIME CORRECTION...";
        resyncProcess.exec([
            "python3", "-B", "-I",
            Quickshell.shellPath("services/time/TimeHostControl.py"), loginSyncAuth ? "login-resync" : "resync"
        ]);
    }

    // If another graphical Polkit agent already owns the session, native
    // registration can fail legitimately. Give it a chance, then let pkexec
    // use the existing agent. On a broken setup the backend reports a clear
    // auth error rather than silently retrying or bypassing authorization.
    Timer {
        id: authRegistrationFallback
        interval: 2500
        repeat: false
        onTriggered: {
            timeSettings.launchResyncAfterAgentReady(false);
            timeSettings.launchTimezoneAfterAgentReady(false);
            timeSettings.launchNtpAfterAgentReady(false);
        }
    }

    function loadZoneCatalog() {
        if (zoneCatalogLoading || zoneCatalogLoaded)
            return;
        zoneCatalogLoading = true;
        zoneCatalogFailed = false;
        zoneCatalogProcess.exec(["timedatectl", "list-timezones", "--no-pager"]);
        countryNamesProcess.exec(["cat", "/usr/share/zoneinfo/iso3166.tab"]);
        countryZonesProcess.exec(["cat", "/usr/share/zoneinfo/zone.tab"]);
    }

    function prepareTimezone(zoneId) {
        if (externalSystemAuthBusy || authSessionActive || timezoneStatus === "working"
                || !ZoneSearch.contains(zoneCatalog, zoneId))
            return false;
        zoneChoice = zoneId;
        if (zoneId === hostInfo.timezone) {
            timezoneConfirmRequired = false;
            timezoneStatus = "unchanged";
            timezoneMessage = "SYSTEM ALREADY USES " + zoneId;
            return true;
        }
        timezoneConfirmRequired = true;
        timezoneStatus = "confirm";
        timezoneMessage = "CONFIRM SYSTEM-WIDE TIMEZONE // " + zoneId;
        return true;
    }

    function cancelTimezone() {
        timezoneConfirmRequired = false;
        // Revert the visible selection to the verified host zone. A cancelled
        // candidate must never look like an already-applied timezone.
        zoneChoice = "";
        if (timezoneStatus === "confirm") {
            timezoneStatus = "idle";
            timezoneMessage = "TIMEZONE CHANGE CANCELLED";
        }
    }

    function requestTimezone() {
        if (externalSystemAuthBusy || !timezoneConfirmRequired || authSessionActive
                || !ZoneSearch.contains(zoneCatalog, zoneChoice))
            return;
        timezoneConfirmRequired = false;
        authSessionActive = true;
        authFlowStage = "WAITING FOR AUTHENTICATION REQUEST";
        authActionId = "";
        timezoneAuthPending = true;
        timezoneStatus = "auth-preparing";
        timezoneErrorCode = "";
        timezoneMessage = "PREPARING SYSTEM TIMEZONE AUTHORIZATION...";
        authRegistrationFallback.restart();
    }

    function launchTimezoneAfterAgentReady(nativeRegistered) {
        if (!timezoneAuthPending || !authSessionActive
                || timezoneProcess.running)
            return;
        authRegistrationFallback.stop();
        // Keep the same registered PolkitAgent alive until timedatectl exits.
        timezoneStatus = "working";
        timezoneAuthPending = false;
        timezoneMessage = "AUTHENTICATE TO CHANGE SYSTEM TIMEZONE...";
        timezoneProcess.exec([
            "python3", "-B", "-I",
            Quickshell.shellPath("services/time/TimeHostControl.py"),
            "set-timezone", zoneChoice
        ]);
    }

    Process {
        id: zoneCatalogProcess
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                const zones = ZoneSearch.parseCatalog(this.text);
                if (zones.length > 0) {
                    timeSettings.zoneCatalog = zones;
                    timeSettings.zoneCatalogLoaded = true;
                    timeSettings.zoneCatalogFailed = false;
                }
            }
        }
        onExited: function(code, exitStatus) {
            timeSettings.zoneCatalogLoading = false;
            if (code !== 0 || !timeSettings.zoneCatalogLoaded)
                timeSettings.zoneCatalogFailed = true;
        }
    }
    Process {
        id: countryNamesProcess
        running: false
        stdout: StdioCollector {
            onStreamFinished:
                timeSettings.zoneCountryNames =
                    ZoneSearch.parseCountryNames(this.text)
        }
    }
    Process {
        id: countryZonesProcess
        running: false
        stdout: StdioCollector {
            onStreamFinished: timeSettings.zoneCountryTable = this.text
        }
    }
    Process {
        id: timezoneProcess
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const output = JSON.parse(this.text);
                    timeSettings.timezoneStatus =
                        String(output.status || "failed");
                    timeSettings.timezoneMessage =
                        String(output.message || "TIMEZONE RESULT UNAVAILABLE");
                    timeSettings.timezoneErrorCode =
                        String(output.errorCode || "");
                } catch (error) {
                    timeSettings.timezoneStatus = "failed";
                    timeSettings.timezoneErrorCode = "ZONE_RESPONSE";
                    timeSettings.timezoneMessage = "TIMEZONE RESPONSE INVALID";
                }
            }
        }
        onExited: function(code, exitStatus) {
            timeSettings.authSessionActive = false;
            if (code !== 0) {
                timeSettings.timezoneStatus = "failed";
                timeSettings.timezoneErrorCode = "ZONE_PROCESS";
                timeSettings.timezoneMessage = "TIMEZONE PROCESS FAILED";
            }
            timeSettings.refreshHostStatus();
        }
    }

    FileView {
        id: worldFavoritesFile
        path: timeSettings.worldFavoritesPath
        watchChanges: false
        atomicWrites: true
        blockWrites: false
        printErrors: false

        onLoaded: timeSettings.loadWorldFavoriteDocument(worldFavoritesFile.text())
        onLoadFailed: function(error) {
            if (timeSettings.worldFavoriteState === "saving")
                return;
            if (error === FileViewError.FileNotFound) {
                timeSettings.worldFavoriteDocument = Favorites.initialDocument();
                timeSettings.worldFavoriteState = "empty";
                timeSettings.worldFavoriteError = "";
                timeSettings.worldFavoriteMessage = "FAVORITES EMPTY";
            } else {
                timeSettings.worldFavoriteState = "error";
                timeSettings.worldFavoriteError = "FAVORITES_LOAD_FAILED";
                timeSettings.worldFavoriteMessage = "FAVORITES FILE NOT LOADED";
            }
        }
        onSaved: {
            if (timeSettings.worldFavoriteState !== "saving"
                    || timeSettings.worldFavoritePendingDocument === null)
                return;
            const saved = timeSettings.worldFavoritePendingDocument;
            const queued = timeSettings.worldFavoriteQueuedDocument;
            timeSettings.worldFavoriteDocument = saved;
            timeSettings.worldFavoritePendingDocument = null;
            timeSettings.worldFavoriteQueuedDocument = null;
            timeSettings.worldFavoriteError = "";
            if (queued !== null
                    && JSON.stringify(queued.zones) !== JSON.stringify(saved.zones)) {
                timeSettings.beginWorldFavoriteWrite(queued);
            } else {
                timeSettings.worldFavoriteState = "ready";
            }
        }
        onSaveFailed: function(error) {
            timeSettings.worldFavoritePendingDocument = null;
            timeSettings.worldFavoriteQueuedDocument = null;
            timeSettings.worldFavoriteState = "error";
            timeSettings.worldFavoriteError = "FAVORITES_SAVE_FAILED";
            timeSettings.worldFavoriteMessage = "FAVORITES NOT SAVED // CHECK STORAGE";
        }
    }

    FileView {
        id: loginSyncFile
        path: timeSettings.loginSyncPath
        atomicWrites: true
        blockWrites: false
        watchChanges: false
        printErrors: false
        onLoaded: {
            if (timeSettings.loginSyncPendingSave) return;
            try {
                const doc=JSON.parse(loginSyncFile.text());
                if (doc.version !== 1 || typeof doc.enabled !== "boolean") throw Error("invalid");
                timeSettings.loginSyncEnabled=doc.enabled;
                timeSettings.loginSyncReady=true;
                Qt.callLater(timeSettings.startLoginSync);
            } catch (e) { timeSettings.loginSyncMessage="LOGIN SYNC SETTINGS INVALID"; timeSettings.completeLoginStartup(); }
        }
        onLoadFailed: function(error) {
            if (error === FileViewError.FileNotFound) {
                timeSettings.loginSyncReady=true;
                Qt.callLater(timeSettings.startLoginSync);
            } else { timeSettings.loginSyncMessage="LOGIN SYNC SETTINGS UNAVAILABLE"; timeSettings.completeLoginStartup(); }
        }
        onSaved: {
            if (!timeSettings.loginSyncPendingSave) return;
            timeSettings.loginSyncPendingSave=false;
            timeSettings.loginSyncEnabled=timeSettings.loginSyncTarget;
            timeSettings.loginSyncMessage=timeSettings.loginSyncEnabled ? "LOGIN SYNC ON // NEXT LOGIN" : "LOGIN SYNC OFF";
        }
        onSaveFailed: {
            timeSettings.loginSyncPendingSave=false;
            timeSettings.loginSyncMessage="LOGIN SYNC SETTING NOT SAVED";
        }
    }
    Process {
        id: loginSyncProcess
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const output=JSON.parse(this.text);
                    timeSettings.loginSyncMessage=String(output.message || "LOGIN RESULT UNAVAILABLE");
                    timeSettings.loginSyncReceivedStatus=String(output.status || "");
                } catch(e) { timeSettings.loginSyncMessage="LOGIN RESPONSE INVALID"; }
                timeSettings.loginSyncOutputSeen=true;
                timeSettings.completeLoginProcess();
            }
        }
        onExited: function(code, status) {
            timeSettings.loginSyncExitOk=code===0;
            timeSettings.loginSyncExitSeen=true;
            timeSettings.completeLoginProcess();
        }
    }
    Process {
        id: ntpProcess
        stdout: StdioCollector {
            onStreamFinished: {
                try { timeSettings.ntpMessage=String(JSON.parse(this.text).message || "NTP RESULT UNAVAILABLE"); }
                catch(e) { timeSettings.ntpMessage="NTP RESPONSE INVALID"; }
            }
        }
        onExited: function(code, status) {
            timeSettings.authSessionActive=false;
            if (code!==0) timeSettings.ntpMessage="NTP ENABLE PROCESS FAILED";
            timeSettings.refreshHostStatus();
        }
    }

    FileView {
        id: autoCheckFile
        path: timeSettings.autoCheckStoragePath
        watchChanges: false
        atomicWrites: true
        blockWrites: false
        printErrors: false

        onLoaded: {
            if (timeSettings.autoCheckStorageState === "saving")
                return;
            const parsed = AutoCheck.parse(autoCheckFile.text());
            if (!parsed.ok) {
                timeSettings.autoCheckStorageState =
                    parsed.reason === "UNSUPPORTED_VERSION" ? "unsupported" : "error";
                timeSettings.autoCheckErrorCode = parsed.reason;
                return;
            }
            timeSettings.autoCheckDocument = parsed.document;
            timeSettings.autoCheckStorageState = "ready";
            timeSettings.autoCheckErrorCode = "";
            if (!timeSettings.autoCheckReloadHandled) {
                timeSettings.autoCheckReloadHandled = true;
                Qt.callLater(function() {
                    if (timeSettings.autoCheckOpenPendingWhileLoading) {
                        timeSettings.autoCheckOpenPendingWhileLoading = false;
                        timeSettings.checkOnClockOpened();
                    }
                    // Trigger once per Quickshell service load. The standard
                    // due check remains active independently of this toggle.
                    timeSettings.maybeAutoCheckTime("reload");
                    timeSettings.maybeAutoCheckTime();
                });
            } else {
                Qt.callLater(timeSettings.maybeAutoCheckTime);
            }
        }
        onLoadFailed: function(error) {
            if (timeSettings.autoCheckStorageState === "saving")
                return;
            timeSettings.autoCheckStorageState =
                error === FileViewError.FileNotFound ? "empty" : "error";
            timeSettings.autoCheckErrorCode =
                error === FileViewError.FileNotFound ? "" : "SCHEDULE_LOAD_FAILED";
        }
        onSaved: {
            if (timeSettings.autoCheckStorageState !== "saving"
                    || timeSettings.autoCheckPendingDocument === null)
                return;
            const saved = timeSettings.autoCheckPendingDocument;
            const queued = timeSettings.autoCheckQueuedDocument;
            timeSettings.autoCheckDocument = saved;
            timeSettings.autoCheckPendingDocument = null;
            timeSettings.autoCheckQueuedDocument = null;
            timeSettings.autoCheckErrorCode = "";
            if (queued !== null && JSON.stringify(queued) !== JSON.stringify(saved))
                timeSettings.writeAutoCheck(queued);
            else {
                timeSettings.autoCheckStorageState = "ready";
                Qt.callLater(timeSettings.maybeAutoCheckTime);
            }
        }
        onSaveFailed: function(error) {
            timeSettings.autoCheckPendingDocument = null;
            timeSettings.autoCheckQueuedDocument = null;
            timeSettings.autoCheckStorageState = "error";
            timeSettings.autoCheckErrorCode = "SCHEDULE_SAVE_FAILED";
        }
    }

    FileView {
        id: settingsFile
        path: timeSettings.storagePath
        watchChanges: false
        atomicWrites: true
        blockWrites: false
        printErrors: false

        onLoaded: timeSettings.acceptSaved(settingsFile.text())
        onLoadFailed: function(error) {
            if (timeSettings.storageState === "saving")
                return;
            if (error === FileViewError.FileNotFound) {
                timeSettings.document = Policy.initialDocument();
                timeSettings.storageState = "empty";
                timeSettings.errorCode = "";
            } else {
                timeSettings.storageState = "error";
                timeSettings.errorCode = "FILE_LOAD_FAILED";
            }
        }
        onSaved: {
            if (timeSettings.storageState !== "saving"
                    || timeSettings.pendingDocument === null)
                return;
            const saved = timeSettings.pendingDocument;
            const queued = timeSettings.queuedDocument;
            timeSettings.document = saved;
            timeSettings.pendingDocument = null;
            timeSettings.queuedDocument = null;
            timeSettings.errorCode = "";
            if (queued !== null
                    && queued.displayOffsetMs !== saved.displayOffsetMs) {
                timeSettings.beginOffsetWrite(queued);
            } else {
                timeSettings.storageState = "ready";
            }
        }
        onSaveFailed: function(error) {
            timeSettings.pendingDocument = null;
            timeSettings.queuedDocument = null;
            timeSettings.storageState = "error";
            timeSettings.errorCode = "FILE_SAVE_FAILED";
        }
    }

    Process {
        id: hostStatusProcess
        running: false
        stdout: StdioCollector {
            onStreamFinished: timeSettings.acceptHostReadOutput(this.text)
        }
        onExited: function(code, exitStatus) {
            timeSettings.acceptHostReadExit(code, exitStatus);
        }
    }

    Process {
        id: referenceProcess
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const value = JSON.parse(this.text);
                    const offset = Number(value.offsetMs);
                    const uncertainty = Number(value.uncertaintyMs || 0);
                    if (value.status === "measured"
                            && Number.isFinite(offset)
                            && Number.isFinite(uncertainty)
                            && uncertainty >= 0) {
                        timeSettings.referenceOffsetMs = offset;
                        timeSettings.referenceUncertaintyMs = uncertainty;
                        timeSettings.referenceSource =
                            String(value.source || "CHRONYD_ONESHOT");
                        timeSettings.referenceCheckedAtMs = Date.now();
                        timeSettings.referenceStatus = "measured";
                        timeSettings.referenceMessage =
                            "REFERENCE // "
                            + (offset / 1000).toFixed(3) + "S"
                            + (timeSettings.referenceSource === "CHRONY_TRACKING"
                               ? " // DAEMON TRACKING ESTIMATE"
                               : " // CHRONYD MEASUREMENT");
                    } else {
                        timeSettings.referenceStatus = "unavailable";
                        timeSettings.referenceMessage =
                            String(value.message || "NO REFERENCE SAMPLE");
                    }
                } catch (error) {
                    timeSettings.referenceStatus = "unavailable";
                    timeSettings.referenceMessage = "REFERENCE RESULT INVALID";
                }
                if (timeSettings.autoCheckInFlight) {
                    timeSettings.autoCheckResultSeen = true;
                    timeSettings.completeAutoReferenceIfReady();
                }
            }
        }
        onExited: function(code, exitStatus) {
            timeSettings.referenceChecking = false;
            if (code !== 0) {
                timeSettings.referenceStatus = "unavailable";
                timeSettings.referenceMessage = "REFERENCE PROCESS FAILED";
            }
            if (timeSettings.autoCheckInFlight) {
                timeSettings.autoCheckExited = true;
                timeSettings.autoCheckExitOk = code === 0;
                timeSettings.completeAutoReferenceIfReady();
                if (timeSettings.autoCheckInFlight)
                    autoResultDeadline.restart();
            }
        }
    }

    Process {
        id: diagnosticsProcess
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const output = JSON.parse(this.text);
                    timeSettings.diagnosticMessage =
                        String(output.message || "DIAGNOSTIC UNAVAILABLE");
                    timeSettings.diagnosticDetail =
                        String(output.detail || output.errorCode || "");
                } catch (error) {
                    timeSettings.diagnosticMessage = "DIAGNOSTIC RESPONSE INVALID";
                    timeSettings.diagnosticDetail = "";
                }
            }
        }
        onExited: function(code, exitStatus) {
            timeSettings.diagnosticBusy = false;
            if (code !== 0) {
                timeSettings.diagnosticMessage = "DIAGNOSTIC PROCESS FAILED";
                timeSettings.diagnosticDetail = "";
            }
        }
    }

    Process {
        id: resyncProcess
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const value = JSON.parse(this.text);
                    timeSettings.resyncStatus = String(value.status || "failed");
                    timeSettings.resyncMessage =
                        String(value.message || "NO RESYNC RESULT");
                    timeSettings.resyncErrorCode =
                        String(value.errorCode || "");
                    if (timeSettings.loginSyncAuth) timeSettings.loginSyncMessage = timeSettings.resyncMessage;
                    timeSettings.postResyncVerificationPending =
                        value.status === "completed"
                        || value.status === "requested";
                    if (timeSettings.postResyncVerificationPending) {
                        timeSettings.referenceStatus = "unchecked";
                        timeSettings.referenceCheckedAtMs = 0;
                        timeSettings.referenceMessage =
                            "SYNC REQUEST ACCEPTED // VERIFYING RESULT...";
                    }
                    timeSettings.runPostResyncVerification();
                } catch (error) {
                    timeSettings.resyncStatus = "failed";
                    timeSettings.resyncMessage = "RESYNC RESULT UNAVAILABLE";
                }
                timeSettings.refreshHostStatus();
            }
        }
        onExited: function(code, exitStatus) {
            timeSettings.authSessionActive = false;
            if (code !== 0) {
                timeSettings.postResyncVerificationPending = false;
                timeSettings.resyncStatus = "failed";
                timeSettings.resyncMessage = "RESYNC PROCESS FAILED";
                if (timeSettings.loginSyncAuth) timeSettings.loginSyncMessage = timeSettings.resyncMessage;
            }
            // Collector/exited callbacks may arrive in either order. A single
            // pending flag ensures both completed and requested paths get
            // exactly one read-only follow-up check, not a second time change.
            timeSettings.runPostResyncVerification();
        }
    }
}
