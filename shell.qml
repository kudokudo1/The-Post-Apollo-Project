//@ pragma UseQApplication
import Quickshell
import QtQuick
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pipewire

import "modules"
import "components"

import "widgets"
import "widgets/AppControlNativeArtwork.js" as NativeAppPresentation
import "services/camera/ZoomIdentityPolicy.js" as ZoomDesktopIdentity
import "widgets/messanger"
import "widgets/weather"
import "widgets/notifications"

import "services/weather"
import "services/system"
import "services/display" as DisplayControl
import "services/tesseract" as TesseractBackend
import "services/kill" as KillBackend
import "services/audio" as AudioOwner
import qs.services.hub
import qs.services.location
import qs.services.time
import qs.services.memory
import qs.services.storage
import qs.services.input
import "services/input/ControlMenuActionPolicy.js" as ControlMenuPolicy
import qs.services.diagnostics
import "services/diagnostics/CpuPlusDiagnosticsPolicy.js" as DiagnosticPolicy
import "services/system/SystemDetailDemand.js" as SystemDetailDemand
import "services/hub/ApolloHubProcessesPolicy.js" as HubProcessesPolicy
import "services/favorites/FavoritesAppSelectionPolicy.js" as AppFavoriteSelection
import "services/favorites/FavoritesSystemSelectionPolicy.js" as SystemFavoriteSelection
import "services/favorites/FavoritesSystemWatchSelectionPolicy.js" as SystemWatchSelection
import "services/favorites/FavoritesThermalSelectionPolicy.js" as ThermalFavoriteSelection
import qs.services.notifications
import qs.services.tomograph as TomographReports

import QtQuick.Effects
import Qt5Compat.GraphicalEffects

PanelWindow {
    id: shellRoot

    Binding {
        target: KillBackend.KillStore
        property: "cpuVisible"
        value: cpuPlusWindow.menuOpen && cpuPlusWindow.selectedModeIndex === 1
    }
    Binding {
        target: KillBackend.KillStore
        property: "cpuPlusOpen"
        value: cpuPlusWindow.menuOpen
    }
    Binding {
        target: KillBackend.KillStore
        property: "hubProcessesVisible"
        value: apolloHubWindow.menuOpen
    }

    // Keep the idle diagnostic session referenced by the root, not a transient pane.
    readonly property var diagnosticSessionOwner: CpuPlusDiagnostics
    // Passive lifecycle observer; no capture is started by mounting the shell.
    DiagnosticDumpResourceCapture { id: universalResources }
    DiagnosticWidgetLifecycleAdapter {
        id: universalLifecycle
        resourceCapture: universalResources
        blocked: CpuPlusDiagnostics.busy || CpuPlusDiagnostics.faulted || CpuPlusDiagnostics.archiveBusy ||
            CpuPlusDiagnostics.workflowCatalogBusy || CpuPlusDiagnostics.setActive
        sources: ({
            "appcontrol": appControlHost.window,
            "camera": cameraWindow,
            "hospital": hospitalWindow,
            "finance": financeWidgetHost.window,
            "git": gitHost.window,
            "company-network": companyNetworkWindow,
            "tasks": tasksWindow,
            "forest": forestWindow,
            "apollo-hub": apolloHubWindow,
            "cpuplus": cpuPlusWindow,
            "weather": weatherStationWindow,
            "social": messagingWindow,
            "time": timewWindow,
            "notifications": notificationsHubWindow,
            "media": sharedMediaDock
        })
    }
    Binding {
        target: CpuPlusDiagnostics
        property: "lifecycleRecorder"
        value: universalLifecycle
    }
    Binding {
        target: CpuPlusDiagnostics
        property: "appControlMode"
        value: cpuPlusWindow.menuOpen && appControlHost.menuOpen ? "mixed"
            : cpuPlusWindow.menuOpen ? (cpuPlusWindow.selectedModeIndex === 1 ? "cpu-kill" : "other")
            : !appControlHost.menuOpen || !appControlHost.window ? "closed"
            : appControlHost.window.selectedModeIndex === appControlHost.window.appsModeIndex ? "app"
            : appControlHost.window.selectedModeIndex === appControlHost.window.killModeIndex ? "kill" : "other"
    }
    Connections {
        target: CpuPlusDiagnostics
        function onCaptureFinished(job, reportId) {
            const notice = DiagnosticPolicy.noticeFor(job, CpuPlusDiagnostics.reportFor(job, reportId));
            if (notice) NotificationsService.pushRich(notice);
        }
    }

    // This shell is developed by multiple concurrent writers. Quickshell's
    // automatic file watcher can reload partially-updated QML graphs while
    // shader-backed items are being detached, which has repeatedly crashed
    // QtQuick in QQuickShaderEffectSource::itemChange() on Qt 6.11.
    //
    // Keep the live shell stable while files change. Apply updates with an
    // explicit process restart instead of in-process hot reload.
    Binding {
        target: SelectedTextDraftRouter
        property: "notesDestination"
        value: function(text) { return tasksWindow.openSelectedTextDraft(text); }
    }
    Binding {
        target: SelectedTextDraftRouter
        property: "cherryDestination"
        value: function(text) { return hyperVoiceReader.openSelectedTextDraft(text); }
    }
    Component.onCompleted: {
        startupCoordinator.record("shell-completed");
        Quickshell.watchFiles = false;
        // Preserve one warm collector, now independent of widget visibility.
        KillBackend.KillStore.collectionEnabled = true;
        // One guarded cursor resume; no saved preference means no mutation.
        Qt.callLater(() => CursorSettings.resumeSavedSelection());
    }

    // User-Sway hotkeys: the system-owned bootstrap performs an isolated,
    // one-shot safety audit. Never start arbitrary Processes in shell.qml
    // (Tasks/Connections owns that root security boundary).
    SwayWidgetHotkeyBootstrap {
        id: postApolloWidgetHotkeyBootstrap
    }

    // Register an in-shell graphical Polkit agent only during an explicitly
    // confirmed Clock/CPU++ resync. Keep ordinary shell startup unchanged and
    // release the authentication surface after the privileged command exits.
    // Lazy loading isolates optional Quickshell Polkit support; the existing
    // backend reports authorization failures if the module is unavailable.
    LazyLoader {
        id: timeResyncAuthLoader
        // Remain loaded for the ENTIRE authorization + command lifetime.
        // Otherwise the registered agent can vanish before pkexec talks to it.
        active: TimeSettings.authSessionActive
                || TimeSettings.resyncAuthPending
                || TimeSettings.timezoneAuthPending
                || MemoryOperation.busy
                || StorageReclaim.busy
        source: Quickshell.shellPath("widgets/TimeResyncAuthW.qml")
    }
    Binding {
        target: timeResyncAuthLoader.active ? timeResyncAuthLoader.item : null
        property: "ownerOutput"
        value: shellRoot.bottomDockMayMap ? shellRoot.bottomDockOutput : null
    }

    // Nurse 3c // opt-in only. A missed QML Timer deadline reveals that the
    // main event loop could not process this timer promptly; it is NOT a
    // function profiler and does not attribute the cause of the delay.
    // Keep this lightweight, dormant by default, and independent of focus.
    readonly property bool syntagmaLagProbeEnabled:
        String(Quickshell.env("POST_APOLLO_UI_LAG_PROBE") || "").trim() === "1"
    // Diagnostic correlation only: never drives widget state or focus.
    property double syntagmaHospitalLastModeChangeMs: 0

    Timer {
        id: syntagmaEventLoopProbe
        interval: 100
        repeat: true
        running: shellRoot.syntagmaLagProbeEnabled || CpuPlusDiagnostics.appControlCaptureActive || CpuPlusDiagnostics.stallCaptureActive || universalLifecycle.observing
        property double previousTickMs: 0

        onRunningChanged: {
            if (running)
                previousTickMs = Date.now();
        }

        onTriggered: {
            const now = Date.now();
            const elapsed = now - previousTickMs;
            previousTickMs = now;
            if (universalLifecycle.observing)
                universalLifecycle.loopTick(elapsed,now);
            if (CpuPlusDiagnostics.stallCaptureActive)
                CpuPlusDiagnostics.recordStallTick(now);

            if (elapsed >= 350) {
                if (CpuPlusDiagnostics.appControlCaptureActive)
                    CpuPlusDiagnostics.recordWork("event-loop-gap", elapsed, now);
                if (!shellRoot.syntagmaLagProbeEnabled)
                    return;
                const modeAgeMs = shellRoot.syntagmaHospitalLastModeChangeMs > 0
                                  ? now - shellRoot.syntagmaHospitalLastModeChangeMs : -1;
                console.warn(
                    "SYNTAGMA_LAG_PROBE // event-loop interval "
                    + elapsed + "ms (target 100ms)"
                    + " // git=" + gitHost.menuOpen
                    + " hospital=" + hospitalWindow.menuOpen
                    + " notifications=" + notificationsHubWindow.menuOpen
                    + " tsMs=" + now
                    + " hospitalMode=" + (hospitalWindow.operationsSurface || "surgery")
                    + " hospitalModeAgeMs=" + modeAgeMs
                );
            }
        }
    }

    function reportSyntagmaToggleTime(widgetName, startMs, nowOpen) {
        if (startMs && universalLifecycle.measures(widgetName)) {
            const now=Date.now();
            universalLifecycle.timing(widgetName,"dock","toggle","",now-startMs,now);
        }
        if (!syntagmaLagProbeEnabled)
            return;

        console.warn(
            "SYNTAGMA_LAG_PROBE // " + widgetName
            + " dock toggle synchronous=" + (Date.now() - startMs)
            + "ms // nowOpen=" + nowOpen
        );
    }

    // Opt-in, in-process diagnostic only. Disabled by default. Only
    // navigation key codes and Qt focus-state metadata are logged, never text.
    property bool focusKeyTraceEnabled: false

    IpcHandler {
        target: "focusKeyTrace"

        function start(): void {
            shellRoot.focusKeyTraceEnabled = true;
        }

        function stop(): void {
            shellRoot.focusKeyTraceEnabled = false;
        }

        function status(): bool {
            return shellRoot.focusKeyTraceEnabled;
        }
    }

    // One spatial request executor for the enrolled Tesseract widgets.
    TesseractBackend.SpatialWidgetRegistry { id: sharedWidgetRegistry }
    TesseractBackend.SpatialRequestRouter {
        id: sharedSpatialRouter
        registry: sharedWidgetRegistry
    }

    // Single ownership coordinator for the initial Git/Hospital pilot.
    // Existing property readers remain compatible with the shared owner.
    KeyboardOwnershipCoordinator {
        id: keyboardOwnership

        // Opt-in read-only trace: logical owner changes and temporary
        // Exclusive acquisition start/end can be correlated with actual
        // Git/Hospital Shortcut activation in the same Quickshell log.
        onOwnerChanged: {
            if (shellRoot.focusKeyTraceEnabled)
                console.warn("FOCUS_KEY_TRACE // coordinator // owner-changed"
                             + " tsMs=" + Date.now()
                             + " owner=" + owner
                             + " boost=" + boostOwner);
        }
        onBoostOwnerChanged: {
            if (shellRoot.focusKeyTraceEnabled)
                console.warn("FOCUS_KEY_TRACE // coordinator // boost-changed"
                             + " tsMs=" + Date.now()
                             + " owner=" + owner
                             + " boost=" + boostOwner);
        }
    }
    property alias controlKeyboardOwner: keyboardOwnership.owner

    function requestControlKeyboard(id, reason) {
        // Koinoikos selection and ordinary menu ownership cannot diverge:
        // a pointer-entry/open request in that mode must update both.
        if (relationshipFocus.active && relationshipFocus.owner !== id)
            relationshipFocus.selectOwner(id);
        return keyboardOwnership.claim(id, reason);
    }

    // Apollo notification destinations are delivered within this already-
    // running shell to existing widget instances. Never launch another
    // Quickshell process or mutate the active Hospital Room/Patient.
    function openApolloNotificationRoute(destination) {
        const route = destination || {};
        const widget = String(route.widget || "");
        if (widget === "camera" && route.view === "zoom"
                && ["native","web"].includes(route.surface)) {
            return cameraWindow.openZoomFromNavigation(route.surface);
        }
        if (widget === "social") {
            if (route.view === "phone")
                return messagingWindow.openPhoneFromNotification();
            if (route.view === "discord") {
                messagingWindow.openDiscordFromTray();
                return true;
            }
            return false;
        }
        if (widget === "cpu") {
            // Typed warning navigation opens the existing protected KILL
            // workspace and requests one fresh evidence read; no action.
            if (route.mode === "kill") {
                const opened=shellRoot.openApolloFavoriteOwner("appcontrol","KILL");
                if(opened&&route.appSupportService==="gtk-file-picker") {
                    KillBackend.KillStore.beginAppSupportReview();
                    appSupportNotice.requestReview();
                }
                return opened;
            }
            if (route.view === "diagnostics") {
                if (!CpuPlusDiagnostics.selectExactReport(route.reportKind, route.reportId, false)) return false;
                if (!cpuPlusWindow.menuOpen) cpuPlusWindow.open();
                cpuPlusWindow.selectMode(3);
                cpuPlusWindow.selectSystemSubMode("ALL");
                // Deliver report view after selecting the durable general workspace.
                CpuPlusDiagnostics.pendingReportView = true;
                shellRoot.requestControlKeyboard("cpu", "notification-route");
                return true;
            }
            if (!cpuPlusWindow.menuOpen)
                cpuPlusWindow.open();
            if (route.mode === "thermal") {
                cpuPlusWindow.selectMode(2);
                cpuPlusWindow.selectThermalSubMode(route.subMode === "fan" ? 1 : 0);
            } else if (route.mode === "system") {
                cpuPlusWindow.selectMode(3);
                cpuPlusWindow.selectSystemSubMode(String(route.subMode || "ALL"));
            } else {
                return false;
            }
            shellRoot.requestControlKeyboard("cpu", "notification-route");
            return true;
        }
        if (widget === "weather") {
            const view = String(route.view || "");
            if (!weatherStationWindow.openNotificationView(view))
                return false;
            shellRoot.requestControlKeyboard("weather", "notification-route");
            return true;
        }
        if (widget === "hospital") {
            if (!hospitalWindow.menuOpen)
                hospitalWindow.open();
            if (route.view === "reports")
                hospitalWindow.openReports(String(route.team || ""));
            else if (route.view === "reception")
                hospitalWindow.openReception();
            else
                return false;
            shellRoot.requestControlKeyboard("hospital", "notification-route");
            return true;
        }
        if (widget === "git") {
            const gitWindow = gitHost.build();
            if (!gitWindow)
                return false;
            if (route.view === "pull") {
                if (!gitWindow.openGithubPullRequest(
                        String(route.repository || ""), Number(route.number || 0)))
                    return false;
            } else {
                if (!gitWindow.menuOpen)
                    gitWindow.open();
                if (route.view === "operations") {
                    gitWindow.showGitPage();
                    gitWindow.showGitOperations();
                } else if (route.view === "issues") {
                    gitWindow.showGithubPage();
                    gitWindow.showGithubIssues();
                } else if (route.view === "github") {
                    gitWindow.showGithubPage();
                    gitWindow.showGithubControl();
                } else {
                    return false;
                }
            }
            shellRoot.requestControlKeyboard("git", "notification-route");
            return true;
        }
        if (widget === "time" && route.view === "alarm") {
            // Navigate the existing Clock window. TimeW resolves the saved
            // ID again, and refuses to overwrite an unsaved alarm note.
            return timewWindow.openNotificationAlarm(route.alarmId);
        }
        if (widget === "notifications" && route.view === "system") {
            notificationsHubWindow.open();
            notificationsHubWindow.activeFilter = "system";
            shellRoot.requestControlKeyboard("notifications", "notification-route");
            return true;
        }
        console.warn("Notification destination unavailable:", widget);
        return false;
    }

    Connections {
        target: NotificationsService
        function onApolloNavigationRequested(destination) {
            shellRoot.openApolloNotificationRoute(destination);
        }
    }

    // U7b-E: opaque thermal/fan selector only. AppControl resolves against
    // its original saved keys and live sensor rows, never executes a fan action.
    function openApolloSavedThermal(token, onAccepted) {
        if(!ThermalFavoriteSelection.validToken(token))
            return false;
        return appControlHost.withWindow(function(appControlWindow) {
            if (!appControlWindow.selectSavedThermal(token))
                return false;
            shellRoot.requestControlKeyboard("appcontrol","favorites-thermal-reading");
            if (onAccepted) onAccepted();
            return true;
        });
    }

    // U7b-D: SYSTEM view selection is fixed to a four-token allowlist. The
    // AppControl owner independently rechecks its saved key and live metric.
    function openApolloSavedSystemMetric(metric, onAccepted) {
        if(!SystemFavoriteSelection.validMetric(metric))
            return false;
        return appControlHost.withWindow(function(appControlWindow) {
            if (!appControlWindow.selectSavedSystemMetric(metric))
                return false;
            shellRoot.requestControlKeyboard("appcontrol","favorites-system-metric");
            if (onAccepted) onAccepted();
            return true;
        });
    }

    // U7b-J: a short opaque token selects an existing SYSTEM row/watch box.
    // Device targets, commands, URLs, original keys and saved box identities
    // never cross this shell boundary.
    function openApolloSavedSystemWatch(token, onAccepted) {
        if(!SystemWatchSelection.validToken(token))
            return false;
        return appControlHost.withWindow(function(appControlWindow) {
            if (!appControlWindow.selectSavedSystemWatch(token))
                return false;
            shellRoot.requestControlKeyboard("appcontrol","favorites-system-watch");
            if (onAccepted) onAccepted();
            return true;
        });
    }

    // U7b-C: AppControl-specific desktop selection, never a generic executor.
    // Shell admits only conservative installed-app IDs; the owner rechecks
    // favorite membership and the live DesktopEntries inventory.
    function openApolloSavedApp(desktopId, onAccepted) {
        if(!AppFavoriteSelection.validDesktopId(desktopId))
            return false;
        return appControlHost.withWindow(function(appControlWindow) {
            if (!appControlWindow.selectSavedApplication(desktopId))
                return false;
            shellRoot.requestControlKeyboard("appcontrol","favorites-saved-app");
            if (onAccepted) onAccepted();
            return true;
        });
    }

    // U7b: separate exact-item path. Shell checks the fixed route allowlist,
    // then Weather checks its current saved membership. This cannot become
    // an arbitrary URL, command, file path, station player or process action.
    function openApolloFavoriteItem(owner,route) {
        const homeRoutes={
            "home/auto":true, "home/quick":true,
            "home/snapshot":true, "home/history":true,
            "home/runtime":true, "home/health":true
        };
        if (owner!=="weather" ||
                !Object.prototype.hasOwnProperty.call(homeRoutes,route))
            return false;
        if (!weatherStationWindow.openSavedHomePanel(route))
            return false;
        shellRoot.requestControlKeyboard("weather","favorites-exact-item");
        return true;
    }

    // Separate exact-item Clock route, never part of U7a generic owner
    // navigation. Numeric IDs only; TimeW + original owner revalidate
    // durable membership after this lightweight lexical gate.
    function openApolloFavoriteClockItem(kind,id) {
        if (typeof id !== "string") return false;
        if (kind === "alarm") {
            if (!/^[1-9][0-9]{0,14}$/.test(id)
                    || !Number.isSafeInteger(Number(id)))
                return false;
        } else if (kind === "angel") {
            if (!/^[0-9]{1,8}$/.test(id)) return false;
        } else return false;
        return timewWindow.openFavoriteClockItem(kind,id);
    }

    // U7a: explicit Favorites owner navigation only. These destinations
    // contain fixed menu/view names, NEVER saved resource keys, paths, PIDs,
    // process commands, station URLs or Hospital record identities.
    function openApolloFavoriteOwner(owner,view,onAccepted) {
        if (owner==="clock" && (view==="alarm" || view==="angel")) {
            // The Clock owner chooses its existing ALARM or ANGEL view.
            // Do not transfer arbitrary saved IDs or create another window.
            return timewWindow.openFavoriteView(view);
        }
        // KILL favorites retain their historical owner key, but their
        // inspection destination is the independent CPU++ KILL workspace.
        if (owner==="appcontrol" && view==="KILL") {
            if (!KillBackend.KillStore.collectionEnabled) return false;
            cpuPlusWindow.selectMode(1);
            if (!cpuPlusWindow.menuOpen) cpuPlusWindow.open();
            shellRoot.requestControlKeyboard("cpu","favorites-owner");
            return true;
        }
        if(owner==="appcontrol") {
            // Validate before building: a rejected route must not build it.
            if (["FAVORITES","APPS","FILES","RUN","WINDOWS","THERMAL","SYSTEM"]
                    .indexOf(view) === -1) return false;
            return appControlHost.withWindow(function(appControlWindow) {
                const modes={
                    "FAVORITES":appControlWindow.favoritesModeIndex,
                    "APPS":appControlWindow.appsModeIndex,
                    "FILES":appControlWindow.filesModeIndex,
                    "RUN":appControlWindow.runModeIndex,
                    "WINDOWS":appControlWindow.windowsModeIndex,
                    "THERMAL":appControlWindow.thermalModeIndex,
                    "SYSTEM":appControlWindow.systemModeIndex
                };
                if (!Object.prototype.hasOwnProperty.call(modes,view)) return false;
                appControlHost.menuOpen=true;
                // Owner performs its own mode switch. No selected item actuation.
                appControlWindow.switchMode(modes[view],false);
                shellRoot.requestControlKeyboard("appcontrol","favorites-owner");
                if (onAccepted) onAccepted();
                return true;
            });
        }
        if(owner==="weather" && (view==="home" || view==="radio")) {
            if(!weatherStationWindow.openNotificationView(view))
                return false;
            shellRoot.requestControlKeyboard("weather","favorites-owner");
            return true;
        }
        if(owner==="notifications" && view==="favorites") {
            notificationsHubWindow.open();
            notificationsHubWindow.activeFilter="favorites";
            shellRoot.requestControlKeyboard("notifications","favorites-owner");
            return true;
        }
        if(owner==="hospital" && view==="reception") {
            if(!hospitalWindow.menuOpen)
                hospitalWindow.open();
            else
                hospitalWindow.openReception();
            shellRoot.requestControlKeyboard("hospital","favorites-owner");
            return true;
        }
        return false;
    }

    function swapControlKeyboardOwner() {
        if (!hospitalWindow.menuOpen || !gitHost.menuOpen)
            return;

        shellRoot.requestControlKeyboard(
            controlKeyboardOwner === "hospital" ? "git" : "hospital",
            "ctrl-tab"
        );
    }

    // Sway owns Koinoikos directional navigation, Quickshell owns the
    // focusable layer-shell menu registry and the selected menu keyboard.
    RelationshipFocusBroker {
        id: relationshipFocus
        appControl: appControlHost.window
        hospital: hospitalWindow
        git: gitHost.window
        finance: financeWidgetHost.window
        cpu: cpuPlusWindow
        weather: weatherStationWindow
        notifications: notificationsHubWindow
        hostOwner: shellRoot.controlKeyboardOwner
        boostOwner: keyboardOwnership.boostOwner

        onOwnerChanged: {
            // Koinoikos selection and the shared logical keyboard owner must
            // agree for EVERY registered widget. The coordinator grants an
            // Exclusive pulse only to the adapters that already use it.
            if (active && owner !== "")
                keyboardOwnership.claim(owner, "koinoikos");
        }

        onPreviousOwnerRestorationRequested: function(previous) {
            // The previous shared owner is remembered without forcing
            // another compositor steal when the held gesture ends.
            if (previous === "hospital" && hospitalWindow.menuOpen)
                shellRoot.controlKeyboardOwner = "hospital";
            else if (previous === "git" && gitHost.menuOpen)
                shellRoot.controlKeyboardOwner = "git";
            else if (previous === "finance" && financeWidgetHost.menuOpen)
                shellRoot.controlKeyboardOwner = "finance";
            else if (previous === "notifications" && notificationsHubWindow.menuOpen)
                shellRoot.controlKeyboardOwner = "notifications";
        }
    }

    ShellDisplaySettings { id: shellDisplayPreferences }
    DisplayControl.SwayDisplaySettings { id: swayDisplaySettings }

    readonly property var preferredShellOutput: shellDisplayPreferences.effectiveOutput
    screen: preferredShellOutput
    visible: preferredShellOutput !== null

    // A secondary output seen during enumeration is not a decision. Wait
    // for the top bar to actually map on the same resolved primary output.
    readonly property var bottomDockOutput:
        backingWindowVisible && preferredShellOutput && screen === preferredShellOutput
        ? preferredShellOutput : null

    // Target assignment and first mapping are separate steps. Showing the
    // lower surface in the same binding turn as screen selection can map
    // a surface with compositor-default placement before setScreen runs.
    property bool bottomDockMayMap: false
    function armBottomDockMapping() {
        bottomDockMayMap = bottomDockOutput !== null;
    }
    // Do not compile the startup witness or start a side process by default.
    Loader {
        id: startupReadinessWitness
        active: !!Quickshell.env("POST_APOLLO_STARTUP_TOKEN")
        source: active ? Qt.resolvedUrl("components/StartupReadinessWitness.qml") : ""
        onLoaded: {
            item.topPanel = shellRoot;
            item.bottomPanel = bottomCenterTrayWindow;
            item.targetOutput = Qt.binding(() => shellRoot.bottomDockOutput);
            item.milestones = Qt.binding(() => startupCoordinator.milestones);
        }
    }

    // The rail boundary is independent of optional setup or network data.
    WidgetStartupCoordinator {
        id: startupCoordinator
        desiredOutput: shellRoot.preferredShellOutput
        topPanel: shellRoot
        bottomPanel: bottomCenterTrayWindow
        targetOutput: shellRoot.bottomDockOutput
        prepareJobs: [
            function() { appControlHost.prepare(); },
            // Read/schedule optional restoration, not construct the roster
            // in this coordinator turn. Its existing exact custody checks
            // still own the subsequent asynchronous restoration.
            function() { apolloSongLayouts.armStartupRestore(); },
            function() { apolloSongGear.observeHostUsbStorage = true; }
        ]
    }
    WidgetLifecycleTiming {
        widgetId: "appcontrol"
        opened: appControlHost.menuOpen
        panel: appControlHost.window
        contentReady: !!panel && panel.firstContentFrame
    }
    WidgetLifecycleTiming {
        widgetId: "finance"
        opened: financeWidgetHost.menuOpen
        panel: financeWidgetHost.window
    }
    WidgetLifecycleTiming {
        widgetId: "git"
        opened: gitHost.menuOpen
        panel: gitHost.window
        contentReady: !!panel && panel.openContentReady
    }

    onBottomDockOutputChanged: {
        // Re-arm after every actual output change, not only a null gap. This
        // gives all dependent window screen assignments a turn to settle.
        bottomDockMayMap = false;
        if (bottomDockOutput !== null)
            Qt.callLater(armBottomDockMapping);
    }

    anchors {
        top: true
        bottom: false
        left: true
        right: true
    }

    // Match the bottom corner dock faces: 10px outer + 15px inner.
    // The top module rows already have 5px internal side insets.
    margins {
        left: 20
        right: 20
        bottom: 3
    }

    // Shared top dock reservation; layer-shell consumers use this once.
    readonly property real topDockReservation: backingWindowVisible && anchors.top && !anchors.bottom
        && exclusionMode !== ExclusionMode.Ignore
        ? Math.max(0, margins.top + (exclusionMode === ExclusionMode.Auto ? height : exclusiveZone)) : 0

    // ===== BAR ==================================================

    WlrLayershell.layer: WlrLayer.Bottom

    implicitHeight: 70

    color: "transparent"

    Shortcut {
        sequence: "Ctrl+Tab"
        context: Qt.ApplicationShortcut
        enabled: !relationshipFocus.active
                 && hospitalWindow.menuOpen && gitHost.menuOpen
                 && (shellRoot.controlKeyboardOwner === "hospital" && hospitalWindow.menuShortcutFocusAvailable
                     || shellRoot.controlKeyboardOwner === "git" && !!gitHost.window?.menuShortcutFocusAvailable)
        onActivated: shellRoot.swapControlKeyboardOwner()
    }

    // Moved from AppControlW: the window is built on first open, so the
    // resident host answers IPC (same four functions, same semantics).
    IpcHandler {
        target: "appControl"

        function toggle(): void {
            appControlHost.toggle();
        }

        function open(): void {
            appControlHost.menuOpen = true;
        }

        function close(): void {
            appControlHost.close();
        }

        function isOpen(): bool {
            return appControlHost.presenting;
        }
    }

    // CPU++ borrows AppControl's display/action helpers (Monitor icons,
    // accents, contributor rows, system actions, favorite descriptors), so
    // the first CPU++ open starts or joins the mount without opening it.
    // The existing appControlWindow binding supplies helpers when ready.
    Connections {
        target: cpuPlusWindow
        function onMenuOpenChanged() {
            if (cpuPlusWindow.menuOpen)
                appControlHost.build();
        }
    }

    // Both existing Sway shortcuts and explicitly armed tablet pad actions
    // use the same fixed menu owner callbacks. No arbitrary command route.
    function routeControlMenu(action) {
        return ControlMenuPolicy.dispatch(action,{
            git:()=>gitHost.toggle(),hospital:()=>hospitalWindow.toggle(),
            todo:()=>tasksWindow.toggle(),
            social:()=>Qt.callLater(function(){messagingWindow.menuOpen=!messagingWindow.menuOpen;}),
            finance:()=>financeWidgetHost.toggle(),notifications:()=>notificationsHubWindow.toggle(),
            apolloHub:()=>apolloHubWindow.toggle(),clock:()=>timewWindow.toggle(),
            weatherStation:()=>weatherStationWindow.toggle(),media:()=>sharedMediaDock.toggleDeck()
        });
    }
    TabletPadOwner{id:sharedTabletPadOwner;onActionRequested:action=>shellRoot.routeControlMenu(action)}
    IpcHandler {
        target: "controlMenus"
        function git(): void { shellRoot.routeControlMenu("git"); }
        function hospital(): void { shellRoot.routeControlMenu("hospital"); }
        function todo(): void { shellRoot.routeControlMenu("todo"); }
        function social(): void { shellRoot.routeControlMenu("social"); }
        function finance(): void { shellRoot.routeControlMenu("finance"); }
        function notifications(): void { shellRoot.routeControlMenu("notifications"); }
        function apolloHub(): void { shellRoot.routeControlMenu("apolloHub"); }
        function clock(): void { shellRoot.routeControlMenu("clock"); }
        function weatherStation(): void { shellRoot.routeControlMenu("weatherStation"); }
        function media(): void { shellRoot.routeControlMenu("media"); }
    }

    // ===== SERVICES =============================================

    WeatherPersistentCacheStore {
        id: weatherPersistentCache
    }

    // Per-coordinate Home/Explore cache stays separate from the legacy one.
    WeatherPlaceCacheStore {
        id: weatherPlaceCache
    }

    WeatherLiveHistoryStore {
        id: weatherLiveHistory
    }

    WeatherEventArchiveStore {
        id: weatherEventArchive
    }

    WeatherDossierArchiveStore {
        id: weatherDossierArchive
    }

    WeatherService {
        id: weatherService
        cacheStore: weatherPersistentCache
        locationCacheStore: weatherPlaceCache
        historyStore: weatherLiveHistory
        // Single shared operator-selected Home/Explore point for weather,
        // astronomy coordinates, nearby-gauge sources and AQI requests.
        placeRegistry: PlaceRegistry
    }

    // P3-B DRAFT INTEGRATION GATE: Team 6's one shared stream owner.
    // AppControl's old donor audio host still exists, so this lifetime
    // insertion needs T3/Team 6 owner acceptance before merging.
    // No automatic streams poll: refresh is a direct Hub user request.
    AudioOwner.ApplicationAudioService {
        id: team6AudioOwner
    }
    ApolloHubAudioStreamGate {
        id: hubAudioStreams
        audioOwner: team6AudioOwner
    }

    // ApolloHub reads the same live WeatherService as Weather Station.
    // This bridge is read-only and starts no additional weather fetches.
    ApolloHubLiveBridge {
        id: apolloHubLive
        weatherSource: weatherService
        // Share Network dock's live iw reading; no new speed observer.
        networkDockSource: sharedNetworkDock
        // B2: same singleton already used by CPU++ and AppControl.
        systemSource: sharedSystemTelemetry
        // B4: consume the ONE Media Dock's existing controller/selection.
        // Both references are read by the bridge; it never commands playback.
        mediaControllerSource: sharedMediaDock.hubMediaController
        selectedMprisBusName: sharedMediaDock.hubSelectedMprisBusName
        // Feed the already-running dock's 2s MPD observation: no new poller.
        mpdDockSource: sharedMediaDock
    }

    // Clock's existing durable scheduler fans out to the normal Notifications
    // policy/history/popup service. This is a passive listener, not a second
    // alarm timer, notify-send service or audio player.
    ClockAlarmNotificationProducer {}
    StartupNotificationProducer {}
    GitHubFeedNotificationProducer { id: githubNotificationFeed }

    // Official NWS alerts only when an operator-pinned geographic point exists.
    NwsOfficialAlertNotificationProducer {
        id: nwsOfficialAlerts
        cacheStore: weatherPersistentCache
    }

    // Observe existing AQI readings without touching Weather Station fetching.
    WeatherAqiNotificationProducer {
        weatherService: weatherService
    }

    // Daily current-conditions brief from existing weather readings only.
    WeatherReportNotificationProducer {
        id: weatherDailyReportSource
        weatherService: weatherService
    }

    SpaceService {
        id: spaceService
        cacheStore: weatherPersistentCache
        historyStore: weatherLiveHistory
    }

    // Daily observational brief from the same Space data as Weather Station.
    SolarReportNotificationProducer {
        id: solarDailyReportSource
        spaceService: spaceService
    }

    // Storm transitions from the SAME NOAA Kp observations, not new polling.
    SolarStormNotificationProducer {
        spaceService: spaceService
    }

    // One session-wide hardware state. AppControl and CPU++ consume these
    // same instances instead of starting independent telemetry/control stacks.
    SystemHardwareNameplates {
        id: sharedHardwareNameplates
        systemRows: sharedSystemTelemetry.systemRows
        demanded: (cpuPlusWindow.menuOpen && cpuPlusWindow.selectedModeIndex === 3)
            || (!!appControlHost.window && appControlHost.window.menuOpen
                && appControlHost.window.selectedModeIndex === appControlHost.window.systemModeIndex)
    }

    SystemTelemetry {
        id: sharedSystemTelemetry

        // One shared periodic clock, not one timer per consuming window.
        // A second visible consumer at the same cadence does not restart it.
        // Preserve the former favorites-only slow demand and passive on-demand
        // Hub/alert/watch routes without retaining an inactive monitor owner.
        periodicIntervalMs: {
            const app = appControlHost.window;
            return SystemDetailDemand.periodicInterval(
                cpuPlusWindow.menuOpen && (cpuPlusWindow.selectedModeIndex === 2 || cpuPlusWindow.selectedModeIndex === 3),
                !!app && app.menuOpen && (app.selectedModeIndex === app.thermalModeIndex || app.selectedModeIndex === app.systemModeIndex),
                !!app && app.hasMonitorFavorites());
        }

        // One shared acquisition, union of currently visible detail consumers.
        // Hub, alerts and saved watch boxes retain fresh summary measurements.
        contributorDemand: {
            const cpuDetail = cpuPlusWindow.menuOpen && cpuPlusWindow.selectedModeIndex === 3
                ? cpuPlusWindow.selectedMonitorEntry() : null;
            const appControlWindow = appControlHost.window;
            let appDetail = null;
            if (appControlHost.menuOpen && appControlWindow
                    && appControlWindow.selectedResultIsSystemComponent()) {
                const entry = appControlWindow.selectedResult();
                appDetail = appControlWindow.favoriteSourceItem(entry) || entry;
            }
            return SystemDetailDemand.contributorKinds([
                {entry: cpuDetail, subscribed: cpuPlusWindow.systemDetailSubscribed},
                {entry: appDetail, subscribed: true}
            ]);
        }

        onFanRowsChanged: {
            sharedFanControl.reconcilePendingPercent(fanRows);
        }
    }

    // Hardware-limit warnings reuse CPU++ / AppControl's existing samples.
    CpuPlusThermalNotificationProducer {
        telemetry: sharedSystemTelemetry
    }

    // Read-only fan tachometer alerts gated by reported hwmon minimums.
    CpuPlusFanHealthNotificationProducer {
        telemetry: sharedSystemTelemetry
    }

    // Informational SYSTEM report from the same existing sample stream.
    CpuPlusSystemNotificationProducer {
        id:systemDailyReportSource
        telemetry: sharedSystemTelemetry
    }

    // Sustained RAM/root-filesystem pressure from the SAME existing samples.
    ResourcePressureNotificationProducer {
        id: resourcePressureNotice
        telemetry: sharedSystemTelemetry
    }

    // Monitor health uses actual completed CPU++ observations, not optimistic
    // errorText clearing at the start of a refresh.
    CpuPlusTelemetryHealthNotificationProducer {
        id: telemetryHealthNotice
        telemetry: sharedSystemTelemetry
    }

    // Fixed app-support evidence observer. The ephemeral review receipt
    // flows only to the existing protected Kill action owner, not history.
    AppSupportHealthNotificationProducer { id: appSupportNotice }
    Binding {
        target: KillBackend.KillStore
        property: "appSupportObservation"
        value: appSupportNotice.latestObservation
    }

    // Notifications storage outcomes observe its existing FileView statuses;
    // there is no second persistence backend.
    NotificationsPersistenceHealthProducer {
        id: notificationsHealthNotice
    }

    // Read-only Silverblue/Git update offers. Actions are gated by an
    // explicit reviewer terminal; never authorize a background OS update.
    SoftwareUpdateOfferNotificationProducer {
        id: softwareUpdateOffers
    }

    FanControl {
        id: sharedFanControl

        onRefreshRequested: sharedSystemTelemetry.refresh()

        onErrorRaised: function(message) {
            sharedSystemTelemetry.errorText = String(message || "");
        }
    }

    // ===== BAR DECORATION =======================================

    Rectangle {
        anchors.centerIn: parent

        width: parent.width
        height: 50

        opacity: 0.1

        color: "transparent"
    }

    Rectangle {
        id: cyanLine

        anchors.centerIn: parent

        width: parent.width
        height: 2

        color: Colors.cyan
    }

    DropShadow {
        anchors.fill: cyanLine

        source: cyanLine

        horizontalOffset: 0
        verticalOffset: 0

        radius: 18
        samples: 37

        color: "transparent"
    }

    Rectangle {
        anchors.centerIn: parent

        width: 4
        height: 20

        opacity: 0.7

        color: Colors.cyan
    }

    // ===== LEFT MODULES =========================================

    Row {
        id: leftModules

        anchors {
            top: parent.top
            left: parent.left
        }

        anchors.topMargin: 8
        anchors.leftMargin: 5

        // Match the established right-module spacing. The App Control →
        // Workspaces gap alone keeps its original 25px separation.
        spacing: 8

        // App Launcher

        Item {
            id: appLauncherHost
            width: appLauncherButton.implicitWidth
            height: appLauncherButton.implicitHeight

            Applauncher {
                id: appLauncherButton
                wireRevealEnabled: !appLauncherButton.menuOpen
                onWireRevealRequested: shellRoot.revealLauncherWires("app")

                anchors.fill: parent

                appControlWindow: appControlHost
            }

            AppControlColdHost {
                id: appControlHost
                Component.onCompleted: startupCoordinator.record("appcontrol-host")
                sourceUrl: Qt.resolvedUrl("widgets/AppControlShellMount.qml")
                shellBindings: appControlMountBindings
            }

            AppControlPanel {
                id: appControlPreview
                readonly property var savedAppGeometry:screen?widgetGeometryStore.recordForOutput("appcontrol",screen.name):null
                readonly property int savedAppTick:[0,33,67,100][["standard","large","wider","max"].indexOf(savedAppGeometry?.level)]??0
                chassisSizeTick: appControlHost.window?.placementOwner?.ready ? appControlHost.window.chassisSizeTick : savedAppTick
                chassisPlacement:appControlHost.window?.placementOwner?.ready ? appControlHost.window.placementOwner : previewPlacement(savedAppGeometry?.position)
                readonly property bool waitingForFrame: appControlHost.menuOpen
                    && !!appControlHost.window && !appControlHost.window.firstContentFrame
                visible: appControlHost.showPlaceholder || waitingForFrame
                screen: appControlMountBindings.output
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
                WindowPanelFrame {
                    anchors.fill: parent
                    anchors.margins: appControlPreview.chassisInset
                    fillColor: Colors.black
                    borderColor: Colors.orange
                    glowColor: Colors.orange
                    GohuText {
                        anchors { top: parent.top; left: parent.left; margins: 9 }
                        text: "APP CONTROL"
                        color: Colors.cyan
                    }
                    GohuText {
                        anchors.centerIn: parent
                        visible:appControlHost.failed
                        text:"COULD NOT OPEN APP CONTROL"
                        color:Colors.red
                    }
                    Loader {
                        // Actual installed app results and search are useful before
                        // the full workbench's asynchronous mount; only cold demand.
                        active:appControlPreview.visible&&!appControlHost.failed&&appControlHost.menuOpen
                        anchors {left:parent.left;right:parent.right;top:parent.top;bottom:parent.bottom;margins:9}
                        anchors.topMargin:appControlPreview.managedHeaderHeight+12
                        sourceComponent: AppControlEarlyPage {
                            host:appControlHost
                            applications:DesktopEntries.applications.values
                            favoriteKeys:KillBackend.KillStore.favoriteStore.favoriteKeys
                            presentationForEntry:entry=>{
                                const route=NativeAppPresentation.primaryRoute(entry,false,
                                    typeof appControlMountBindings.openSystemSettings==="function",
                                    typeof appControlMountBindings.openCamera==="function",
                                    typeof appControlMountBindings.openCredenza==="function",ZoomDesktopIdentity.desktopId,
                                    typeof appControlMountBindings.openDiscord==="function");
                                return {name:NativeAppPresentation.launchDisplayName(entry,route,sharedWidgetRegistry.entries,entry.name||""),
                                    searchAlias:NativeAppPresentation.installedSearchAlias(entry.id)};
                            }
                            interactive:appControlHost.showPlaceholder&&appControlHost.queuedRoutes.length===0
                        }
                    }
                    Rectangle {
                        anchors { top: parent.top; right: parent.right; margins: 8 }
                        width: 54
                        height: 26
                        color: Colors.black
                        border.color: Colors.red
                        GohuText { anchors.centerIn: parent; text: "CLOSE"; color: Colors.red }
                        MouseArea {
                            id: appControlPlaceholderClose
                            anchors.fill: parent
                            onClicked: appControlHost.close()
                        }
                    }
                    Shortcut {
                        sequence: "Esc"
                        enabled: appControlPreview.visible
                        onActivated: appControlHost.close()
                    }
                }
            }

            QtObject {
                id: appControlMountBindings
                readonly property var output: shellRoot.screen
                readonly property var geometryStore: widgetGeometryStore
                readonly property string earlyMode: appControlHost.earlyModeIntent
                readonly property bool earlyHandoffPending:appControlHost.earlyHandoffPending
                readonly property var registry: sharedWidgetRegistry
                readonly property var telemetry: sharedSystemTelemetry
                readonly property var nameplates: sharedHardwareNameplates
                readonly property var fan: sharedFanControl
                readonly property bool relationshipActive: relationshipFocus.active
                readonly property bool relationshipSelected: relationshipFocus.owner === "appcontrol"
                readonly property bool captureActive: CpuPlusDiagnostics.appControlCaptureActive
                    || universalLifecycle.measures("appcontrol")
                function openSystemSettings() {
                    if (!cpuPlusWindow.openSettings())
                        return false;
                    shellRoot.requestControlKeyboard("cpu", "appcontrol-settings");
                    return true;
                }
                function openCamera() {
                    if (!cameraWindow.openWebcamFromNavigation())
                        return false;
                    if (trashWindow.menuOpen && trashWindow.activeMode === "cleanup")
                        trashWindow.menuOpen = false;
                    return true;
                }
                function openDiscord() {
                    if (!messagingWindow) return false;
                    messagingWindow.openDiscordFromTray();
                    return messagingWindow.menuOpen;
                }
                function openCredenza() {
                    // Same admitted owner as the exact desktop IPC openFiles
                    // route. No extra process, no altered directory or picker.
                    if (!shelfWindow || shelfWindow.soulImagePick)
                        return false;
                    shelfWindow.openOrdinaryFiles();
                    return shelfWindow.menuOpen;
                }
                function opening(stage, sequence, elapsedMs, timestampMs) {
                    CpuPlusDiagnostics.recordOpening(stage, sequence, elapsedMs, timestampMs);
                    if (universalLifecycle.measures("appcontrol"))
                        universalLifecycle.timing("appcontrol","opening",stage,CpuPlusDiagnostics.appControlMode,elapsedMs,timestampMs);
                }
                function killWork(stage, elapsedMs, timestampMs) {
                    CpuPlusDiagnostics.recordKillWork(stage, elapsedMs, timestampMs);
                    if (universalLifecycle.measures("appcontrol"))
                        universalLifecycle.timing("appcontrol","kill-work",stage,CpuPlusDiagnostics.appControlMode,elapsedMs,timestampMs);
                }
                function work(stage, elapsedMs, timestampMs) {
                    CpuPlusDiagnostics.recordWork(stage, elapsedMs, timestampMs);
                    if (universalLifecycle.measures("appcontrol"))
                        universalLifecycle.timing("appcontrol","work",stage,CpuPlusDiagnostics.appControlMode,elapsedMs,timestampMs);
                }
            }
        }

        // Reserve the former 25px App Control → Workspaces separation:
        // 8px Row gap + 9px spacer + 8px Row gap.
        Item {
            id: appControlWorkspaceGap
            width: 9
            height: 1
        }

        // Workspaces

        Workspaces {}

        // Mediaplayer

        Mediaplayer {
            id: sharedMediaDock
            Component.onCompleted: startupCoordinator.record("media")
        shelfMediaPortOwner: shelfWindow
            trashMediaPortOwner: trashWindow
            wireRevealEnabled: true
            onWireRevealRequested: shellRoot.cordsVisible = !shellRoot.cordsVisible
            weatherRadioStatus: weatherStationWindow.weatherRadioStatus
            weatherRadioTransport: weatherStationWindow.weatherRadioTransport
            onWeatherRadioOpenRequested: weatherStationWindow.openNotificationView("radio")
            deckOutput: shellRoot.preferredShellOutput
            systemMixerAvailable: !!sharedVolumeDock.mixerOutput
            onSystemMixerOpenRequested: sharedVolumeDock.openMixer()
            diagnosticTimingActive: universalLifecycle.measures("media")
            onDiagnosticFrameTiming: function(elapsedMs,timestampMs) {
                universalLifecycle.timing("media","frame","cava-apply","",elapsedMs,timestampMs);
            }
        }

        // CAMERA // Independent from Social, Media/TV, and Files. The
        // original Screenshot.qml module was empty; it now owns this dock
        // action. CameraW is a separate masked PanelWindow on the left.
        Item {
            id: cameraHost
            width: cameraDock.implicitWidth
            height: cameraDock.implicitHeight

            Screenshot {
                id: cameraDock
                anchors.fill: parent
                menuOpen: cameraWindow.menuOpen
                onToggleRequested: {
                    // Camera's dock now owns Capture/Gallery/Zoom only.
                    // If Trash is hosting Cleanup, close that host before
                    // switching to Camera's separate capture viewport.
                    if (trashWindow.menuOpen
                            && trashWindow.activeMode === "cleanup")
                        trashWindow.menuOpen = false;
                    cameraWindow.toggle();
                }
            }

            CameraW {
                id: cameraWindow
                Component.onCompleted: startupCoordinator.record("camera")
                geometryStore: widgetGeometryStore
                TesseractBackend.SpatialWidgetRegistration {
                    registry: sharedWidgetRegistry
                    owner: cameraWindow
                    widgetId: "camera"
                    displayName: "CAMERA"
                    canonicalHumanName: "Camera"
                }
                screen: shellRoot.screen
                // The full Cleanup view and focus are in Trash++, not
                // behind Camera's now three-mode window.
                hostedCleanupActive: trashWindow.menuOpen
                                     && trashWindow.activeMode === "cleanup"
                hostedCleanupSurface: trashWindow.cleanupContentView
                // Expanded Camera stays centered near its dock button;
                // fullscreen uses Finance's exact full-screen left margin.
                dockCenterX: shellRoot.margins.left + leftModules.x
                             + cameraHost.x + cameraDock.width / 2
            }
        }

        // Hospital

        Item {
            width: hospitalButton.implicitWidth
            height: hospitalButton.implicitHeight

            Hospital {
                id: hospitalButton

                anchors.fill: parent

                menuOpen: hospitalWindow.menuOpen

                onToggleRequested: {
                    const startMs = (shellRoot.syntagmaLagProbeEnabled || universalLifecycle.measures("hospital"))
                                    ? Date.now() : 0;
                    hospitalWindow.toggle();
                    shellRoot.reportSyntagmaToggleTime(
                        "hospital", startMs, hospitalWindow.menuOpen
                    );
                }
            }

            HospitalW {
                id: hospitalWindow
                Component.onCompleted: startupCoordinator.record("hospital")
                geometryStore: widgetGeometryStore
                TesseractBackend.SpatialWidgetRegistration {
                    registry: sharedWidgetRegistry
                    owner: hospitalWindow
                    widgetId: "hospital"
                    displayName: "HOSPITAL"
                }
                // Reuse the Notifications window's compositor-owned geometry.
                notificationsReference: notificationsHubWindow
                focusKeyTraceEnabled: shellRoot.focusKeyTraceEnabled

                screen: shellRoot.bottomDockOutput
                visible: shellRoot.bottomDockMayMap
                keyboardActive: relationshipFocus.active
                                ? relationshipFocus.owner === "hospital"
                                : shellRoot.controlKeyboardOwner === "hospital"
                // Even with both menus open, no indefinite Exclusive.
                // Exclusive is only the coordinator's bounded acquisition.
                keyboardLock: keyboardOwnership.boostOwner === "hospital"
                relationshipFocusModeActive: relationshipFocus.active
                relationshipFocused: relationshipFocus.owner === "hospital"

                onKeyboardOwnershipRequested:
                    shellRoot.requestControlKeyboard("hospital", "pointer")

                onGithubPullRequestRequested: function(repository, number) {
                    gitHost.withWindow(function(gitWindow) {
                        return gitWindow.openGithubPullRequest(
                            repository,
                            number
                        );
                    });
                    shellRoot.requestControlKeyboard("git", "cross-widget");
                }

                // Operator-enabled lag correlation: observe the existing
                // Hospital view signal without altering or delaying its work.
                onOperationsSurfaceChanged: {
                    if (shellRoot.syntagmaLagProbeEnabled) {
                        const now = Date.now();
                        shellRoot.syntagmaHospitalLastModeChangeMs = now;
                        console.warn("SYNTAGMA_LAG_PROBE // hospital mode-change"
                                     + " tsMs=" + now
                                     + " to=" + (operationsSurface || "surgery")
                                     + " open=" + menuOpen);
                    }
                }

                onMenuOpenChanged: {
                    if (menuOpen)
                        shellRoot.requestControlKeyboard("hospital", "open");
                    else
                        keyboardOwnership.release("hospital");
                }
            }
        }

        // Finance

        Item {
            id: financeHost
            width: financeButton.implicitWidth
            height: financeButton.implicitHeight

            Finance {
                id: financeButton
                anchors.fill: parent
                menuOpen: financeWidgetHost.menuOpen
                onToggleRequested: financeWidgetHost.toggle()
            }

            // Keep the closed Finance row known to Space without mounting FinanceW.
            TesseractBackend.SpatialWidgetRegistration {
                registry: sharedWidgetRegistry
                owner: financeWidgetHost.window
                widgetId: "finance"
                displayName: "FINANCE"
            }

            LazyWidgetHost {
                id: financeWidgetHost
                Component.onCompleted: startupCoordinator.record("finance-host")
                onWindowChanged: if (prewarmed && window) startupCoordinator.record("finance-prewarm")
                widgetId: "finance"
                asynchronousFirstOpen: true
                component: Component {
                    FinanceW {
                        id: financeWindow
                        geometryStore: widgetGeometryStore
                        screen: shellRoot.screen
                        keyboardActive: relationshipFocus.active
                                        ? relationshipFocus.owner === "finance"
                                        : shellRoot.controlKeyboardOwner === "finance"
                        keyboardLock: keyboardOwnership.boostOwner === "finance"
                        relationshipFocusModeActive: relationshipFocus.active
                        relationshipFocused: relationshipFocus.owner === "finance"

                        onKeyboardOwnershipRequested:
                            shellRoot.requestControlKeyboard("finance", "pointer")

                        onMenuOpenChanged: {
                            if (menuOpen)
                                shellRoot.requestControlKeyboard("finance", "open");
                            else
                                keyboardOwnership.release("finance");
                        }

                        // Center under Finance horizontally; align its top with
                        // Hospital/Git's top chassis line vertically.
                        dockCenterX: shellRoot.margins.left + leftModules.x
                                     + financeHost.x + financeButton.width / 2
                        chassisTopY: hospitalWindow.panelTopMargin
                                     + hospitalWindow.topGlowGutter
                    }
                }
            }
        }

        // Git

        Item {
            width: gitButton.implicitWidth
            height: gitButton.implicitHeight

            Git {
                id: gitButton

                anchors.fill: parent

                menuOpen: gitHost.menuOpen

                onToggleRequested: {
                    const startMs = (shellRoot.syntagmaLagProbeEnabled || universalLifecycle.measures("git"))
                                    ? Date.now() : 0;
                    gitHost.toggle();
                    shellRoot.reportSyntagmaToggleTime(
                        "git", startMs, gitHost.menuOpen
                    );
                }
            }

            // Keep the stationary Git chassis through incubation AND the
            // first real controls frame. Loader.active alone is not a frame.
            PanelWindow {
                id: gitColdChassis
                objectName: "gitColdChassis"
                readonly property var builtWindow: gitHost.window
                readonly property int leftEdge: 600
                readonly property int gutter: 14
                readonly property int topGutter: 9
                readonly property int bottomEdge: Math.max(1, Math.floor(
                    notificationsHubWindow.panelTopMargin
                    + notificationsHubWindow.height - notificationsHubWindow.frameInset))
                readonly property int chassisWidth: Math.min(1120,
                    Math.max(1, (screen ? screen.width : 2560) - leftEdge - gutter))
                readonly property int chassisHeight: Math.min(790,
                    Math.max(1, bottomEdge - topGutter))

                visible: shellRoot.bottomDockMayMap && gitHost.menuOpen
                    && (!builtWindow || !builtWindow.firstOpenControlsFrame)
                screen: shellRoot.bottomDockOutput
                anchors { top: true; left: true }
                margins { top: 0; left: leftEdge - gutter }
                exclusiveZone: 0
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: visible && (!builtWindow || !builtWindow.menuOpen)
                    ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
                implicitWidth: chassisWidth + gutter * 2
                implicitHeight: chassisHeight + topGutter + gutter
                color: "transparent"
                surfaceFormat.opaque: false
                // Even if the compositor keeps this surface above the real one
                // during handoff, it never grabs the real controls' input.
                mask: Region { item: coldClose }
                Rectangle {
                    x: gitColdChassis.gutter
                    y: gitColdChassis.topGutter
                    width: gitColdChassis.chassisWidth
                    height: gitColdChassis.chassisHeight
                    color: Colors.black
                    border.color: Colors.orange
                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 8
                        color: "transparent"
                        border.color: Colors.cyan
                        opacity: 0.70
                    }
                }
                GohuText {
                    x: 12
                    y: 12
                    height: 34
                    verticalAlignment: Text.AlignVCenter
                    text: "GIT // LOCAL REPOSITORY"
                    font.pixelSize: 16
                    color: Colors.magenta
                }
                GohuText {
                    anchors.centerIn: parent
                    text: "OPENING GIT…"
                    color: Colors.white
                }
                CrossCloseButton {
                    id: coldClose
                    objectName: "gitColdClose"
                    anchors { top: parent.top; right: parent.right; topMargin: 12; rightMargin: 12 }
                    width: implicitWidth
                    height: width * 16 / 17
                    washSafePerimeter: true
                    idleFillColor: "#000000"
                    hoverFillColor: "#000000"
                    pressedFillColor: "#000000"
                    pressedForegroundColor: Colors.white
                    Accessible.name: "Close Git/GitHub window"
                    onCloseRequested: gitHost.close()
                }
                Shortcut { sequence: "Esc"; enabled: gitColdChassis.visible; onActivated: gitHost.close() }
            }

            // Built on first open, never torn down (memory: PR 1).
            LazyWidgetHost {
                id: gitHost
                Component.onCompleted: startupCoordinator.record("git-host")
                onWindowChanged: if (prewarmed && window) startupCoordinator.record("git-prewarm")
                widgetId: "git"
                asynchronousFirstOpen: true
                component: Component {
                    GitW {
                        id: gitWindow
                        geometryStore: widgetGeometryStore
                        TesseractBackend.SpatialWidgetRegistration {
                            registry: sharedWidgetRegistry
                            owner: gitWindow
                            widgetId: "git"
                            displayName: "GIT"
                        }
                        focusKeyTraceEnabled: shellRoot.focusKeyTraceEnabled

                        screen: shellRoot.bottomDockOutput
                        visible: shellRoot.bottomDockMayMap
                        notificationsReference: notificationsHubWindow
                        keyboardActive: relationshipFocus.active
                                        ? relationshipFocus.owner === "git"
                                        : shellRoot.controlKeyboardOwner === "git"
                        keyboardLock: keyboardOwnership.boostOwner === "git"
                        relationshipFocusModeActive: relationshipFocus.active
                        relationshipFocused: relationshipFocus.owner === "git"

                        onKeyboardOwnershipRequested:
                            shellRoot.requestControlKeyboard("git", "pointer")

                        onMenuOpenChanged: {
                            if (menuOpen)
                                shellRoot.requestControlKeyboard("git", "open");
                            else
                                keyboardOwnership.release("git");
                        }
                    }
                }
            }
        }

        // Company Network: geographic services and expansion planning.
        // The launcher owns only the click; the widget owns its visible state.
        Item {
            id: companyNetworkHost
            width: companyNetworkButton.implicitWidth
            height: companyNetworkButton.implicitHeight

            CompanyNetwork {
                id: companyNetworkButton
                anchors.fill: parent
                menuOpen: companyNetworkWindow.menuOpen
                onToggleRequested: companyNetworkWindow.toggle()
            }

            CompanyNetworkW {
                id: companyNetworkWindow
                Component.onCompleted: startupCoordinator.record("company-network")
                geometryStore: widgetGeometryStore
                TesseractBackend.SpatialWidgetRegistration {
                    registry: sharedWidgetRegistry
                    owner: companyNetworkWindow
                    widgetId: "company"
                    displayName: "COMPANY NETWORK"
                }
                spatialRouter: sharedSpatialRouter
                screen: shellRoot.screen
                dockCenterX: shellRoot.margins.left + leftModules.x
                             + companyNetworkHost.x + companyNetworkButton.width / 2
                chassisTopY: hospitalWindow.panelTopMargin
                             + hospitalWindow.topGlowGutter
            }
        }

        // Tasks

        Item {
            id: tasksHost
            width: tasksButton.implicitWidth
            height: tasksButton.implicitHeight

            Tasks {
                id: tasksButton
                anchors.fill: parent
                menuOpen: tasksWindow.menuOpen
                onToggleRequested: tasksWindow.toggle()
            }

            TasksW {
                id: tasksWindow
                Component.onCompleted: startupCoordinator.record("tasks")
                geometryStore: widgetGeometryStore
                knowledgeReferenceOpener: function(value) { return projectorEntry.openKnowledgeReference(value); }
                TesseractBackend.SpatialWidgetRegistration {
                    registry: sharedWidgetRegistry
                    owner: tasksWindow
                    widgetId: "tasks"
                    displayName: "TO-DO"
                }
                screen: shellRoot.screen
                dockCenterX: shellRoot.margins.left + leftModules.x
                             + tasksHost.x + tasksButton.width / 2
                chassisTopY: hospitalWindow.panelTopMargin
                             + hospitalWindow.topGlowGutter

                // Navigation only. GitW owns its GitHub service and decides
                // when to READ the remote project list; TASKS never receives
                // GitHub credentials or permission to mutate remote state.
                onOpenGithubProjectsRequested: {
                    tasksWindow.menuOpen = false;
                    gitHost.withWindow(function(gitWindow) {
                        if (!gitWindow.menuOpen)
                            gitWindow.open();
                        gitWindow.showGithubPage();
                        gitWindow.showGithubProjects();
                        return true;
                    });
                    shellRoot.requestControlKeyboard("git", "cross-widget");
                }
            }
        }
        // Forest lives directly after To-do in leftModules. Row.spacing
        // supplies the standard 8px gap; Apollo Hub stays center-anchored.
        Item {
            id: forestHost
            width: forestButton.implicitWidth
            height: forestButton.implicitHeight

            Forest {
                id: forestButton
                anchors.fill: parent
                menuOpen: forestWindow.menuOpen
                onToggleRequested: forestWindow.toggle()
            }

            ForestW {
                id: forestWindow
                Component.onCompleted: startupCoordinator.record("forest")
                geometryStore: widgetGeometryStore
                TesseractBackend.SpatialWidgetRegistration {
                    registry: sharedWidgetRegistry
                    owner: forestWindow
                    widgetId: "forest"
                    displayName: "FOREST"
                }
                screen: shellRoot.screen
                // Read Git's fullscreen cap without resizing or controlling Git.
                // Null until Git is first built; Forest has its own fallback cap.
                gitFullscreenReference: gitHost.window
                dockCenterX: shellRoot.margins.left + leftModules.x
                             + forestHost.x + forestButton.width / 2
            }
        }
    }

    // ===== CENTER MODULE ========================================

    // ApolloHubW replaces the passive Calendar dock, keeping the center
    // anchor. The focus broker/coordinator are shared-owned seams; this
    // bounded pilot uses window-local keys and OnDemand only.
    Item {
        id: apolloHubHost
        width: apolloHubButton.implicitWidth
        height: apolloHubButton.implicitHeight

        // One on-demand request when the Hub shows a CPU tile.
        // SystemTelemetry.refresh() already refuses overlapping sampling.
        // No polling loop, separate collector, or mutation rights.
        function refreshCpuTileWhenVisible() {
            if (!apolloHubWindow.menuOpen)
                return;
            const tiles = apolloHubWindow.activeTiles;
            if (!Array.isArray(tiles)
                    || !tiles.some(function(tile) {
                        return tile && tile.module === "cpu";
                    }))
                return;
            sharedSystemTelemetry.refresh();
        }

        Connections {
            target: apolloHubWindow
            function onMenuOpenChanged() {
                apolloHubHost.refreshCpuTileWhenVisible();
            }
            function onActiveTilesChanged() {
                apolloHubHost.refreshCpuTileWhenVisible();
            }
        }

        anchors {
            top: parent.top
            horizontalCenter: parent.horizontalCenter
        }
        anchors.topMargin: 8

        ApolloHub {
            id: apolloHubButton
            anchors.fill: parent
            menuOpen: apolloHubWindow.menuOpen
            onToggleRequested: apolloHubWindow.toggle()
        }

        ApolloHubW {
            id: apolloHubWindow
            Component.onCompleted: startupCoordinator.record("apollo-hub")
            geometryStore: widgetGeometryStore
            // Catalog view only: the same shell-owned factory used by Mixer.
            gearAvailable: apolloSongGear.loadedDesktopGear && !apolloSongGear.layoutRosterBusy
            gearSpawnRequest: type => {
                if (!apolloSongGear.spawn(type,apolloHubWindow.screen,null)) return false;
                shellRoot.cordsVisible = true;
                return true;
            }
            knowledgeReferenceOpener: function(value) { return projectorEntry.openKnowledgeReference(value); }
            TesseractBackend.SpatialWidgetRegistration {
                registry: sharedWidgetRegistry
                owner: apolloHubWindow
                widgetId: "hub"
                displayName: "APOLLO HUB"
            }
            screen: shellRoot.screen
            notificationsReference: notificationsHubWindow
            liveBridge: apolloHubLive
            // Same monotonic TimeW stopwatch used by the standalone menu.
            // Hub neither creates a second stopwatch nor changes TimeW modes.
            countdownSnapshot: timewWindow
                               ? timewWindow.hubCountdownSnapshot : null
            onCountdownActionRequested: function(id, action, name,
                                                 hours, minutes, seconds) {
                if (timewWindow)
                    timewWindow.hubCountdownRequest(
                        id, action, name, hours, minutes, seconds);
            }
            stopwatchSnapshot: timewWindow
                               ? timewWindow.hubStopwatchSnapshot : null
            onStopwatchActionRequested: function(action) {
                if (timewWindow)
                    timewWindow.hubStopwatchAction(action);
            }
            onStopwatchSampleRequested: {
                if (timewWindow)
                    timewWindow.hubRefreshStopwatch();
            }
            // MASTER OUTPUT ONLY, not Hi-Fi playback or Team 6 app streams.
            // This is the existing dock with its one PwObjectTracker.
            audioSnapshot: sharedVolumeDock.hubOutputSnapshot
            audioStreamGate: hubAudioStreams
            onAudioVolumeRequested: function(percent) {
                sharedVolumeDock.requestHubVolumePercent(percent);
            }
            onAudioMuteRequested: function(muted) {
                sharedVolumeDock.requestHubMute(muted);
            }
            // AppControl navigation remains a widget concern. Process state
            // and explicit typed actions come from the single KILL service.
            // "AppControl can be opened": the host always exists.
            appControlAvailable: appControlHost !== null
            processActionGate: KillBackend.KillStore.collectionEnabled
                               ? KillBackend.KillStore.actionGate : null
            // Clone only bounded display fields, no argv, user, command or
            // mutation handles and no new ProcessTelemetry instance.
            // Gated on the Hub being open: a closed Hub clones nothing.
            processSnapshot: KillBackend.KillStore.collectionEnabled
                             && apolloHubWindow.menuOpen
                             ? HubProcessesPolicy.snapshot(
                                   KillBackend.KillStore.rows,
                                   KillBackend.KillStore.telemetry.snapshotLoading,
                                   KillBackend.KillStore.telemetry.snapshotError)
                             : null
            socialActionsAvailable: messagingWindow !== null
            socialSnapshot: messagingWindow
                            ? ({ menuOpen: messagingWindow.menuOpen,
                                 activeAppIndex: messagingWindow.activeAppIndex })
                            : null
            onOpenAppControlRequested: {
                appControlHost.menuOpen = true;
            }
            onOpenSocialRequested: {
                if (messagingWindow)
                    messagingWindow.menuOpen = true;
            }
            onSocialPlatformRequested: function(index) {
                if (!messagingWindow || !Number.isInteger(index)
                        || index < 0 || index > 3)
                    return;
                messagingWindow.menuOpen = true;
                // Only MessagingW owns Discord/X window and focus behavior.
                messagingWindow.activateApp(index, false);
            }
            // The Hub is not yet enrolled in Koinoikos's cross-window
            // registry; it cannot take keyboard input during that mode.
            keyboardActive: !relationshipFocus.active
            relationshipFocusModeActive: relationshipFocus.active
            relationshipFocused: false
        }
    }

    // ===== RIGHT MODULES ========================================

    Row {
        id: rightModules

        anchors {
            top: parent.top
            right: parent.right
        }

        anchors.topMargin: 8
        anchors.rightMargin: 5

        spacing: 8

        // Network

        Item {
            width: sharedNetworkDock.implicitWidth
            height: sharedNetworkDock.implicitHeight
            Network {
                id: sharedNetworkDock
                anchors.fill: parent
                networkWindow:sharedNetworkWindow
            }
            NetworkW {
                id: sharedNetworkWindow
                Component.onCompleted: startupCoordinator.record("network")
                geometryStore:widgetGeometryStore
                TesseractBackend.SpatialWidgetRegistration {registry:sharedWidgetRegistry;owner:sharedNetworkWindow;widgetId:"network";displayName:"NETWORK"}
                screen:shellRoot.screen
                networkSource:sharedNetworkDock
                use24Hour:clockDock.is24Hour
                launcherOutput:shellRoot.screen
                launcherFace:shellRoot.widgetLauncherFace(sharedNetworkDock,shellRoot,false)
                dockTopReservation:shellRoot.topDockReservation
            }
        }

        // CPU

        Item {
            width: cpuButton.implicitWidth
            height: cpuButton.implicitHeight

            Cpu {
                id: cpuButton
                anchors.fill: parent

                cpuPlusWindow: cpuPlusWindow
                systemTelemetry: sharedSystemTelemetry
                fanControl: sharedFanControl
            }

            CpuPlusW {
                id: cpuPlusWindow
                Component.onCompleted: startupCoordinator.record("cpuplus")
                geometryStore: widgetGeometryStore
                launcherOutput:shellRoot.screen
                launcherFace:shellRoot.widgetLauncherFace(cpuButton,shellRoot,false)
                dockTopReservation:shellRoot.topDockReservation
                dockClockAngles: clockDock.analogAngles
                shellDisplaySettings: shellDisplayPreferences
                swayDisplayControl: swayDisplaySettings
                tabletPadOwner: sharedTabletPadOwner
                TesseractBackend.SpatialWidgetRegistration {
                    registry: sharedWidgetRegistry
                    owner: cpuPlusWindow
                    widgetId: "cpu"
                    displayName: cpuPlusWindow.displayName
                    canonicalHumanName: "Apollo Console"
                }

                screen: shellRoot.screen
                notificationsReference: notificationsHubWindow

                // CPU++ borrows AppControl's display/action helpers.
                // The pending mount publishes them here when ready.
                appControlWindow: appControlHost.window
                systemTelemetry: sharedSystemTelemetry
                forestCapacityReport: forestWindow.passiveCapacityReport
                hardwareNameplates: sharedHardwareNameplates
                fanControl: sharedFanControl
                // The existing Network dock does the probing. CPU++ only
                // consumes a bounded read-only reachability summary.
                internetHealthObservation: sharedNetworkDock.internetHealthSnapshot
                // U5a/U5c: connect only copied, read-only Weather owner
                // snapshots. No Weather/Radio writer or player QObject passes.
                weatherHomeFavoritesSource:
                    weatherStationWindow.homeFavoritesReadOnlySnapshot
                radioFavoritesSource:
                    weatherStationWindow.radioFavoritesReadOnlySnapshot
                // U5d: read Hospital Reception's sanitized, already-saved
                // pinned identities. Never pass the Reception service QObject.
                hospitalPinnedFavoritesSource:
                    hospitalWindow.receptionPinnedReadOnlySnapshot
                relationshipFocusModeActive: relationshipFocus.active
                relationshipFocused: relationshipFocus.owner === "cpu"
                // Read-only Social adapter state: never credentials, login
                // tokens, account nicknames or a durable permission grant.
                telegramConnectionObservation: messagingWindow
                    ? messagingWindow.telegramConnectionObservation : null
                onFavoriteOwnerNavigationRequested: function(owner,view) {
                    // Only after the destination opens does CPU++ withdraw.
                    // Invalid plans keep the user's current Favorites view.
                    if (owner === "appcontrol") {
                        if (view === "KILL")
                            shellRoot.openApolloFavoriteOwner(owner,view);
                        else
                            shellRoot.openApolloFavoriteOwner(owner,view, function() {
                                cpuPlusWindow.close();
                            });
                    } else if (shellRoot.openApolloFavoriteOwner(owner,view)) {
                        cpuPlusWindow.close();
                    }
                }
                onFavoriteExactNavigationRequested: function(owner,route) {
                    // A failed/stale owner request leaves CPU++ open.
                    if(shellRoot.openApolloFavoriteItem(owner,route))
                        cpuPlusWindow.close();
                }
                onFavoriteClockItemRequested: function(kind,id) {
                    // Exact item is checked by Clock's own confirmed stores.
                    // Refusal keeps CPU++ open and its selection unchanged.
                    if(shellRoot.openApolloFavoriteClockItem(kind,id))
                        cpuPlusWindow.close();
                }
                onFavoriteAppSelectionRequested: function(desktopId) {
                    // Only the AppControl owner can select its installed app;
                    // denied/stale favorites keep CPU++ open.
                    shellRoot.openApolloSavedApp(desktopId, function() {
                        cpuPlusWindow.close();
                    });
                }
                onFavoriteSystemSelectionRequested: function(metric) {
                    // No sensor/device path or control action crosses shell.
                    shellRoot.openApolloSavedSystemMetric(metric, function() {
                        cpuPlusWindow.close();
                    });
                }
                onFavoriteSystemWatchSelectionRequested: function(token) {
                    shellRoot.openApolloSavedSystemWatch(token, function() {
                        cpuPlusWindow.close();
                    });
                }
                onFavoriteThermalSelectionRequested: function(token) {
                    // Refusal leaves CPU++ on the selected favorite.
                    shellRoot.openApolloSavedThermal(token, function() {
                        cpuPlusWindow.close();
                    });
                }
                onTelegramAccessRequested: {
                    // Social exclusively owns the native Telegram session,
                    // auth workflow and private/shared identity scope.
                    if (messagingWindow
                            && messagingWindow.openTelegramFromConnections())
                        cpuPlusWindow.close();
                }
                onTelegramRecheckRequested: {
                    // The Social owner revalidates adapter and identity state.
                    // No duplicate health client is ever started by CPU++.
                    if (messagingWindow)
                        messagingWindow.recheckTelegramFromConnections();
                }
            }
        }

        // Weather

        Item {
            id: weatherDockHost
            width: weatherButton.implicitWidth
            height: weatherButton.implicitHeight

            Weather {
                id: weatherButton
                wireRevealEnabled: !weatherButton.menuOpen
                onWireRevealRequested: shellRoot.revealLauncherWires("weather")

                anchors.fill: parent

                weatherStationWindow: weatherStationWindow
                weatherService: weatherService
            }

            WeatherStationW {
                id: weatherStationWindow
                Component.onCompleted: startupCoordinator.record("weather")
                geometryStore: widgetGeometryStore
                launcherOutput:shellRoot.screen
                launcherFace:shellRoot.widgetLauncherFace(weatherButton,shellRoot,false)
                TesseractBackend.SpatialWidgetRegistration {
                    registry: sharedWidgetRegistry
                    owner: weatherStationWindow
                    widgetId: "weather"
                    displayName: "WEATHER STATION"
                }

                screen: shellRoot.bottomDockOutput
                visible: shellRoot.bottomDockMayMap

                weatherService: weatherService
                spaceService: spaceService
                nwsAlertSource: nwsOfficialAlerts
                persistentCacheStore: weatherPersistentCache
                liveHistoryStore: weatherLiveHistory
                eventArchiveStore: weatherEventArchive
                dossierArchiveStore: weatherDossierArchive
                relationshipFocusModeActive: relationshipFocus.active
                relationshipFocused: relationshipFocus.owner === "weather"
            }
        }

        // Volume

        Volumebar {
            id: sharedVolumeDock
            Component.onCompleted: startupCoordinator.record("volume")
            wireRevealEnabled: true
            onWireRevealRequested: shellRoot.cordsVisible = !shellRoot.cordsVisible
            mixerOutput: shellRoot.preferredShellOutput
            mixerLauncherOutput:shellRoot.screen
            mixerLauncherFace:shellRoot.widgetLauncherFace(sharedVolumeDock,shellRoot,false)
            mixerDockTopReservation:shellRoot.topDockReservation
            mixerNotificationsReference: notificationsHubWindow
            mixerGeometryStore: widgetGeometryStore
        }

        // Messaging

        Item {
            width: sessionsButton.implicitWidth
            height: sessionsButton.implicitHeight

            Sessions {
                id: sessionsButton

                anchors.fill: parent

                messagingWindow: messagingWindow
            }

            MessagingW {
                id: messagingWindow
                screen: shellRoot.bottomDockOutput
                visible: shellRoot.bottomDockMayMap
                Component.onCompleted: startupCoordinator.record("social")
                TesseractBackend.SpatialWidgetRegistration {
                    registry: sharedWidgetRegistry
                    owner: messagingWindow
                    widgetId: "social"
                    displayName: "SOCIAL"
                    canonicalHumanName: "Social"
                    geometryMode: "social"
                }
                notificationsReference: notificationsHubWindow

                anchors {
                    top: true
                    bottom: false
                    left: false
                    right: true
                }

                margins {
                    top: 0
                    left: 100
                    right: 13
                }
            }
        }

        // Clock and TimeW. This mirrors CPU++/Weather's owner-window
        // composition while preserving the Clock module's existing size and
        // right-click 12/24-hour behavior. TimeW stays outside Koinoikos's
        // keyboard roster until it has an explicit focus-adapter assignment.
        // Do not use anchors.fill on Clock here: its width is self-sized.
        Item {
            width: clockDock.width
            height: clockDock.height

            Clock {
                id: clockDock
                timeWindow: timewWindow
            }

            TimeW {
                id: timewWindow
                Component.onCompleted: startupCoordinator.record("time")
                geometryStore: widgetGeometryStore
                launcherOutput:shellRoot.screen
                launcherFace:shellRoot.widgetLauncherFace(clockDock,shellRoot,false)
                TesseractBackend.SpatialWidgetRegistration {
                    registry: sharedWidgetRegistry
                    owner: timewWindow
                    widgetId: "time"
                    displayName: "TIME MACHINE"
                }
                // Bind the Settings format buttons to the already-mounted
                // dock Clock rather than duplicating the format preference.
                dockClock: clockDock
                usbCPatchTopReservation: systemMonitorLead.topReservationFor(timewWindow)
                screen: shellRoot.bottomDockOutput
                visible: shellRoot.bottomDockMayMap
                keyboardActive: !relationshipFocus.active
                relationshipFocusModeActive: relationshipFocus.active
            }
        }

        // Notifications

        Item {
            width: notificationsHubButton.implicitWidth
            height: notificationsHubButton.implicitHeight

            NotificationsHub {
                id: notificationsHubButton

                anchors.fill: parent

                menuOpen: notificationsHubWindow.menuOpen

                onToggleRequested: {
                    notificationsHubWindow.toggle();
                }
            }

            // Incoming notification popup

            Notifications {
                weatherUse24Hour:clockDock.is24Hour
                screen: shellRoot.bottomDockOutput
                visible: shellRoot.bottomDockMayMap && NotificationsService.activeNotifications.count > 0
            }

            // Notification history / control hub

            NotificationsHubW {
                id: notificationsHubWindow
                Component.onCompleted: startupCoordinator.record("notifications")
                geometryStore: widgetGeometryStore
                TesseractBackend.SpatialWidgetRegistration {
                    registry: sharedWidgetRegistry
                    owner: notificationsHubWindow
                    widgetId: "notifications"
                    displayName: "NOTIFICATIONS"
                }
                updatesController: softwareUpdateOffers
                weatherUse24Hour:clockDock.is24Hour
                weatherReportOwner: weatherDailyReportSource
                solarReportOwner: solarDailyReportSource
                systemReportOwner: systemDailyReportSource
                githubFeedOwner: githubNotificationFeed

                screen: shellRoot.bottomDockOutput
                visible: shellRoot.bottomDockMayMap
                keyboardActive: relationshipFocus.active
                                ? relationshipFocus.owner === "notifications"
                                : shellRoot.controlKeyboardOwner === "notifications"
                keyboardLock: keyboardOwnership.boostOwner === "notifications"
                relationshipFocusModeActive: relationshipFocus.active
                relationshipFocused: relationshipFocus.owner === "notifications"

                onKeyboardOwnershipRequested:
                    shellRoot.requestControlKeyboard("notifications", "pointer")

                onMenuOpenChanged: {
                    if (menuOpen)
                        shellRoot.requestControlKeyboard("notifications", "open");
                    else
                        keyboardOwnership.release("notifications");
                }
            }
        }
    }

    ApolloSongLooseModeAdapter {
        workOnOutput: output => apolloSongGear.workOn(output)
    }
    ApolloSongGearWorkspace {
        id: apolloSongGear
        deck: sharedMediaDock.systemMonitorDeck
        hostUsbStorageOutput: shellRoot.bottomDockOutput
        attachedRestoreSafe: Pipewire.ready && !!Pipewire.nodes?.values
            && !Pipewire.nodes.values.some(node => node?.isStream === true)
            && !deck?.deckOutLeaseOwner?.socket && !deck?.empressCableKeepsSelection
    }
    Binding {
        target: sharedMediaDock.systemMonitorDeck
        property: "desktopGearWorkspace"
        when: !!target
        value: apolloSongGear
    }
    Binding {
        target: sharedMediaDock.systemMonitorDeck
        property: "desktopMixerOwner"
        when: !!target
        value: sharedVolumeDock.mixerWindow
    }
    ApolloSongCordLayouts {
        id: apolloSongLayouts
        gearWorkspace: apolloSongGear
        restoreMyDefaultAtStartup: true
        startupAfterRails: true
    }
    Binding {
        target: sharedVolumeDock.mixerWindow
        property: "cordLayouts"
        when: !!target
        value: apolloSongLayouts
    }
    Connections {
        target: sharedVolumeDock.mixerWindow
        function onGearRequested(gearType, landing) {
            const mixer = sharedVolumeDock.mixerWindow;
            const top = systemMonitorLead.topReservationFor(mixer);
            apolloSongGear.spawn(gearType, mixer.screen,
                Qt.rect(landing.x, landing.y + top, landing.width, landing.height));
        }
        function onSaveCardRequested(landing) {
            const mixer=sharedVolumeDock.mixerWindow;
            const top=systemMonitorLead.topReservationFor(mixer);
            apolloSongGear.summonSaveCard(mixer.screen,
                Qt.rect(landing.x,landing.y+top,landing.width,landing.height));
        }
    }

    // A locator pulse only: no change to panel visibility, reservations,
    // routes or transport. Repeat clicks extend the same short pulse.
    // Session paint mode only. Both launchers toggle the same value.
    property bool cordsVisible: false
    Binding {
        target: sharedMediaDock.systemMonitorDeck
        property: "cordsVisible"
        when: !!target
        value: shellRoot.cordsVisible
    }
    Connections {
        target: sharedMediaDock
        function onDeckOpenChanged() {
            if (sharedMediaDock.deckOpen) shellRoot.cordsVisible = true;
        }
    }
    Connections {
        target: sharedVolumeDock
        function onOpenChanged() {
            if (sharedVolumeDock.open) shellRoot.cordsVisible = true;
        }
    }
    Binding {
        target: sharedMediaDock.systemMonitorDeck
        property: "closedCordLauncherFace"
        value: systemMonitorLead.dockScreen === target?.screen
            ? systemMonitorLead.deckLauncherFace : Qt.rect(0,0,0,0)
        when: !!target
    }
    property string launcherWireOwner: ""
    function revealLauncherWires(owner) {
        launcherWireOwner = owner;
        launcherWireTimer.restart();
    }
    Timer {
        id: launcherWireTimer
        interval: 1400
        onTriggered: shellRoot.launcherWireOwner = ""
    }

    MediaDeckSystemMonitorLead {
        id: systemMonitorLead
        launcherRevealRequested: false
        deckWindow: sharedMediaDock.systemMonitorDeck
        mixerWindow: sharedVolumeDock.mixerWindow
        dockScreen: shellRoot.backingWindowVisible ? shellRoot.screen : null
        dockTopReservation: shellRoot.topDockReservation
        deckLauncherFace: sharedMediaDock.visible
            ? Qt.rect(shellRoot.margins.left + leftModules.x + sharedMediaDock.x,
                shellRoot.margins.top + leftModules.y + sharedMediaDock.y,
                sharedMediaDock.width, sharedMediaDock.height) : Qt.rect(0, 0, 0, 0)
        mixerLauncherFace: sharedVolumeDock.visible
            ? Qt.rect(shellRoot.margins.left + rightModules.x + sharedVolumeDock.x,
                shellRoot.margins.top + rightModules.y + sharedVolumeDock.y,
                sharedVolumeDock.width, sharedVolumeDock.height) : Qt.rect(0, 0, 0, 0)
    }

    Binding {
        target: systemMonitorLead.deckWindow
        property: "desktopTopReservation"
        when: !!systemMonitorLead.deckWindow && ("desktopTopReservation" in systemMonitorLead.deckWindow)
        value: systemMonitorLead.topReservationFor(systemMonitorLead.deckWindow)
    }

    MediaDeckSystemMonitorLead {
        id: weatherRadioLead
        launcherRevealRequested: shellRoot.launcherWireOwner === "weather"
        weatherLink: true
        deckLauncherFace: systemMonitorLead.deckLauncherFace
        deckWindow: sharedMediaDock.systemMonitorDeck
        mixerWindow: weatherStationWindow
        dockScreen: systemMonitorLead.dockScreen
        dockTopReservation: systemMonitorLead.dockTopReservation
        mixerLauncherFace: weatherButton.visible
            ? Qt.rect(shellRoot.margins.left + rightModules.x + weatherDockHost.x + weatherButton.x,
                shellRoot.margins.top + rightModules.y + weatherDockHost.y + weatherButton.y,
                weatherButton.width, weatherButton.height) : Qt.rect(0, 0, 0, 0)
    }

    Binding {
        target: appControlHost.window
        property: "usbCPatchTopReservation"
        when: !!target
        value: systemMonitorLead.topReservationFor(appControlHost.window)
    }
    Binding {
        target: cameraWindow
        property: "usbCPatchTopReservation"
        value: systemMonitorLead.topReservationFor(cameraWindow)
    }

    MediaDeckAppEmpressLead {
        launcherRevealRequested: shellRoot.launcherWireOwner === "app"
        deckWindow: sharedMediaDock.systemMonitorDeck
        appWindow: appControlHost.window
        deckLauncherFace: systemMonitorLead.deckLauncherFace
        appLauncherFace: appLauncherButton.visible
            ? Qt.rect(shellRoot.margins.left + leftModules.x + appLauncherHost.x + appLauncherButton.x,
                shellRoot.margins.top + leftModules.y + appLauncherHost.y + appLauncherButton.y,
                appLauncherButton.width, appLauncherButton.height) : Qt.rect(0,0,0,0)
        dockScreen: systemMonitorLead.dockScreen
        dockTopReservation: systemMonitorLead.dockTopReservation
    }

    function widgetLauncherFace(item, panel, bottomAnchored) {
        if (!item?.visible || !panel?.visible || !panel.screen || !panel.contentItem)
            return Qt.rect(0, 0, 0, 0);
        // mapToItem does not track movements of ancestor Row/Item objects
        // for QML bindings. Read each layout offset from the real button to
        // its own panel so reordered or compressed rows invalidate the face.
        let x = 0, y = 0, owner = item;
        while (owner && owner !== panel.contentItem) {
            x += owner.x;
            y += owner.y;
            owner = owner.parent;
        }
        if (owner !== panel.contentItem) return Qt.rect(0, 0, 0, 0);
        const offset = bottomAnchored ? panel.screen.height - panel.height - panel.margins.bottom
            : panel.margins.top;
        return Qt.rect(panel.margins.left + x, offset + y, item.width, item.height);
    }

    MediaDeckWidgetPatchBay {
        id: socialAudioPatch
        foregroundMenu: notificationsHubWindow
        widgetId: "social"
        bottomLeftOutput: true
        usbCEnabled: true
        launcherScreen: shellRoot.screen
        launcherFace: shellRoot.widgetLauncherFace(sessionsButton, shellRoot, false)
        sourceScreen: messagingWindow.audioPatchScreen ?? messagingWindow.screen
        hostVisible: messagingWindow.menuOpen
        face: messagingWindow.audioPatchFace
        deckWindow: sharedMediaDock.systemMonitorDeck
    }
    MediaDeckWidgetPatchBay {
        id: forestAudioPatch
        foregroundMenu: notificationsHubWindow
        widgetId: "forest"
        usbCEnabled: true
        launcherScreen: shellRoot.screen
        launcherFace: shellRoot.widgetLauncherFace(forestButton, shellRoot, false)
        sourceScreen: forestWindow.screen
        hostVisible: forestWindow.menuOpen
        face: forestWindow.audioPatchFace
        topReservation: systemMonitorLead.topReservationFor(forestWindow)
        deckWindow: sharedMediaDock.systemMonitorDeck
    }
    MediaDeckWidgetPatchBay {
        id: hospitalAudioPatch
        foregroundMenu: notificationsHubWindow
        widgetId: "hospital"
        launcherScreen: shellRoot.screen
        launcherFace: shellRoot.widgetLauncherFace(hospitalButton, shellRoot, false)
        sourceScreen: hospitalWindow.screen
        hostVisible: hospitalWindow.menuOpen
        face: hospitalWindow.audioPatchFace
        topReservation: systemMonitorLead.topReservationFor(hospitalWindow)
        deckWindow: sharedMediaDock.systemMonitorDeck
    }
    MediaDeckWidgetPatchBay {
        id: cherryAudioPatch
        foregroundMenu: notificationsHubWindow
        widgetId: "cherry"
        usbCEnabled: true
        launcherScreen: bottomCenterTrayWindow.screen
        launcherFace: shellRoot.widgetLauncherFace(hyperVoiceReader.dockButtonItem, bottomCenterTrayWindow, true)
        sourceScreen: hyperVoiceReader.audioPatchWindow.screen
        hostVisible: hyperVoiceReader.menuOpen
        face: hyperVoiceReader.audioPatchFace
        deckWindow: sharedMediaDock.systemMonitorDeck
    }
    MediaDeckWidgetPatchBay {
        id: apolloAudioPatch
        foregroundMenu: notificationsHubWindow
        widgetId: "apollo-mixer"
        launcherScreen: systemMonitorLead.dockScreen
        launcherFace: systemMonitorLead.mixerLauncherFace
        speakerOutput: true
        usbCEnabled: true
        usbCSideMount: true
        sourceScreen: sharedVolumeDock.mixerWindow?.screen
        hostVisible: sharedVolumeDock.mixerWindow?.menuOpen === true
        face: sharedVolumeDock.mixerWindow?.audioPatchFace ?? Qt.rect(0, 0, 0, 0)
        topReservation: systemMonitorLead.topReservationFor(sharedVolumeDock.mixerWindow)
        deckWindow: sharedMediaDock.systemMonitorDeck
    }
    MediaDeckWidgetPatchBay {
        id: cpuPlusAudioPatch
        foregroundMenu: notificationsHubWindow
        widgetId: "cpu-plus"
        usbCEnabled: true
        separateSpeaker: true
        launcherScreen: shellRoot.screen
        launcherFace: shellRoot.widgetLauncherFace(cpuButton, shellRoot, false)
        sourceScreen: cpuPlusWindow.screen
        hostVisible: cpuPlusWindow.menuOpen
        face: cpuPlusWindow.audioPatchFace
        topReservation: systemMonitorLead.topReservationFor(cpuPlusWindow)
        deckWindow: sharedMediaDock.systemMonitorDeck
    }
    // Keep one owner collection for both connector standards. A generic bay
    // with enabled USB hardware publishes it automatically, whether or not
    // that widget comes with a factory cord.
    readonly property var widgetAudioPatchBays: [socialAudioPatch, cherryAudioPatch,
        forestAudioPatch, hospitalAudioPatch, apolloAudioPatch, cpuPlusAudioPatch]
    Binding {
        target: sharedMediaDock.systemMonitorDeck
        property: "widgetPatchSockets"
        when: !!target
        value: shellRoot.widgetAudioPatchBays.reduce((rows, bay) => rows.concat(bay.socketRows), [])
    }

    Binding {
        target: weatherStationWindow
        property: "usbCPatchTopReservation"
        value: systemMonitorLead.topReservationFor(weatherStationWindow)
    }
    Scope {
        id: externalUsbCLeads
        readonly property var deck: sharedMediaDock.systemMonitorDeck
        function modulePort(port, launcherScreen, face) {
            if (!port) return null;
            const output = port.screen ?? launcherScreen;
            const same = output && launcherScreen && (output === launcherScreen
                || (!!output.name && output.name === launcherScreen.name));
            return Object.assign({}, port, {screen: output, launcherFace: same ? face : null});
        }
        function supportsScreen(port) {
            return !!port?.screen && !!deck?.screen && (port.screen === deck.screen
                || (!!port.screen.name && port.screen.name === deck.screen.name));
        }
        // The lazy App Control window does not publish its socket until first
        // mount. This row gives only its own launcher a closed visual mouth.
        readonly property var unopenedAppPort: {
            const output = appControlMountBindings.output ?? shellRoot.screen;
            return {id:"app-control:usb-c", connector:"usb-c", screen:output,
                point:Qt.point(-1,-1), visible:false, outward:Qt.point(0,-1)};
        }
        // Dedicated mounts export the same descriptor as generic bays. This
        // is the socket roster, not the factory-cord roster below.
        readonly property var nativePorts: [
            modulePort(timewWindow.usbCPatchPort, shellRoot.screen,
                shellRoot.widgetLauncherFace(clockDock, shellRoot, false)),
            modulePort(cameraWindow.usbCPatchPort, shellRoot.screen,
                shellRoot.widgetLauncherFace(cameraDock, shellRoot, false)),
            modulePort(shelfWindow.usbCPatchPort, bottomCenterTrayWindow.screen,
                shellRoot.widgetLauncherFace(shelfDock, bottomCenterTrayWindow, true)),
            modulePort(appControlHost.window?.usbCPatchPort?.screen
                    ? appControlHost.window.usbCPatchPort : unopenedAppPort, shellRoot.screen,
                shellRoot.widgetLauncherFace(appLauncherButton, shellRoot, false)),
            modulePort(weatherStationWindow.usbCPatchPort, shellRoot.screen,
                shellRoot.widgetLauncherFace(weatherButton, shellRoot, false)),
            modulePort(tasksWindow.usbCPatchPort, shellRoot.screen,
                shellRoot.widgetLauncherFace(tasksButton, shellRoot, false)),
            modulePort(trashWindow.usbCPatchPort, bottomCenterTrayWindow.screen,
                shellRoot.widgetLauncherFace(trashWindow.dockButtonItem, bottomCenterTrayWindow, true))
        ]
        readonly property var ports: nativePorts.concat(
            shellRoot.widgetAudioPatchBays.map(bay => bay.usbCPatchPort)).filter(p => !!p)
        Binding {
            target: externalUsbCLeads.deck
            property: "externalUsbCPorts"
            when: !!target
            value: externalUsbCLeads.ports
        }
        Binding {
            target: externalUsbCLeads.deck
            property: "externalEthernetPorts"
            when: !!target
            value: [externalUsbCLeads.modulePort(cpuPlusWindow.ethernetPatchPort,shellRoot.screen,
                shellRoot.widgetLauncherFace(cpuButton,shellRoot,false))].filter(port=>!!port)
        }
        function rcaOwner(window, launcher) {
            return (window?.rcaPatchPorts ?? []).map(port =>
                modulePort(port,shellRoot.screen,shellRoot.widgetLauncherFace(launcher,shellRoot,false)));
        }
        Binding {
            target: cpuPlusWindow
            property: "rcaTopReservation"
            value: systemMonitorLead.topReservationFor(cpuPlusWindow)
        }
        readonly property var rcaPorts: rcaOwner(cameraWindow,cameraDock)
            .concat(rcaOwner(cpuPlusWindow,cpuButton),rcaOwner(weatherStationWindow,weatherButton),
                rcaOwner(appControlHost.window,appLauncherButton))
        Binding {
            target: externalUsbCLeads.deck
            property: "externalRcaPorts"
            when: !!target
            value: externalUsbCLeads.rcaPorts
        }
        Binding {
            target: externalUsbCLeads.deck
            property: "cameraCompositeStillSource"
            when: !!target && !!cameraWindow
            value: cameraWindow?.compositeStillSource ?? ""
        }
        Variants {
            model: ["camera:rca:right","camera:rca:video","camera:rca:left",
                "weather:out:rca:right","weather:out:rca:video","weather:out:rca:left",
                "cpu-plus:rca:right","cpu-plus:rca:video","cpu-plus:rca:left",
                "app-control:empress-out:rca:right","app-control:empress-out:rca:video","app-control:empress-out:rca:left"]
            MediaDeckRcaLead {
                required property string modelData
                readonly property var port: externalUsbCLeads.rcaPorts.find(p => p.id === initialSocket)
                channel: modelData.split(":").pop()
                initialSocket: modelData
                cordId: "factory-" + initialSocket
                sourceScreen: externalUsbCLeads.supportsScreen(port) ? externalUsbCLeads.deck.screen : null
                registry: sourceScreen ? externalUsbCLeads.deck.digitalCordRegistry : null
                hardwareScale: externalUsbCLeads.deck?.sharedJackScale ?? .8
                cordsVisible: shellRoot.cordsVisible
            }
        }
        Binding {
            target: weatherStationWindow
            property: "opticalCompositeReceiver"
            value: externalUsbCLeads.deck?.opticalCompositeReceiver ?? null
        }
        readonly property var weatherHdmiPort: modulePort(weatherStationWindow.hdmiPatchPort,
            shellRoot.screen,shellRoot.widgetLauncherFace(weatherButton,shellRoot,false))
        Binding {
            target: externalUsbCLeads.deck
            property: "externalHdmiPorts"
            when: !!target
            value: externalUsbCLeads.weatherHdmiPort ? [externalUsbCLeads.weatherHdmiPort] : []
        }
        MediaDeckHdmiLead {
            cordId: "factory-weather:hdmi-out"
            initialSocket: "weather:hdmi-out"
            sourceScreen: externalUsbCLeads.supportsScreen(externalUsbCLeads.weatherHdmiPort)
                ? externalUsbCLeads.deck.screen : null
            registry: sourceScreen ? externalUsbCLeads.deck.digitalCordRegistry : null
            hardwareScale: externalUsbCLeads.deck?.baseJackScale ?? .8
            cordsVisible: shellRoot.cordsVisible
        }
        // Fixed delegates keyed by ID: toggling a host never duplicates or recreates its lead.
        Variants {
            model: ["camera:usb-c","shelf:usb-c","app-control:usb-c","cpu-plus:usb-c",
                "apollo-mixer:usb-c","social:usb-c","weather:usb-c"]
            MediaDeckUsbCLead {
                required property string modelData
                readonly property var port: externalUsbCLeads.ports.find(p=>p.id===modelData)
                cordId: "factory-" + modelData
                sourceScreen: externalUsbCLeads.supportsScreen(port) ? externalUsbCLeads.deck.screen : null
                registry: sourceScreen ? externalUsbCLeads.deck.digitalCordRegistry : null
                hardwareScale: externalUsbCLeads.deck?.baseJackScale ?? .8
                cordsVisible: shellRoot.cordsVisible
                initialSocket: modelData
            }
        }
    }

    // ===== BOTTOM-CENTER SYSTEM TRAY + SHELF DOCK ================
    // Center on the entire resolved shell output, never a neighboring
    // monitor. Never center relative to the top bar's
    // side margins or to the count of currently registered tray icons.
    // Use TOP, not OVERLAY: Sway draws the top layer above ordinary windows
    // but below true fullscreen windows; Post-Apollo full-window overlays
    // also stack above it. The empty state is a visible 92px Gohu plaque.
    // One output and one surface for both dock areas. Only the tray plaque
    // and the Shelf button capture pointer input; the gap remains click-through.
    PanelWindow {
        id: bottomCenterTrayWindow
        objectName: "postApolloBottomDockPanel"
        screen: shellRoot.bottomDockOutput

        anchors {
            top: false
            bottom: true
            left: true
            right: true
        }
        margins {
            left: 0
            right: 0
            bottom: 10
        }

        implicitHeight: 70
        exclusiveZone: 0
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        focusable: false
        color: "transparent"
        surfaceFormat.opaque: false

        // A few internal "fullscreen" modes are full-size layer-shell
        // panels, not compositor xdg fullscreen windows. Explicitly unmap
        // the tray while those modes own the output so it cannot show
        // through a partially transparent panel or win a same-layer race.
        readonly property bool fullscreenWidgetActive:
            (gitHost.menuOpen && gitHost.window
             && gitHost.window.resizeLevel === gitHost.window.resizeSteps.length - 1)
            || (apolloHubWindow.menuOpen
                && apolloHubWindow.resizeLevel
                   === apolloHubWindow.resizeSteps.length - 1)
            || (cpuPlusWindow.menuOpen
                && cpuPlusWindow.resizeLevel
                   === cpuPlusWindow.resizeSteps.length - 1)
            || (financeWidgetHost.menuOpen && financeWidgetHost.window
                && financeWidgetHost.window.chassisLevel === "fullscreen")
            || (weatherStationWindow.menuOpen
                && weatherStationWindow.chassisLevel === "fullscreen")
            || (companyNetworkWindow.menuOpen
                && companyNetworkWindow.chassisLevel === "fullscreen")
            || (hospitalWindow.menuOpen
                && hospitalWindow.panelWidthLevel === 3)
            || (forestWindow.menuOpen
                && forestWindow.chassisLevel === 3)
            || (trashWindow.menuOpen
                && trashWindow.chassisSize === "full")
        // Retain the permanently mapped surface once its output is set.
        // Widget resizing still only hides the painted child and input mask.
        // Do not read this window's screen here: Quickshell consults visible
        // while changing screen, which can loop back into this binding.
        visible: shellRoot.bottomDockMayMap

        // Match the existing bottom utility button clearance: a 50px tray
        // centered in 70px ends 20px above the physical output bottom.
        Tray {
            id: bottomCenteredTray
            anchors.centerIn: parent
            visible: !bottomCenterTrayWindow.fullscreenWidgetActive
        }

        TomographDock {
            id: tomographDock
            x: 73
            menuOpen: tomographWindow.menuOpen
            onToggleRequested: tomographWindow.toggle()
        }

        ProjectorDock {
            id: projectorDock
            x: 131
            menuOpen: projectorEntry.menuOpen
            onToggleRequested: projectorEntry.toggle()
        }

        // Workshop sits beside Projector; the workspaces are separate surfaces.
        CreationStationDock {
            id: creationStationDock
            menuOpen: creationStationWindow.menuOpen
            onToggleRequested: creationStationWindow.toggle()
            x: 189
        }

        // Music workshop restores the former right-side chair position.
        MusicCreationStationDock {
            id: musicCreationStationDock
            menuOpen: musicCreationStationWindow.menuOpen
            blueMode: sharedMediaDock.hubMpdPlaybackState === "playing"
            onToggleRequested: musicCreationStationWindow.toggle()
            anchors.right: parent.right
            anchors.rightMargin: hyperVoiceReader.dockRightMargin + 58
            anchors.bottom: parent.bottom
        }

        // Soul is the next independent 50px face to Music's left.
        SoulDock {
            id: soulDock
            menuOpen: soulWindow.menuOpen
            onToggleRequested: soulWindow.toggle()
            anchors.right: musicCreationStationDock.left
            anchors.rightMargin: -12 // 70px hosts at the existing 58px face pitch.
            anchors.bottom: parent.bottom
        }

        // Preserve the previous 73 px panel inset plus the 10 px face inset.
        CredenzaDock {
            id: shelfDock
            anchors.right: parent.right
            anchors.rightMargin: 83
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 10
            menuOpen: shelfWindow.menuOpen
            onToggleRequested: shelfWindow.toggle()
        }

        mask: Region {
            x: bottomCenteredTray.x
            y: bottomCenteredTray.y
            width: bottomCenterTrayWindow.fullscreenWidgetActive
                   ? 0 : bottomCenteredTray.width
            height: bottomCenterTrayWindow.fullscreenWidgetActive
                    ? 0 : bottomCenteredTray.height
            // Combine just the button bounds, never the transparent row.
            Region { item: trashWindow.dockButtonItem }
            Region { item: tomographDock.buttonItem }
            Region { item: projectorDock.buttonItem }
            Region { item: hyperVoiceReader.dockButtonItem }
            // Standard module hit region; workspace dispatch remains separately owned.
            Region { item: creationStationDock.buttonInteractive ? creationStationDock.buttonItem : null }
            Region { item: musicCreationStationDock.buttonInteractive ? musicCreationStationDock.buttonItem : null }
            Region { item: soulDock.buttonInteractive ? soulDock.buttonItem : null }
            Region { item: shelfDock }
            Region {
                // Power's area, rather than its child button, moves on resize.
                x: powerDockOwner.dockButtonItem.parent.x + powerDockOwner.dockButtonItem.x
                y: powerDockOwner.dockButtonItem.parent.y + powerDockOwner.dockButtonItem.y
                width: powerDockOwner.dockButtonItem.width
                height: powerDockOwner.dockButtonItem.height
            }
        }
    }

    // ===== BOTTOM UTILITIES =====================================
    // Trash begins the bottom-left utility family; keep Power isolated on
    // the bottom-right. Both are independent masked PanelWindows.
    Trash {
        id: trashWindow
        Component.onCompleted: startupCoordinator.record("trash")
        geometryStore:widgetGeometryStore
        TesseractBackend.SpatialWidgetRegistration {registry:sharedWidgetRegistry;owner:trashWindow;widgetId:"trash";displayName:"TRASH++"}
        dockHost: bottomCenterTrayWindow.contentItem
        screen: shellRoot.bottomDockOutput
        // Trash owns the visible Cleanup page. Camera remains sole owner of
        // the gallery, shared queue and validated file operations, with no
        // redirect, duplicate panel or duplicate deletion engine.
        carrierMediaDeck: sharedMediaDock.systemMonitorDeck
        cameraCleanupController: cameraWindow
        cameraCleanupQueueCount: cameraWindow.batchPaths.length
        cameraCleanupBusy: cameraWindow.busy
    }

    TomographW {
        id: tomographWindow
        Component.onCompleted: startupCoordinator.record("tomograph")
        geometryStore: widgetGeometryStore
        TesseractBackend.SpatialWidgetRegistration {
            registry: sharedWidgetRegistry
            owner: tomographWindow
            widgetId: "tomograph"
            displayName: "TOMOGRAPH"
        }
        screen: shellRoot.screen
        frameColor: tomographDock.tomographBorderColor
        resourceReader: function() { return KillBackend.KillStore.miniHistoryResourceUsage(); }
        telemetryResourceReader: function() { return KillBackend.KillStore.telemetryResourceUsage(); }
        knowledgeResourceReader: function() { return TomographReports.OwnerReports.readKnowledgeAccounting(); }
        systemResourceReader: function() { return sharedSystemTelemetry.readAcquisitionAccounting(); }
        systemLoading: sharedSystemTelemetry.loading
        weatherResourceReader: function() { return weatherService.readProviderAccounting(); }
        spaceResourceReader: function() { return spaceService.readAcquisitionAccounting(); }
        spaceLoading: spaceService.loading
        weatherLoading: weatherService.loading
        weatherAqiLoading: weatherService.aqiLoading
        detailResourceReader: function() { return KillBackend.KillStore.detailHistoryResourceUsage(); }
        notificationActive: NotificationsService.activeNotifications.count > 0
        notificationHistoryEnabled: NotificationsService.historyEnabled
        notificationStorage: NotificationsService.historyStatus
        alarmEnabled: AlarmService.enabled
        alarmRinging: AlarmService.ringing
        alarmStorage: AlarmService.storageState
        todoStorage: ApolloHubTodoStore.storageState
        notesStorage: ApolloHubNotesStore.storageState
        notesAttachmentBusy: ApolloHubNotesStore.attachmentBusy
        placeStorage: PlaceRegistry.storageState
        spatialRegistrations: sharedWidgetRegistry.entries.length
        favoriteMemberships: KillBackend.KillStore.favoriteStore.favoriteKeys.length
        favoriteDetailMemberships: KillBackend.KillStore.favoriteStore.favoriteDetailActionKeys.length
        favoriteMonitorMemberships: KillBackend.KillStore.favoriteStore.favoriteMonitorBoxKeys.length
        favoriteTaskMemberships: KillBackend.KillStore.favoriteStore.favoriteTaskMetricKeys.length
        hubLayoutIssue: apolloHubWindow ? apolloHubWindow.layoutStorageIssue : null
        connectionsPublicSources: TomographReports.OwnerReports.connectionsPublicSources
        connectionsKeyRequired: TomographReports.OwnerReports.connectionsKeyRequired
        connectionsUnverifiedAccounts: TomographReports.OwnerReports.connectionsUnverifiedAccounts
        knowledgeOutcome: TomographReports.OwnerReports.knowledgeOutcome
        soundBusy: TomographReports.OwnerReports.soundBusy
        soundLoaded: TomographReports.OwnerReports.soundLoaded
        voiceState: hyperVoiceReader.tomographVoiceState
        voiceBusy: hyperVoiceReader.tomographVoiceBusy
        cherryRuntimeOutcome: hyperVoiceReader.tomographCherryRuntimeOutcome
        voiceSessionPhase: hyperVoiceReader.tomographVoiceSessionPhase
        voiceCoordinatorState: hyperVoiceReader.tomographVoiceCoordinatorState
        weatherRadioPhase: weatherStationWindow.tomographRadioPhase
        weatherRadioBusy: weatherStationWindow.tomographRadioBusy
        weatherRadioPlayback: weatherStationWindow.tomographRadioPlayback
        applicationAudioLoading: team6AudioOwner.loading
        connectionsBrokerStatus: TomographReports.OwnerReports.brokerStatus
        gitJournalState: gitHost.window ? gitHost.window.tomographJournalState : "NOT_MOUNTED"
        widgetGeometryStorage: widgetGeometryStore.storageState
        swayOutputStatus: swayOutputObserver.status
        weatherCacheStorage: weatherPersistentCache.storageState
        weatherPlaceCacheStorage: weatherPlaceCache.storageState
        weatherHistoryStorage: weatherLiveHistory.storageState
        weatherEventArchiveStorage: weatherEventArchive.storageState
        weatherDossierStorage: weatherDossierArchive.storageState
        displaySettingsBusy: swayDisplaySettings.busy
        updateOfferActivity: softwareUpdateOffers.tomographActivity
        taskStartupRoute: ApolloHubTodoStore.startupRouteR3p7
        socialIdentityStorage: cameraWindow.tomographSocialIdentityStorage
        socialAccountStorage: cameraWindow.tomographSocialAccountStorage
        financeBudgetState: financeWidgetHost.window ? financeWidgetHost.window.tomographFinanceBudgetState : "NOT_MOUNTED"
        financeMarketState: financeWidgetHost.window ? financeWidgetHost.window.tomographFinanceMarketState : "NOT_MOUNTED"
        financeCrawlState: financeWidgetHost.window ? financeWidgetHost.window.tomographFinanceCrawlState : "NOT_MOUNTED"
        financeSecState: financeWidgetHost.window ? financeWidgetHost.window.tomographFinanceSecState : "NOT_MOUNTED"
        financeSecDocumentState: financeWidgetHost.window ? financeWidgetHost.window.tomographFinanceSecDocumentState : "NOT_MOUNTED"
        financeSecPriceState: financeWidgetHost.window ? financeWidgetHost.window.tomographFinanceSecPriceState : "NOT_MOUNTED"
        telemetryNoticeHealth: telemetryHealthNotice.state.health
        appSupportHealth: appSupportNotice.health
        notificationHistoryHealth: notificationsHealthNotice.state.history || "unknown"
        notificationPolicyHealth: notificationsHealthNotice.state.policy || "unknown"
        notificationFavoritesHealth: notificationsHealthNotice.state.favorites || "unknown"
        resourceMemoryAlert: resourcePressureNotice.memoryAlertLevel
        resourceStorageAlert: resourcePressureNotice.storageAlertLevel
        hifiCuePhase: sharedMediaDock.systemMonitorDeck.tomographCuePhase
        hifiLayoutStorage: sharedMediaDock.systemMonitorDeck.tomographLayoutStorage
        hifiDesktopMediaBusy: sharedMediaDock.systemMonitorDeck.tomographDesktopMediaBusy
        forestPreferencesStatus: forestWindow.tomographForestPreferencesStatus
        forestInventoryStatus: forestWindow.tomographForestInventoryStatus
        forestResidencyStatus: forestWindow.tomographForestResidencyStatus
        forestCapacityReport: forestWindow.passiveCapacityReport
        hospitalRuntimeOperating: hospitalWindow.tomographHospitalRuntimeOperating
        hospitalRuntimeRefreshing: hospitalWindow.tomographHospitalRuntimeRefreshing
        hospitalRuntimeCancelling: hospitalWindow.tomographHospitalRuntimeCancelling
        hospitalRuntimeQuickRunning: hospitalWindow.tomographHospitalRuntimeQuickRunning
        hospitalRuntimeFeedbackRunning: hospitalWindow.tomographHospitalRuntimeFeedbackRunning
        hospitalDispatchBusy: hospitalWindow.tomographHospitalDispatchBusy
        hospitalReportLoading: hospitalWindow.tomographHospitalReportLoading
        hospitalReportCatalogLoading: hospitalWindow.tomographHospitalReportCatalogLoading
        hospitalAssignmentLoading: hospitalWindow.tomographHospitalAssignmentLoading
        hospitalAssignmentWriting: hospitalWindow.tomographHospitalAssignmentWriting
        hospitalAssignmentOrchestrating: hospitalWindow.tomographHospitalAssignmentOrchestrating
        timeMachineSaveBusy: timewWindow.machineSaveBridgeBusy
        timeMachineCaptureBusy: timewWindow.machineCaptureBusy
        timeMachineStoreBusy: timewWindow.machineStoreBusy
        timeMachineResolverBusy: timewWindow.machineResolverBusy
        timeMachineMoveReviewBusy: timewWindow.machineMoveReviewBusy
        timeMachineLocalPreviewBusy: timewWindow.machineM5PreviewBusy
        timeMachineV2ReviewBusy: timewWindow.machineV2ReviewBusy
        timeMachineConfirmationBusy: timewWindow.machineConfirmationBusy
        timeMachineApplyBusy: timewWindow.machineApplyBusy
        timeMachineAutoRestoreBusy: timewWindow.machineAutoRestoreBusy
        networkWifiLink: sharedNetworkDock.tomographWifiLink
        networkEthernetLink: sharedNetworkDock.tomographEthernetLink
        networkInternetPolicy: sharedNetworkDock.tomographInternetPolicy
        audioOutputPolicy: sharedVolumeDock.tomographOutputPolicy
        hardwareNameplateBusy: sharedHardwareNameplates.busy
        apolloCordLayoutLoading: apolloSongLayouts.loading
        hifiLibraryPhase: sharedMediaDock.systemMonitorDeck.tomographLibraryPhase
        hifiRadioPhase: sharedMediaDock.systemMonitorDeck.tomographRadioPhase
        hifiOpticalPhase: sharedMediaDock.systemMonitorDeck.tomographOpticalPhase
        hifiOwnedMpdBusy: sharedMediaDock.systemMonitorDeck.tomographOwnedMpdBusy
        hifiRadioMpdBusy: sharedMediaDock.systemMonitorDeck.tomographRadioMpdBusy
        hifiOpticalMpdBusy: sharedMediaDock.systemMonitorDeck.tomographOpticalMpdBusy
        hifiSharedMpdBusy: sharedMediaDock.systemMonitorDeck.tomographSharedMpdBusy
        appFileScan: appControlHost.window ? (appControlHost.window.fileScanLoading ? "BUSY" : "CLEAR") : "NOT_MOUNTED"
        appFileSearch: appControlHost.window ? (appControlHost.window.fileSearchLoading ? "BUSY" : "CLEAR") : "NOT_MOUNTED"
        appRemoteScan: appControlHost.window ? (appControlHost.window.remoteScanLoading ? "BUSY" : "CLEAR") : "NOT_MOUNTED"
        shelfMediaBrowseBusy: shelfWindow.tomographMediaBrowseBusy
        shelfFileBrowseBusy: shelfWindow.tomographFileBrowseBusy
        shelfFileEditRunning: shelfWindow.tomographFileEditRunning
        cameraCommandBusy: cameraWindow.busy
        cameraZoomWebBusy: cameraWindow.zoomWebBusy
        trashGioBusy: trashWindow.busy
        trashArchiveBusy: trashWindow.archiveBusy
        trashArchiveV2Busy: trashWindow.archiveV2Busy
        trashArchiveChainBusy: trashWindow.archiveChainBusy
        trashSnapshotBusy: trashWindow.snapshotBusy
        trashResearchBusy: trashWindow.researchBusy
        companyVectorSidecarStatus: companyNetworkWindow.tomographVectorSidecarStatus
        companyHubStorage: companyNetworkWindow.tomographHubStorage
        companyVectorBridgeState: companyNetworkWindow.tomographVectorBridgeState
        socialExternalHeaderPhase: messagingWindow.tomographExternalHeaderPhase
        socialBrowserInspectionBusy: messagingWindow.browserWindowInspectionBusy
        gitDiscovery: gitHost.window ? (gitHost.window.tomographGitDiscovery ? "SET" : "CLEAR") : "NOT_MOUNTED"
        gitRefreshRead: gitHost.window ? (gitHost.window.tomographGitRefreshRead ? "SET" : "CLEAR") : "NOT_MOUNTED"
        gitControlAction: gitHost.window ? (gitHost.window.tomographGitControlAction ? "SET" : "CLEAR") : "NOT_MOUNTED"
        gitRepositoryRefresh: gitHost.window ? (gitHost.window.tomographGitRepositoryRefresh ? "SET" : "CLEAR") : "NOT_MOUNTED"
        gitRepositoryAction: gitHost.window ? (gitHost.window.tomographGitRepositoryAction ? "SET" : "CLEAR") : "NOT_MOUNTED"
        gitHistoryRefresh: gitHost.window ? (gitHost.window.tomographGitHistoryRefresh ? "SET" : "CLEAR") : "NOT_MOUNTED"
        gitHistoryDetail: gitHost.window ? (gitHost.window.tomographGitHistoryDetail ? "SET" : "CLEAR") : "NOT_MOUNTED"
        gitHistoryDiff: gitHost.window ? (gitHost.window.tomographGitHistoryDiff ? "SET" : "CLEAR") : "NOT_MOUNTED"
        gitHistoryQuery: gitHost.window ? (gitHost.window.tomographGitHistoryQuery ? "SET" : "CLEAR") : "NOT_MOUNTED"
        gitHistoryReflog: gitHost.window ? (gitHost.window.tomographGitHistoryReflog ? "SET" : "CLEAR") : "NOT_MOUNTED"
        gitHistoryAction: gitHost.window ? (gitHost.window.tomographGitHistoryAction ? "SET" : "CLEAR") : "NOT_MOUNTED"
        gitBlameBusy: gitHost.window ? (gitHost.window.tomographGitBlameBusy ? "SET" : "CLEAR") : "NOT_MOUNTED"
        gitChangesRefresh: gitHost.window ? (gitHost.window.tomographGitChangesRefresh ? "SET" : "CLEAR") : "NOT_MOUNTED"
        gitChangesPreview: gitHost.window ? (gitHost.window.tomographGitChangesPreview ? "SET" : "CLEAR") : "NOT_MOUNTED"
        gitChangesHunk: gitHost.window ? (gitHost.window.tomographGitChangesHunk ? "SET" : "CLEAR") : "NOT_MOUNTED"
        gitChangesAction: gitHost.window ? (gitHost.window.tomographGitChangesAction ? "SET" : "CLEAR") : "NOT_MOUNTED"
        gitBranchRefresh: gitHost.window ? (gitHost.window.tomographGitBranchRefresh ? "SET" : "CLEAR") : "NOT_MOUNTED"
        gitBranchAction: gitHost.window ? (gitHost.window.tomographGitBranchAction ? "SET" : "CLEAR") : "NOT_MOUNTED"
        gitSnapshotBusy: gitHost.window ? (gitHost.window.tomographGitSnapshotBusy ? "SET" : "CLEAR") : "NOT_MOUNTED"
        gitRecoveryBusy: gitHost.window ? (gitHost.window.tomographGitRecoveryBusy ? "SET" : "CLEAR") : "NOT_MOUNTED"
        gitConflictLoading: gitHost.window ? (gitHost.window.tomographGitConflictLoading ? "SET" : "CLEAR") : "NOT_MOUNTED"
        gitConflictBusy: gitHost.window ? (gitHost.window.tomographGitConflictBusy ? "SET" : "CLEAR") : "NOT_MOUNTED"
        gitTransferPreview: gitHost.window ? (gitHost.window.tomographGitTransferPreview ? "SET" : "CLEAR") : "NOT_MOUNTED"
        gitTransferBusy: gitHost.window ? (gitHost.window.tomographGitTransferBusy ? "SET" : "CLEAR") : "NOT_MOUNTED"
        githubWorkflowRefresh: gitHost.window ? (gitHost.window.tomographGithubWorkflowRefresh ? "SET" : "CLEAR") : "NOT_MOUNTED"
        githubWorkflowEvidence: gitHost.window ? (gitHost.window.tomographGithubWorkflowEvidence ? "SET" : "CLEAR") : "NOT_MOUNTED"
        githubWorkflowInspector: gitHost.window ? (gitHost.window.tomographGithubWorkflowInspector ? "SET" : "CLEAR") : "NOT_MOUNTED"
        githubWorkflowFactory: gitHost.window ? (gitHost.window.tomographGithubWorkflowFactory ? "SET" : "CLEAR") : "NOT_MOUNTED"
        githubWorkflowAction: gitHost.window ? (gitHost.window.tomographGithubWorkflowAction ? "SET" : "CLEAR") : "NOT_MOUNTED"
        githubProjectsBusy: gitHost.window ? (gitHost.window.tomographGithubProjectsBusy ? "SET" : "CLEAR") : "NOT_MOUNTED"
        githubIssuesBusy: gitHost.window ? (gitHost.window.tomographGithubIssuesBusy ? "SET" : "CLEAR") : "NOT_MOUNTED"
        githubPullsBusy: gitHost.window ? (gitHost.window.tomographGithubPullsBusy ? "SET" : "CLEAR") : "NOT_MOUNTED"
        githubRepoProfileBusy: gitHost.window ? (gitHost.window.tomographGithubRepoProfileBusy ? "SET" : "CLEAR") : "NOT_MOUNTED"
        githubRepoReviewBusy: gitHost.window ? (gitHost.window.tomographGithubRepoReviewBusy ? "SET" : "CLEAR") : "NOT_MOUNTED"
        killEnabled: KillBackend.KillStore.collectionEnabled
        snapshotLoading: KillBackend.KillStore.telemetry ? KillBackend.KillStore.telemetry.snapshotLoading : null
        miniLoading: KillBackend.KillStore.telemetry ? KillBackend.KillStore.telemetry.miniProbeLoading : null
        diagnosticBusy: CpuPlusDiagnostics.busy
        diagnosticFaulted: CpuPlusDiagnostics.faulted
        archiveBusy: CpuPlusDiagnostics.archiveBusy
        workflowBusy: CpuPlusDiagnostics.workflowCatalogBusy
        memoryBusy: MemoryOperation.busy
        memoryWaiting: MemoryOperation.waiting
    }

    // One writer for the geometry preferences of all opted-in widgets.
    TesseractBackend.WidgetGeometryStore { id: widgetGeometryStore }
    TesseractBackend.SwayOutputObserver { id: swayOutputObserver }

    ProjectorEntryFacade {
        id: projectorEntry
        localOwner: projectorWindow
    }

    ProjectorW {
        id: projectorWindow
        Component.onCompleted: startupCoordinator.record("projector")
        widgetRegistry: sharedWidgetRegistry
        TesseractBackend.SpatialWidgetRegistration {
            registry: sharedWidgetRegistry
            owner: projectorWindow
            widgetId: "projector"
            displayName: "PROJECTOR"
        }
        spatialRouter: sharedSpatialRouter
        geometryStore: widgetGeometryStore
        outputObserver: swayOutputObserver
        screen: shellRoot.screen
        // The widget's frame/title/dividers share the mounted Projector button's
        // actual border identity. This is one binding, not a second palette.
        projectorBorderColor: projectorDock.projectorBorderColor
        // Reuse Trash's real vertical maximum rather than a new cap.
        fullHeightReserve: trashWindow.fullHeightReserve
        dockCenterX: 166 // 131px panel left + 10px face x + 25px half face
        chassisTopY: 80   // Trash full frame begins below the 70px top bar
    }

    CreationStationW {
        id: creationStationWindow
        Component.onCompleted: startupCoordinator.record("creation-station")
        TesseractBackend.SpatialWidgetRegistration {
            registry: sharedWidgetRegistry
            owner: creationStationWindow
            widgetId: "creation-station"
            displayName: "CREATION STATION"
        }
        screen: shellRoot.bottomDockOutput
        frameColor: creationStationDock.projectorBorderColor
        loadoutRegistry:sharedWidgetRegistry
        loadoutModules:[{id:"projector",owner:projectorDock},{id:"creation-station",owner:creationStationDock},
            {id:"music-creation-station",owner:musicCreationStationDock}]
        spatialRouter: sharedSpatialRouter
        geometryStore: widgetGeometryStore
    }

    MusicCreationStationW {
        id: musicCreationStationWindow
        Component.onCompleted: startupCoordinator.record("music-creation-station")
        geometryStore: widgetGeometryStore
        TesseractBackend.SpatialWidgetRegistration {
            registry: sharedWidgetRegistry
            owner: musicCreationStationWindow
            widgetId: "music-creation-station"
            displayName: "MUSIC CREATION STATION"
        }
        screen: shellRoot.bottomDockOutput
        frameColor: musicCreationStationDock.projectorBorderColor
        reservedRight: hyperVoiceReader.screen === screen
            ? 195 + hyperVoiceReader.legacyFootprint("compact").width + 8 : 643
    }

    SoulW {
        id: soulWindow
        Component.onCompleted: startupCoordinator.record("soul")
        shelfPicker: shelfWindow
        TesseractBackend.SpatialWidgetRegistration {
            registry: sharedWidgetRegistry
            owner: soulWindow
            widgetId: "soul"
            displayName: "SOUL"
        }
        screen: shellRoot.bottomDockOutput
        frameColor: soulDock.frameColor
        reservedRight: hyperVoiceReader.dockRightMargin + 116
        spatialRouter: sharedSpatialRouter
        geometryStore: widgetGeometryStore
    }

    // Contextual Prism buttons are owner-local and never toggle Projector.

    // ===== HYPER VOICE ==========================================
    // Independent masked reader; preserve Power at the far-right corner.
    HyperVoice {
        id: hyperVoiceReader
        Component.onCompleted: startupCoordinator.record("cherry")
        dockHost: bottomCenterTrayWindow.contentItem
        screen: shellRoot.bottomDockOutput
        dockRightMargin: 131 // Shift left one 50px face + 8px utility gap.
        // Operator-selected primary Cherry interface; EXIT PREVIEW retains legacy.
        heldCompactPreview: true
        // Explicit DEV CHAT gesture only; no automatic inference.
        allowDevelopmentChat: true
        geometryStore: widgetGeometryStore
        // Reuse the existing ForestW local preference owner. Settings access
        // does not provide a conversation, microphone or inference grant.
        preferenceOwner: forestWindow
        microphoneHost: hospitalWindow.cherryMicrophoneBroker
        microphoneCapsuleSeated: cherryAudioPatch.stockMicrophoneSeated
    }

    // The file window is independent of the shared tray/Shelf launch panel.
    CredenzaW {
        id: shelfWindow
        Component.onCompleted: { CredenzaFilePicker.endpoint=shelfWindow; startupCoordinator.record("credenza"); }
        geometryStore: widgetGeometryStore
        shelfMediaDeck: sharedMediaDock.systemMonitorDeck
        onCredenzaDvdRequested: request => sharedMediaDock.setOutCredenzaDvd(request)
        opticalUsbLink: sharedMediaDock.systemMonitorDeck.shelfOpticalUsbLink
        opticalUsbAvailable: sharedMediaDock.systemMonitorDeck.shelfOpticalUsbAvailable
        onCredenzaUsbRequested: request => sharedMediaDock.systemMonitorDeck.receiveCredenzaUsb(request)
        TesseractBackend.SpatialWidgetRegistration {
            registry: sharedWidgetRegistry
            owner: shelfWindow
            widgetId: "shelf"
            displayName: "CREDENZA"
            canonicalHumanName: "Credenza"
        }
        screen: shellRoot.bottomDockOutput
        visible: shellRoot.bottomDockMayMap
    }

    // ===== POWER ================================================

    Power {
        id: powerDockOwner
        Component.onCompleted: startupCoordinator.record("power")
        TesseractBackend.SpatialWidgetRegistration {registry:sharedWidgetRegistry;owner:powerDockOwner;widgetId:"power";displayName:"POWER"}
        dockHost: bottomCenterTrayWindow.contentItem
        screen: shellRoot.bottomDockOutput
    }
}
