import QtQuick
import "../../components/MenuKeyboardFocusPolicy.js" as MenuFocus
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../components"
import "../../services/messaging"
import "../publisher" as PublisherUi
import qs.services.social
import QtQuick.Effects
import Qt5Compat.GraphicalEffects
import "SocialExternalHeaderPolicy.js" as HeaderPolicy

PanelWindow {
    id: messagingWindow

    // ============================================================
    // CONTROLLER WINDOW
    // ============================================================
    //
    // shell.qml still talks to THIS PanelWindow, so its existing anchors and
    // margins continue to define the DEFAULT social-menu placement.
    //
    // The visible social menu itself now lives in socialWindow, a normal
    // FloatingWindow. That is what gives Sessions / Discord / Telegram the
    // same Sway $mod move/resize controls.

    WlrLayershell.layer: WlrLayer.Overlay

    // ============================================================
    // BACKEND
    // ============================================================

    SocialMessageRouter {
        id: messageRouter
        appIndex: messagingWindow.activeAppIndex
        telegramIdentityId: messagingWindow.telegramIsolationEnabled
                            ? messagingWindow.telegramActiveIdentityId : ""
    }

    Connections {
        target: messageRouter.telegramBackend
        function onLoginStateChanged() {
            // Universal app setup continues with the existing QR pairing
            // or conversation view, rather than trapping the user in an
            // always-visible application-key form.
            if (messagingWindow.telegramAppKeyEditorOpen
                    && messagingWindow.telegramAppKeyEditorIdentityId === ""
                    && messageRouter.telegramBackend.loginMode === "configure"
                    && messageRouter.telegramBackend.runningAppKeyIdentityId === ""
                    && messageRouter.telegramBackend.loginState === "APP_SAVED") {
                messagingWindow.telegramAppKeyEditorOpen = false;
            }
        }
    }

    IpcHandler {
        target: "messaging"

        function closeMenu(): void {
            messagingWindow.requestSocialClose();
        }

        // Tray activation must enter the Social controller, not Vesktop's
        // native tray restore path. The menu itself owns the docking handshake.
        function openDiscordFromTray(): void {
            messagingWindow.openDiscordFromTray();
        }
    }

    // The tray is another component in the SAME shell. Its signal should
    // reach this controller synchronously, without launching a qs IPC client.
    Connections {
        target: SocialTrayBridge

        function onDiscordActivationRequested() {
            messagingWindow.openDiscordFromTray();
        }
    }

    // Provider launch is deliberately separate from Sway geometry ownership.
    // Every Discord activation issues one detached Vesktop invocation:
    // - stopped client: starts Vesktop;
    // - already-running/tray-hidden client: Vesktop's single-instance handler
    //   restores/focuses the existing main window.
    // DiscordGeometry.py only discovers and docks the resulting Sway window.
    Process {
        id: discordLaunchProcess

        onExited: function(exitCode, exitStatus) {
            if (exitCode !== 0) {
                messagingWindow.discordActivationStarted = false;
                console.log("MessagingW: Vesktop launch request failed:", exitCode, exitStatus);
            }
        }
    }

    // X runs as a separate browser app; Chromium owns its private profile.
    Process {
        id: xShowProcess
        property string launchSite: "x"
        property string launchIdentityId: ""
        stderr: StdioCollector {
            onStreamFinished: {
                var detail = String(text || "").trim();
                if (detail !== "" && xShowProcess.launchSite === messagingWindow.browserSite
                        && xShowProcess.launchIdentityId ===
                           messagingWindow.selectedBrowserScopeId())
                    messagingWindow.xError = detail;
            }
        }
        onExited: function(exitCode, exitStatus) {
            // A previous site's startup must not seize the current selection.
            if (xShowProcess.launchSite !== messagingWindow.browserSite
                    || xShowProcess.launchIdentityId !==
                       messagingWindow.selectedBrowserScopeId())
                return;
            if (exitCode !== 0 && messagingWindow.xError === "")
                messagingWindow.xError = xShowProcess.launchSite.toUpperCase() + " window could not be opened";
            if (!messagingWindow.menuOpen || !messagingWindow.xSelected) {
                messagingWindow.hideX();
                return;
            }
            messagingWindow.requestGroupGeometry();
            // Explicit keyboard selector focus is restored only after the
            // exact selected browser has actually docked, not while mapping.
        }
    }

    Process {
        id: xHideProcess
        command: ["python3", Quickshell.shellPath("widgets/messanger/XBrowser.py"), "hide", "all"]
    }

    // Scoped hide never runs through the service-wide legacy class.
    Process {
        id: xScopedHideProcess
    }

    // Read-only, selected-identity Sway WINDOW check. This never reads
    // Chromium profile contents, login cookies, or provider authentication.
    Process {
        id: browserWindowInspectProcess
        property string requestSite: ""
        property string requestIdentity: ""
        property string readOutput: ""
        stdout: StdioCollector {
            onStreamFinished: browserWindowInspectProcess.readOutput = String(text || "")
        }
        onExited: function(exitCode) {
            messagingWindow.browserWindowInspectionBusy = false;
            // A delayed result must not be shown after an identity switch,
            // different service selection or Settings close.
            if (!messagingWindow.browserIsolationEnabled
                    || !appSelector.settingsOpen
                    || !appSelector.identitySnapshot.writable
                    || requestIdentity !== appSelector.identitySnapshot.activeId
                    || requestIdentity !== messagingWindow.browserActiveIdentityId
                    || requestSite !== appSelector.accountSelectedServiceId
                    || messagingWindow.browserWindowInspectionServiceId !== requestSite
                    || messagingWindow.browserWindowInspectionIdentityId !== requestIdentity)
                return;
            var response = null;
            try { response = JSON.parse(readOutput); } catch (e) { }
            if (exitCode !== 0 || !response
                    || response.schema !== "post-apollo.social-browser-window.v1"
                    || response.identityId !== requestIdentity
                    || response.site !== requestSite
                    || response.authentication !== "UNKNOWN"
                    || response.checkedVia !== "EXACT_SWAY_WINDOW_CLASS_ONLY") {
                messagingWindow.browserWindowInspection = ({
                    windowState: "UNAVAILABLE", authentication: "UNKNOWN"
                });
                return;
            }
            var validStates = [
                "NOT_OPEN", "OPEN_VISIBLE", "OPEN_HIDDEN",
                "AMBIGUOUS_WINDOW", "UNVERIFIED_WINDOW"
            ];
            messagingWindow.browserWindowInspection = ({
                windowState: validStates.indexOf(response.windowState) !== -1
                             ? response.windowState : "UNAVAILABLE",
                authentication: "UNKNOWN"
            });
        }
    }

    Process {
        id: providerDesktopHideProcess
        // The helper refuses to hide anything without our Sway window mark
        // and exact provider process identity.
    }

    // Persistent Sway IPC helper.
    //
    // Unlike the old Timer -> bash -> swaymsg -> jq loop, this process stays
    // alive and keeps direct Sway IPC sockets open. Geometry arrives as a
    // newline-delimited JSON stream, and live move/resize commands are sent
    // back through the same helper over stdin.
    Process {
        id: groupGeometryHelper

        command: ["python3", Quickshell.shellPath("widgets/messanger/DiscordGeometry.py"), "--interval-ms", String(messagingWindow.geometryPollIntervalMs), "--prefer-owned-legacy"]

        running: true
        stdinEnabled: true

        stdout: SplitParser {
            onRead: function (data) {
                var raw = String(data || "").trim();

                if (raw.length === 0)
                    return;

                try {
                    var packet = JSON.parse(raw);
                    if (packet.event === "headerOwnerReply") {
                        const matched = headerOwner.pendingOperation === "probe"
                            && headerOwner.transaction
                            && packet.operation === "probe"
                            && packet.epoch === headerOwner.transaction.epoch
                            && packet.requestId === headerOwner.transaction.requestId
                            && packet.sequence === headerOwner.pendingSerial;
                        headerOwner.reply(packet);
                        if (matched && packet.unchanged === true && packet.legacyReturned === true
                                && headerOwner.phase === "IDLE") {
                            messagingWindow.externalHeaderStatus = "HEADER // UPDATE SWAYPX";
                        }
                        return;
                    }
                    if (packet.event === "externalDiscordFocus")
                        messagingWindow.openDiscordFromExternal(Number(packet.conId));
                    else
                        messagingWindow.reconcileGroupGeometry(packet);
                } catch (e) {
                    console.log("MessagingW: failed to read helper geometry:", e);
                }
            }
        }

        stderr: SplitParser {
            onRead: function (data) {
                var message = String(data || "").trim();

                if (message.length > 0)
                    console.log("DiscordGeometry:", message);
            }
        }

        onExited: function(exitCode,exitStatus) {
            messagingWindow.observeSocialPatchBacking(null);
            messagingWindow.discordDockRequestSent = false;
            if (messagingWindow.headerBusy) headerOwner.invalidate("geometry helper exited");
        }
        onStarted: {
            messagingWindow.observeSocialPatchBacking(null);
            messagingWindow.configureGeometryHelper();
            messagingWindow.updateGeometryHelperMode();
            messagingWindow.setGeometryWatch(messagingWindow.menuOpen);

            if (messagingWindow.menuOpen) {
                messagingWindow.continueDiscordDock();
                messagingWindow.requestGroupGeometry();
            }
        }
    }

    Process {
        id: swayGeometryProcess

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var workspaces = JSON.parse(text);

                    var workspace = workspaces.find(function (w) {
                        return w.visible && messagingWindow.screen && w.output === messagingWindow.screen.name;
                    });

                    if (!workspace) {
                        console.log("MessagingW: no visible Sway workspace found for screen");
                        return;
                    }

                    messagingWindow.swayAreaX = workspace.rect.x;
                    messagingWindow.swayAreaY = workspace.rect.y;
                    messagingWindow.swayAreaWidth = workspace.rect.width;
                    messagingWindow.swayAreaHeight = workspace.rect.height;
                    messagingWindow.swayGeometryReady = true;

                    messagingWindow.initializeSharedPosition();

                    if (messagingWindow.menuOpen) {
                        Qt.callLater(function () {
                            messagingWindow.syncSocialGeometry(!messagingWindow.externalSelected);

                            if (messagingWindow.discordSelected && messagingWindow.discordReady) {
                                messagingWindow.syncDiscordGeometry(false);
                            } else if (messagingWindow.xSelected && messagingWindow.xReady) {
                                messagingWindow.syncXGeometry(false);
                            }
                        });
                    }
                } catch (e) {
                    console.log("MessagingW: failed to read Sway workspace geometry:", e);
                }
            }
        }
    }

    // Give the normal FloatingWindow a moment to map before Sway receives the
    // first floating/resize/move command.
    Timer {
        id: socialFocusDelay

        interval: 20
        repeat: true

        property int attempts: 0

        onTriggered: {
            if (!messagingWindow.menuOpen) {
                stop();
                return;
            }

            messagingWindow.syncSocialGeometry(!messagingWindow.externalSelected);

            attempts++;

            if (messagingWindow.socialReady || attempts >= 6) {
                stop();

                if (!messagingWindow.externalSelected)
                    keyboardFocus.forceActiveFocus();
            }
        }
    }

    // After a Mod-move/resize of the social window while Discord is active,
    // wait until the drag settles before raising Discord again. Doing it during
    // the drag would cancel Sway's move/resize operation.
    Timer {
        id: xRaiseDelay
        interval: 260
        repeat: false
        onTriggered: messagingWindow.raiseX()
    }

    Timer {
        id: discordRaiseDelay

        interval: 260
        repeat: false

        onTriggered: {
            if (messagingWindow.menuOpen && messagingWindow.discordSelected && messagingWindow.discordReady) {
                messagingWindow.raiseDiscord();
            }
        }
    }

    // ============================================================
    // WINDOW STATE
    // ============================================================

    property bool menuOpen: false
    // Normal desktop activation: capability and exact ownership gate the
    // header, not a diagnostic launch profile. Explicit 0 is rollback only.
    property bool externalHeaderEnabled: Quickshell.env("POST_APOLLO_SOCIAL_HEADER") !== "0"
    property string externalHeaderStatus: ""
    property var deferredHeaderAction: null
    property double headerRequest: 0
    property bool headerAttempted: false
    property bool headerClosing: false
    property var externalClosePending: null
    property bool externalCloseCommit: false
    property bool externalSwitchCommit:false
    property bool headerContextReady: menuOpen && discordSelected && discordReady && discordDocked
        && !appSelector.settingsOpen && !appSelector.phoneOpen && !appSelector.publisherOpen
        && !providerWebOpen && !providerDesktopManaged
    readonly property bool browserHeaderVisible: menuOpen && xSelected && browserHeaderReserve===56
        && xReady && xDocked && browserExactConId>0 && !headerBusy
        && !appSelector.settingsOpen && !appSelector.phoneOpen && !appSelector.publisherOpen
    readonly property bool desktopHeaderVisible: menuOpen && providerDesktopManaged && desktopHeaderReserve===56
        && desktopReady && desktopDocked && desktopExactConId>0 && !headerBusy
        && !appSelector.settingsOpen && !appSelector.phoneOpen && !appSelector.publisherOpen
    readonly property bool externalHeaderVisible: (headerContextReady && headerOwner.layout.state === "V2") || browserHeaderVisible || desktopHeaderVisible
    readonly property string tomographExternalHeaderPhase: headerOwner.phase
    readonly property bool headerBusy: !headerOwner.maySwitch
    onHeaderContextReadyChanged: {
        if (!headerContextReady) {
            if (!menuOpen && headerBusy) return;
            headerAttempted = false;
            externalHeaderStatus = "";
            if (headerBusy) headerOwner.invalidate("external context changed");
        }
    }

    function afterHeader(action) {
        if (!headerBusy) return false;
        if (headerOwner.phase === "HOLD") return true;
        if (deferredHeaderAction === null) deferredHeaderAction = action;
        headerOwner.leave();
        return true;
    }

    function requestSocialClose() {
        if (afterHeader(function() { messagingWindow.requestSocialClose(); })) return;
        if (externalClosePending) {
            if (externalClosePending.nextIndex!==undefined)
                externalClosePending=Object.assign({},externalClosePending,{nextIndex:undefined});
            if (!externalClosePending.timedOut) return;
            const pending=externalClosePending;
            externalClosePending=Object.assign({},pending,{timedOut:false});
            externalCloseDeadline.restart();
            hideClosingGuest(pending);
            requestGroupGeometry();
            return;
        }
        const guest=currentExternalGuestId();
        if (guest>0) {
            // Keep the backing mapped until the exact selected guest is no
            // longer visible in a fresh compositor tree. No process kill.
            externalClosePending={guestId:guest,kind:discordSelected?"discord":xSelected?"browser":"desktop",timedOut:false};
            externalCloseDeadline.restart();
            hideClosingGuest(externalClosePending);
            requestGroupGeometry();
            return;
        }
        completeExternalClose();
    }
    function currentExternalGuestId(){return discordSelected ? discordWindowConId : xSelected ? browserExactConId : providerDesktopManaged ? desktopExactConId : 0;}
    function stageExternalSwitch(index,retainSelectorFocus) {
        const guest=currentExternalGuestId();
        // Direct external destinations wait for old exact guest disappearance.
        // Local companion/Phone navigation keeps its existing owner path.
        if(!menuOpen || guest<=0 || index===activeAppIndex || externalSwitchCommit
                || !(index===1 || (index>=3&&index<=13) || (index>=16&&index<=25))) return false;
        externalClosePending={guestId:guest,kind:discordSelected?"discord":xSelected?"browser":"desktop",timedOut:false,nextIndex:index,retainSelectorFocus:retainSelectorFocus};
        externalCloseDeadline.restart();hideClosingGuest(externalClosePending);requestGroupGeometry();return true;
    }
    function hideClosingGuest(pending) {
        if (pending.kind==="discord") { hideDiscord(); return; }
        if (pending.kind==="desktop") {
            desktopDocked=false;
            sendGeometryHelper({op:"hideExactDesktop",desktopConId:pending.guestId});
            return;
        }
        xRaiseDelay.stop(); xDocked=false;
        sendGeometryHelper({op:"hideExactBrowser",browserConId:pending.guestId});
    }
    function completeExternalClose() {
        externalCloseDeadline.stop();
        const pending=externalClosePending;
        externalClosePending=null;
        if(pending && Number.isInteger(pending.nextIndex)) {
            externalSwitchCommit=true;
            activateApp(pending.nextIndex,pending.retainSelectorFocus);
            externalSwitchCommit=false;
            return;
        }
        externalCloseCommit=true;
        menuOpen=false;
        externalCloseCommit=false;
    }
    Timer { id:externalCloseDeadline; interval:2500; repeat:false
        onTriggered:{ if (messagingWindow.externalClosePending)
            messagingWindow.externalClosePending=Object.assign({},messagingWindow.externalClosePending,{timedOut:true});
            messagingWindow.externalHeaderStatus="CLOSE // WINDOW STILL VISIBLE"; } }


    function maybeStartExternalHeader(payload) {
        if (!discordSelected) return;
        if (!externalHeaderEnabled) {
            externalHeaderStatus = "HEADER // DISABLED";
            return;
        }
        if (headerAttempted || headerBusy) return;
        if (!headerContextReady) {
            externalHeaderStatus = "HEADER // WAITING FOR DOCK";
            return;
        }
        if (payload.ownedLegacyState !== "OWNED") {
            const reason = payload.ownedLegacyReason;
            externalHeaderStatus = reason === "COMPOSITOR_UNSUPPORTED" ? "HEADER // UPDATE SWAYPX"
                : reason === "XDG_REQUIRED" ? "HEADER // WAYLAND REQUIRED"
                : reason === "SLOT_TOO_SMALL" ? "HEADER // ENLARGE WINDOW"
                : reason === "LEGACY_PAIR" ? "HEADER // REOPEN DISCORD"
                : payload.ownedLegacyState === "HOLD" ? "HEADER // OWNERSHIP HOLD"
                : "HEADER // WAITING FOR OWNER";
            return;
        }
        const h=payload.social, g=payload.discord;
        if (!h || !g || g.conId!==discordWindowConId || discordGap!==0) {
            externalHeaderStatus = "HEADER // WAITING FOR PAIR";
            return;
        }
        const s={open:true,external:true,epoch:1,requestId:++headerRequest,
            hostId:h.conId,guestId:g.conId,hostVisible:h.visible,guestVisible:g.visible,
            hostShell:h.shell,guestShell:g.shell,rail:appSelectorWidth,inset:discordInset,
            host:h.rect,guest:g.rect,requested:false,ack:null};
        if (HeaderPolicy.layout(s).state!=="V1" || !HeaderPolicy.project(s.host,s.rail,s.inset,56)) {
            externalHeaderStatus = "HEADER // WAITING FOR GEOMETRY";
            return;
        }
        headerAttempted=true;
        externalHeaderStatus = "HEADER // CONNECTING";
        discordRaiseDelay.stop();
        if (!headerOwner.begin(s)) {
            headerAttempted=false;
            externalHeaderStatus = "HEADER // WAITING FOR GEOMETRY";
        }
    }

    SocialExternalHeaderOwner {
        id: headerOwner
        deadlineMs: 3000
        receiptLeaseMs: 800
        onOperationRequested: function(op,e) {
            if (!messagingWindow.sendGeometryHelper({op:"headerOwner",operation:op,envelope:e}))
                invalidate("helper unavailable");
        }
        onRecoveryRequired: function(reason) {
            console.warn("SOCIAL HEADER HOLD: "+reason);
            messagingWindow.externalHeaderStatus = "HEADER // HOLD";
            messagingWindow.deferredHeaderAction=null;
        }
        onPhaseChanged: {
            if (phase==="ACTIVE") messagingWindow.externalHeaderStatus = "";
            if (phase==="IDLE" && messagingWindow.deferredHeaderAction!==null) {
                const action=messagingWindow.deferredHeaderAction;
                messagingWindow.deferredHeaderAction=null;
                Qt.callLater(action);
            }
        }
    }
    Timer {
        interval: 150
        repeat: true
        running: headerOwner.phase==="ACTIVE"
        onTriggered: headerOwner.requestHeartbeat()
    }
    // Tab navigation belongs to the Social selector, not the external
    // Discord window. Only set while a keyboard Main Mode transition opens it.
    property bool restoreSelectorAfterDiscordShow: false
    // Sway-native activation should dock an already focused Vesktop, not
    // spawn a second instance or hide it during Social's open reset.
    property bool discordExternalActivationPending: false
    property bool restoreSelectorAfterXShow: false
    property string xError: ""

    property int focusZone: 0

    readonly property int appZone: 0
    readonly property int contactZone: 1
    readonly property int chatZone: 2

    // selectedIndex is only the selector highlight / keyboard cursor.
    // activeAppIndex is the app that is actually open.
    property int activeAppIndex: 0

    // Passive Sway evidence for app windows that still exist behind Social.
    // It is UI status only: no provider launches, focus changes or geometry
    // commands are permitted based on these IDs. No guessed login status.
    property var openProviderServiceIds: []

    function updateOpenProviderServiceIds(payload) {
        var present = [];
        var discord = payload.discord;
        if (discord && discord.kind === "main"
                && (discord.visible || discord.scratchpadState === "fresh"))
            present.push("discord");

        var sites = Array.isArray(payload.openBrowserSites)
                    ? payload.openBrowserSites : [];
        for (var i = 0; i < sites.length; ++i) {
            // The three opt-in browser fallbacks keep the canonical rail IDs.
            var serviceId = sites[i] === "whatsappweb" ? "whatsapp"
                          : sites[i] === "messengerweb" ? "messenger"
                          : sites[i] === "linechrome" ? "line"
                          : sites[i];
            if (typeof serviceId === "string"
                    && present.indexOf(serviceId) === -1)
                present.push(serviceId);
        }
        present.sort();
        // The helper samples every 8ms while Social is open. Do not redraw
        // the rail when the same set of observed windows is reported again.
        if (present.length === openProviderServiceIds.length
                && present.every(function(id, i) {
                    return id === openProviderServiceIds[i];
                }))
            return;
        openProviderServiceIds = present;
    }

    // Private Telegram sessions are opt-in for this Quickshell run. Never
    // migrate, copy or assign the existing shared personal.session to an ID.
    property bool telegramIsolationEnabled: false
    property string telegramActiveIdentityId: ""
    readonly property bool telegramScopeChangeAllowed:
        !messageRouter.telegramBackend.loginInProgress
        && !messageRouter.telegramBackend.sending
        && !messageRouter.telegramBackend.appKeyStatusBusy

    // Read-only status to the CPU++ Connections view. No credentials, provider
    // detail text, identity names or session-file paths cross this boundary.
    readonly property var telegramConnectionObservation: ({
        nativeSelected: messagingWindow.activeAppIndex === 2,
        adapterActive: messageRouter.telegramBackend.active,
        backendMode: messageRouter.telegramBackend.backendMode,
        privateMode: messagingWindow.telegramIsolationEnabled,
        scopeMatches: messagingWindow.telegramIsolationEnabled
            ? (messagingWindow.telegramActiveIdentityId !== ""
               && messagingWindow.telegramActiveIdentityId
                  === appSelector.identitySnapshot.activeId
               && messageRouter.telegramBackend.identityId
                  === messagingWindow.telegramActiveIdentityId)
            : messageRouter.telegramBackend.identityId === "",
        loginInProgress: messageRouter.telegramBackend.loginInProgress,
        operationBusy: messageRouter.telegramBackend.sending
            || messageRouter.telegramBackend.appKeyStatusBusy
    })

    // The universal / identity app-key editor is hosted in the existing
    // Telegram chat pane, not an external browser, terminal or new window.
    // Scope is cleared when Telegram or the Social widget is left.
    property bool telegramAppKeyEditorOpen: false
    property string telegramAppKeyEditorIdentityId: ""
    onActiveAppIndexChanged: {
        if (activeAppIndex !== 2) {
            telegramAppKeyEditorOpen = false;
            telegramAppKeyEditorIdentityId = "";
        }
    }

    // Leave a 1 px cyan shell visible around Vesktop.
    property int discordInset: 1

    readonly property bool nativeChatSelected: activeAppIndex === 0 || activeAppIndex === 2
    readonly property bool discordSelected: activeAppIndex === 1
    readonly property bool providerAccessSelected:
        activeAppIndex === 14 || activeAppIndex === 15 ||
        (activeAppIndex >= 26 && activeAppIndex <= 31)
    property bool providerWebOpen: false
    // Only a direct Dock click manages a provider window. Never attach on
    // mere selection, login status, or account-manager identity switch.
    property bool providerDesktopManaged: false
    property string providerDesktopService: ""
    property int desktopExactConId:0
    property int desktopExactPid:0
    property bool desktopReady:false
    property bool desktopDocked:false
    property double ignoreDesktopGeometryUntil:0
    property int desktopHeaderReserve:0
    onProviderDesktopManagedChanged: updateGeometryHelperMode()
    onDesktopReadyChanged:updateGeometryHelperMode()
    onDesktopDockedChanged:updateGeometryHelperMode()
    // xSelected retains the existing external-browser focus contract.
    readonly property bool xSelected: (activeAppIndex >= 3 && activeAppIndex <= 13) || (activeAppIndex >= 16 && activeAppIndex <= 25)
        || ((activeAppIndex === 14 || activeAppIndex === 15 || activeAppIndex === 28) && providerWebOpen)
    readonly property string browserSite:
        activeAppIndex === 14 && providerWebOpen ? "whatsappweb" :
        activeAppIndex === 15 && providerWebOpen ? "messengerweb" :
        activeAppIndex === 28 && providerWebOpen ? "linechrome" :
        activeAppIndex === 4 ? "instagram" :
        activeAppIndex === 5 ? "facebook" :
        activeAppIndex === 6 ? "reddit" :
        activeAppIndex === 7 ? "threads" :
        activeAppIndex === 8 ? "pinterest" :
        activeAppIndex === 9 ? "truthsocial" :
        activeAppIndex === 10 ? "bluesky" :
        activeAppIndex === 11 ? "tumblr" :
        activeAppIndex === 12 ? "tiktok" :
        activeAppIndex === 13 ? "snapchat" :
        activeAppIndex === 16 ? "linkedin" :
        activeAppIndex === 17 ? "mastodon" :
        activeAppIndex === 18 ? "nextdoor" :
        activeAppIndex === 19 ? "steamchat" :
        activeAppIndex === 20 ? "element" :
        activeAppIndex === 21 ? "groupme" :
        activeAppIndex === 22 ? "lemon8" :
        activeAppIndex === 23 ? "quora" :
        activeAppIndex === 24 ? "pixelfed" :
        activeAppIndex === 25 ? "zalo" : "x"
    readonly property bool externalSelected: discordSelected || xSelected || providerDesktopManaged
    onBrowserSiteChanged: {
        browserExactConId = 0;
        scopedBrowserConId = 0;
        updateGeometryHelperMode();
    }

    onDiscordSelectedChanged: updateGeometryHelperMode()

    // Launch and host mapping may overlap. Exact docking still waits for
    // the admitted Social rectangle; it must never adopt a transient guest.
    onSocialReadyChanged: {
        if (socialReady && menuOpen && discordSelected && !discordReady)
            continueDiscordDock();
        else if(socialReady && menuOpen && xSelected && !xReady && !xShowProcess.running)
            showX();
    }
    onDiscordReadyChanged: updateGeometryHelperMode()
    onDiscordDockedChanged: {
        updateGeometryHelperMode();
        if (!discordDocked || !menuOpen || !discordSelected)
            return;

        // Keyboard Main-Mode switching keeps the selector focused; direct
        // Discord activation lets Vesktop own focus after the verified dock.
        if (restoreSelectorAfterDiscordShow) {
            restoreSelectorAfterDiscordShow = false;
            focusZone = appZone;
            syncSocialGeometry(true);
            Qt.callLater(function() {
                if (menuOpen && discordSelected)
                    focusAppSelector();
            });
        } else {
            discordRaiseDelay.restart();
        }
    }
    onXSelectedChanged: updateGeometryHelperMode()
    onXReadyChanged: updateGeometryHelperMode()
    onXDockedChanged: {
        updateGeometryHelperMode();
        if(xDocked && menuOpen && xSelected && restoreSelectorAfterXShow){
            restoreSelectorAfterXShow=false; focusZone=appZone;
            syncSocialGeometry(true);
            Qt.callLater(function(){if(menuOpen&&xSelected&&xDocked)focusAppSelector();});
        }
    }

    // ============================================================
    // SHARED GEOMETRY
    // ============================================================
    //
    // There is ONE geometry state for the whole social unit.
    //
    // Sessions / Telegram:
    //   the FloatingWindow can be Mod-moved/resized and updates these values.
    //
    // Discord:
    //   Discord can be Mod-moved/resized and updates these same values, while
    //   the social FloatingWindow follows behind it. Moving/resizing the social
    //   window also updates the same state and Discord follows.

    property int defaultPanelWidth: 1210
    // The Notification window's VISIBLE frame is inset by 8px on both
    // ends. Social's FloatingWindow has no comparable visible-frame inset:
    // size it to that actual frame, not to Notifications' outer window.
    property var notificationsReference: null
    readonly property int notificationsFrameInset:
        notificationsReference ? notificationsReference.frameInset : 8
    readonly property int notificationsBottomMargin:
        notificationsReference ? notificationsReference.panelBottomMargin : 5
    property int defaultPanelHeight: Math.max(
        minimumSharedHeight,
        notificationsReference
        ? Math.round(notificationsReference.height) - 2 * notificationsFrameInset
        : (screen ? Math.round(screen.height) : 1360)
          - notificationsBottomMargin - 2 * notificationsFrameInset
    )

    property int sharedPanelWidth: defaultPanelWidth
    property int sharedPanelHeight: defaultPanelHeight

    property int sharedPanelX: 0
    property int sharedPanelY: 0

    property bool sharedPositionReady: false
    property bool socialReady: false
    property bool discordReady: false
    // Only after initial Social-owned placement may Vesktop lead $mod moves.
    property bool discordDocked: false
    property bool discordConfigured: false
    // Splash and main are separate BrowserWindows upstream. A container-id
    // replacement must restart the docking handshake before that window can
    // influence shared Social geometry.
    property int discordWindowConId: 0
    property bool xReady: false
    // A new browser must fit the Social slot before leading geometry.
    property bool xDocked: false
    property bool xConfigured: false
    property int browserExactConId: 0
    readonly property int browserHeaderReserve: xSelected && externalHeaderEnabled
        && !appSelector.settingsOpen && !appSelector.phoneOpen && !appSelector.publisherOpen ? 56 : 0
    onBrowserHeaderReserveChanged: {
        xDocked=false; xConfigured=false;
        updateGeometryHelperMode();
        if (menuOpen && xSelected && xReady) syncXGeometry(false);
    }

    // Session-only opt-in. Never treat the layout ID or stored account
    // nickname as a login token. The active scope is set only after the
    // identity store confirms a saved selection.
    property bool browserIsolationEnabled: false
    property string browserActiveIdentityId: ""
    property int scopedBrowserConId: 0
    property var browserWindowInspection: ({
        windowState: "NOT_CHECKED", authentication: "UNKNOWN"
    })
    property string browserWindowInspectionServiceId: ""
    property string browserWindowInspectionIdentityId: ""
    property bool browserWindowInspectionBusy: false
    property bool browserConnectionNavigationPending: false

    function clearBrowserWindowInspection() {
        browserWindowInspection = ({
            windowState: "NOT_CHECKED", authentication: "UNKNOWN"
        });
        browserWindowInspectionServiceId = "";
        browserWindowInspectionIdentityId = "";
        // A currently running read-only process may finish; its result
        // is dropped by the request/identity guard in onExited.
    }

    function browserAccountServiceIndex(serviceId, identityId) {
        var snap = appSelector.identitySnapshot;
        if (!menuOpen || !appSelector.settingsOpen
                || !browserIsolationEnabled || !snap.writable
                || !validBrowserIdentity(identityId)
                || identityId !== snap.activeId
                || identityId !== browserActiveIdentityId
                || appSelector.accountSelectedServiceId !== serviceId
                || !appSelector.browserAccountServiceSupported(serviceId))
            return -1;
        var choices = snap.appChoices || [];
        for (var i = 0; i < choices.length; i++) {
            if (choices[i].id === serviceId) {
                var index = Number(choices[i].serviceIndex);
                if (Number.isInteger(index)
                        && ((index >= 3 && index <= 13)
                            || (index >= 16 && index <= 25)))
                    return index;
            }
        }
        return -1;
    }

    function inspectBrowserAccountWindow(serviceId, identityId) {
        if (browserAccountServiceIndex(serviceId, identityId) < 0
                || browserWindowInspectProcess.running
                || xShowProcess.running || xScopedHideProcess.running)
            return false;
        browserWindowInspection = ({
            windowState: "NOT_CHECKED", authentication: "UNKNOWN"
        });
        browserWindowInspectionServiceId = serviceId;
        browserWindowInspectionIdentityId = identityId;
        browserWindowInspectionBusy = true;
        browserWindowInspectProcess.readOutput = "";
        browserWindowInspectProcess.requestSite = serviceId;
        browserWindowInspectProcess.requestIdentity = identityId;
        browserWindowInspectProcess.exec([
            "python3", Quickshell.shellPath("widgets/messanger/XBrowser.py"),
            "inspect", serviceId, "--identity", identityId
        ]);
        return true;
    }

    function openBrowserAccountSignIn(serviceId, identityId) {
        var index = browserAccountServiceIndex(serviceId, identityId);
        if (index < 0 || xShowProcess.running || xScopedHideProcess.running
                || browserWindowInspectProcess.running)
            return false;
        clearBrowserWindowInspection();
        browserConnectionNavigationPending = true;
        // Prevent the old selected browser from being opened once on closing
        // Settings, before activateApp switches to the requested service.
        appSelector.settingsOpen = false;
        activateApp(index);
        browserConnectionNavigationPending = false;
        return true;
    }
    // Recheck the EXISTING Social Telegram adapter only; no second client,
    // new login, session switch or credential is created by CPU++.
    function recheckTelegramFromConnections() {
        const adapter = messageRouter.telegramBackend;
        const state = telegramConnectionObservation;
        if (activeAppIndex !== 2 || !adapter.active || !adapter.scopeValid
                || !state.scopeMatches || adapter.loginInProgress
                || adapter.sending || adapter.appKeyStatusBusy
                || adapter.backendMode === "PROBING")
            return false;
        adapter.probe();
        return adapter.backendMode === "PROBING";
    }

    // CPU++ can open the SAME native Telegram pane. Social keeps ownership
    // of the current shared/private identity scope, process and login wizard.
    // This is navigation + the existing provider health probe, NOT pairing.
    function openTelegramFromConnections() {
        if (afterHeader(function() { messagingWindow.openTelegramFromConnections(); })) return false;
        if (browserConnectionNavigationPending)
            return false;
        menuOpen = true;
        appSelector.settingsOpen = false;
        activateApp(2, false);
        return activeAppIndex === 2;
    }

    // Opening the Telegram pane is explicit. Private login is separately
    // authorized per selected identity, never inferred from an account note.
    function openSharedTelegram() {
        var snap = appSelector.identitySnapshot;
        if (!menuOpen || !appSelector.settingsOpen || !snap.writable
                || appSelector.accountSelectedServiceId !== "telegram"
                || appSelector.accountEditorIdentityId !== snap.activeId
                || browserConnectionNavigationPending)
            return false;
        // Closing Settings must not reopen an old Chromium site before the
        // Telegram adapter becomes active and performs its own health probe.
        browserConnectionNavigationPending = true;
        appSelector.settingsOpen = false;
        activateApp(2);
        browserConnectionNavigationPending = false;
        return true;
    }

    function openTelegramAppKeyEditor(keyScope) {
        var snap = appSelector.identitySnapshot;
        if (!menuOpen || !appSelector.settingsOpen || !snap.writable
                || appSelector.accountSelectedServiceId !== "telegram"
                || appSelector.accountEditorIdentityId !== snap.activeId
                || messageRouter.telegramBackend.loginInProgress
                || browserConnectionNavigationPending)
            return false;
        if (keyScope !== "universal" && keyScope !== "identity")
            return false;
        if (keyScope === "identity" && !validBrowserIdentity(snap.activeId))
            return false;
        // This editor configures only application keys. Private session
        // selection is a separate opt-in; keys do not authorize an account.
        telegramAppKeyEditorIdentityId =
            keyScope === "identity" ? snap.activeId : "";
        telegramAppKeyEditorOpen = true;
        browserConnectionNavigationPending = true;
        appSelector.settingsOpen = false;
        activateApp(2);
        browserConnectionNavigationPending = false;
        return true;
    }

    function closeTelegramAppKeyEditor() {
        if (messageRouter.telegramBackend.loginInProgress)
            return;
        telegramAppKeyEditorOpen = false;
        telegramAppKeyEditorIdentityId = "";
    }

    function invalidateTelegramKeyEditorScope() {
        if (telegramAppKeyEditorOpen
                && telegramAppKeyEditorIdentityId !== ""
                && appSelector.identitySnapshot.activeId
                   !== telegramAppKeyEditorIdentityId) {
            telegramAppKeyEditorOpen = false;
            telegramAppKeyEditorIdentityId = "";
            // Prevent a stale identity editor from retaining a verification
            // process or secret inputs after another identity is selected.
            messageRouter.telegramBackend.cancelLogin();
        }
    }

    function toggleTelegramIsolation() {
        var snap = appSelector.identitySnapshot;
        if (!menuOpen || !appSelector.settingsOpen || !snap.writable
                || !validBrowserIdentity(snap.activeId)
                || !telegramScopeChangeAllowed)
            return false;
        contactList.clearSelection();
        if (telegramIsolationEnabled) {
            telegramIsolationEnabled = false;
            telegramActiveIdentityId = "";
        } else {
            telegramActiveIdentityId = snap.activeId;
            telegramIsolationEnabled = true;
        }
        // The adapter performs only a scoped health check here. It NEVER
        // pairs a new account, reuses a legacy session or signs anyone in.
        return true;
    }

    function reconcilePersistedTelegramIdentity() {
        if (!telegramIsolationEnabled)
            return;
        var snap = appSelector.identitySnapshot;
        if (!snap.writable || !validBrowserIdentity(snap.activeId)
                || snap.activeId === telegramActiveIdentityId)
            return;
        contactList.clearSelection();
        telegramActiveIdentityId = snap.activeId;
    }

    function recheckSharedTelegram() {
        var snap = appSelector.identitySnapshot;
        if (!menuOpen || !appSelector.settingsOpen || !snap.writable
                || appSelector.accountSelectedServiceId !== "telegram"
                || appSelector.accountEditorIdentityId !== snap.activeId
                || activeAppIndex !== 2
                || !messageRouter.telegramBackend.active
                || messageRouter.telegramBackend.loginInProgress
                || messageRouter.telegramBackend.backendMode === "PROBING")
            return false;
        // Health checks only the currently selected shared/private session;
        // they never prove browser authentication or another identity's login.
        messageRouter.telegramBackend.probe();
        return true;
    }
    onBrowserActiveIdentityIdChanged: {
        browserExactConId=0; xReady=false; xDocked=false; xConfigured=false;
        updateGeometryHelperMode();
    }

    function selectedBrowserScopeId() {
        return browserIsolationEnabled && xSelected
               ? browserActiveIdentityId : "";
    }

    function validBrowserIdentity(id) {
        return /^identity-[1-9][0-9]{0,8}$/.test(String(id || ""));
    }

    function hideScopedIdentity(id) {
        if (!validBrowserIdentity(id))
            return;
        if (xScopedHideProcess.running)
            xScopedHideProcess.running = false;
        xScopedHideProcess.exec([
            "python3", Quickshell.shellPath("widgets/messanger/XBrowser.py"),
            "hide", "all", "--identity", id
        ]);
    }

    function toggleBrowserIsolation() {
        clearBrowserWindowInspection();
        var snapshot = appSelector.identitySnapshot;
        if (!snapshot.writable || !validBrowserIdentity(snapshot.activeId)
                || xShowProcess.running)
            return;
        if (browserIsolationEnabled) {
            hideX();
            browserIsolationEnabled = false;
            browserActiveIdentityId = "";
        } else {
            // Existing shared browser windows are hidden; their profiles
            // are not migrated, copied, removed or logged out.
            hideX();
            browserActiveIdentityId = snapshot.activeId;
            browserIsolationEnabled = true;
        }
        scopedBrowserConId = 0;
        xReady = false;
        xDocked = false;
        xConfigured = false;
        updateGeometryHelperMode();
    }

    function reconcilePersistedBrowserIdentity() {
        clearBrowserWindowInspection();
        if (!browserIsolationEnabled)
            return;
        var snapshot = appSelector.identitySnapshot;
        if (!snapshot.writable || !validBrowserIdentity(snapshot.activeId)
                || snapshot.activeId === browserActiveIdentityId)
            return;
        var oldIdentity = browserActiveIdentityId;
        // Discard a prior startup result before moving to the saved identity.
        if (xShowProcess.running)
            xShowProcess.running = false;
        if (validBrowserIdentity(oldIdentity))
            hideScopedIdentity(oldIdentity);
        browserActiveIdentityId = snapshot.activeId;
        scopedBrowserConId = 0;
        xReady = false;
        xDocked = false;
        xConfigured = false;
        updateGeometryHelperMode();
        // Identity selection occurs in Settings. Never reveal the target
        // browser over the editor; open/restore when Settings closes.
        if (menuOpen && xSelected && !appSelector.settingsOpen)
            showX();
    }

    property double ignoreSocialGeometryUntil: 0
    property double ignoreDiscordGeometryUntil: 0
    property double ignoreXGeometryUntil: 0

    property int geometryTolerance: 0

    // Direct Sway IPC sampling rate. The helper now also performs the live
    // follower move itself, so there is no QML round trip in the hot path.
    property int geometryPollIntervalMs: 8

    // Upstream Vesktop's splash BrowserWindow is exactly 300x350. Keep that
    // size centered in the full external-app slot; it is never allowed to
    // become shared geometry authority.
    property int vesktopSplashWidth: 300
    property int vesktopSplashHeight: 350

    implicitWidth: sharedPanelWidth
    implicitHeight: sharedPanelHeight

    // ============================================================
    // DEFAULT POSITION FROM shell.qml
    // ============================================================

    anchors {
        top: false
        bottom: true
        right: true
        left: false
    }

    margins {
        top: 0
        bottom: 80
        right: 10
        left: 0
    }

    exclusiveZone: 0

    color: "transparent"
    surfaceFormat.opaque: false

    // Keep this controller PanelWindow alive permanently, but make it fully
    // click-through. The visible/clickable menu is socialWindow below.
    visible: true
    focusable: false

    mask: Region {
        x: 0
        y: 0
        width: 0
        height: 0
    }

    // ============================================================
    // COLUMN WIDTHS
    // ============================================================

    property int appSelectorWidth: 110
    property int contactListWidth: 200
    property int discordGap: 0

    onAppSelectorWidthChanged: configureGeometryHelper()
    onContactListWidthChanged: configureGeometryHelper()
    onDiscordGapChanged: configureGeometryHelper()
    onDiscordInsetChanged: configureGeometryHelper()

    readonly property int minimumSharedWidth: appSelectorWidth + contactListWidth + 1

    readonly property int minimumSharedHeight: 260

    // ============================================================
    // SWAY / GLOBAL GEOMETRY
    // ============================================================

    property int swayAreaX: 0
    property int swayAreaY: 0
    property int swayAreaWidth: 0
    property int swayAreaHeight: 0
    property bool swayGeometryReady: false

    // shell.qml anchors this controller to the top/right. These values are only
    // used to seed the group the first time; after that the shared X/Y persist
    // and can be changed from Sway move operations. Shift the initial Social
    // position 14px right (7px more than before) without reducing the
    // 1210px window or its resize range. This places the initial right edge
    // 4px beyond the Sway workarea right boundary; the compositor may clamp.
    readonly property int defaultPanelX: swayAreaX + swayAreaWidth - margins.right - defaultPanelWidth + 14

    // Sway's visible workspace rect begins BELOW the reserved top bar/gap.
    // That is the same upper rail the other menus actually open against.
    // Do not use QScreen.geometry.y (the physical output top), which placed
    // Social behind the bar and clipped its header in the live screenshot.
    // The workspace origin already includes the rail offset: no extra inset.
    // Only the default opening Y changes. Manual Sway moves still win.
    readonly property int defaultPanelY: Math.round(swayAreaY)

    readonly property int discordX: sharedPanelX + appSelectorWidth + discordGap + discordInset

    readonly property int discordY: sharedPanelY + discordInset

    readonly property int discordWidth: Math.max(1, sharedPanelWidth - appSelectorWidth - discordGap - (discordInset * 2))

    readonly property int discordHeight: Math.max(1, sharedPanelHeight - (discordInset * 2))
    readonly property int browserY: discordY + browserHeaderReserve
    readonly property int browserHeight: Math.max(1, discordHeight - browserHeaderReserve)

    // ============================================================
    // VISIBLE SOCIAL WINDOW
    // ============================================================
    //
    // This is a NORMAL toplevel window, so Sway's existing floating_modifier
    // gives Sessions / Discord / Telegram the same $mod move/resize behavior.
    // It stays behind Discord; only the AppSelector part accepts clicks while
    // Discord is active, so the right side passes input through to Vesktop.

    FloatingWindow {
        id: socialWindow
        objectName:"socialFloatingSurface"

        title: "QS_SOCIAL_MENU"
        screen: messagingWindow.screen

        width: messagingWindow.sharedPanelWidth
        height: messagingWindow.sharedPanelHeight

        minimumSize: Qt.size(messagingWindow.minimumSharedWidth, messagingWindow.minimumSharedHeight)

        visible: messagingWindow.menuOpen || messagingWindow.headerBusy

        color: "transparent"
        surfaceFormat.opaque: false

        mask: Region {
            x: 0
            y: 0

            // Settings temporarily owns the contact/chat input surface.
            // When closed, external apps retain the original rail mask.
            width: messagingWindow.menuOpen
                   ? ((appSelector.settingsOpen || appSelector.publisherOpen)
                      ? socialWindow.width
                      : (messagingWindow.externalSelected
                         ? messagingWindow.appSelectorWidth : socialWindow.width))
                   : 0

            height: messagingWindow.menuOpen ? socialWindow.height : 0

            Region {
                x: 0; y: 0
                width: messagingWindow.externalHeaderVisible ? socialWindow.width : 0
                height: messagingWindow.externalHeaderVisible ? 56 : 0
                intersection: Intersection.Combine
            }

            // Weather Station's Stage Director pattern: an actual, verified
            // foot actor receives input through ONLY the PHONE bay.
            // No hole until Sway reports matching compositor geometry.
            Region {
                x: messagingWindow.appSelectorWidth + phonePane.stageHoleX
                y: phonePane.stageHoleY
                width: phonePane.stageHoleActive ? phonePane.stageHoleWidth : 0
                height: phonePane.stageHoleActive ? phonePane.stageHoleHeight : 0
                intersection: Intersection.Subtract
            }
        }
    }

    readonly property var nativeSocialSurface:socialWindow
    // The backing receipt is presentation-only. A focused external provider
    // can publish its intended shared rectangle before Social follows it;
    // that prediction must never move the attached hardware.
    property var socialPatchBacking: null
    function observeSocialPatchBacking(node) {
        const rect=node?.rect;
        const valid=node?.visible===true && Number.isSafeInteger(node.conId)
            && node.conId>0 && !!rect
            && [rect.x,rect.y,rect.width,rect.height].every(Number.isFinite)
            && rect.width>0 && rect.height>0;
        if (!valid) {
            if (socialPatchBacking!==null) socialPatchBacking=null;
            return;
        }
        const old=socialPatchBacking;
        if (old && old.conId===node.conId && old.x===rect.x && old.y===rect.y
                && old.width===rect.width && old.height===rect.height)
            return;
        socialPatchBacking={conId:node.conId,x:rect.x,y:rect.y,
            width:rect.width,height:rect.height};
    }
    // The mapped FloatingWindow supplies the actual output, not the
    // controller layer's default screen. Qt's virtual origin is the same
    // logical desktop space as Sway's observed rectangle.
    readonly property var audioPatchScreen: {
        const name=socialWindow.contentItem.Screen.name;
        return Quickshell.screens.find(output=>output.name===name)??null;
    }
    readonly property rect audioPatchFace: {
        const backing=socialPatchBacking, output=audioPatchScreen;
        if (!menuOpen || !socialReady || !sharedPositionReady || !backing || !output)
            return Qt.rect(0,0,0,0);
        const x=backing.x-socialWindow.contentItem.Screen.virtualX;
        const y=backing.y-socialWindow.contentItem.Screen.virtualY;
        if (!Number.isFinite(x)||!Number.isFinite(y)||x>=output.width||y>=output.height
                ||x+backing.width<=0||y+backing.height<=0)
            return Qt.rect(0,0,0,0);
        return Qt.rect(x,y,backing.width,backing.height);
    }

    // ============================================================
    // GEOMETRY HELPERS
    // ============================================================

    // Only the exact native window may start the compositor seat grab. In
    // V2 the same native pair follows either actor; no helper geometry write
    // and no transfer of movement authority to a hidden/unverified guest.
    readonly property bool nativeHeaderMoveReady: menuOpen && socialReady && sharedPositionReady
        && ((messagingContent.nativeChromeActive && !headerBusy && !externalSelected)
            || (externalHeaderVisible && headerContextReady
                && headerOwner.phase === "ACTIVE" && !headerOwner.leaving)
            || browserHeaderVisible || desktopHeaderVisible)
    function requestNativeHeaderMove(){
        if(!nativeHeaderMoveReady)return false;
        const nativeWindow=socialWindow.contentItem.Window.window;
        return !!nativeWindow&&typeof nativeWindow.startSystemMove==="function"&&nativeWindow.startSystemMove()===true;
    }
    function initializeSharedPosition() {
        if (!swayGeometryReady || sharedPositionReady)
            return;

        sharedPanelX = Math.round(defaultPanelX);
        sharedPanelY = Math.round(defaultPanelY);
        sharedPositionReady = true;
    }

    function rectNear(rect, x, y, width, height) {
        if (!rect)
            return false;

        return Math.abs(Number(rect.x) - x) <= geometryTolerance && Math.abs(Number(rect.y) - y) <= geometryTolerance && Math.abs(Number(rect.width) - width) <= geometryTolerance && Math.abs(Number(rect.height) - height) <= geometryTolerance;
    }

    function socialRectNearShared(rect) {
        return rectNear(rect, sharedPanelX, sharedPanelY, sharedPanelWidth, sharedPanelHeight);
    }

    function initialSocialDockAligned(rect) {
        if (!rect)
            return false;
        const tolerance = 2; // Floating-window pixel rounding at startup.
        return Math.abs(Number(rect.x) - sharedPanelX) <= tolerance
            && Math.abs(Number(rect.y) - sharedPanelY) <= tolerance
            && Math.abs(Number(rect.width) - sharedPanelWidth) <= tolerance
            && Math.abs(Number(rect.height) - sharedPanelHeight) <= tolerance;
    }

    function discordRectNearShared(rect) {
        return rectNear(rect, discordX, discordY, discordWidth, discordHeight);
    }

    function initialDiscordDockAligned(rect) {
        // The compositor may round a floating window by a pixel. Require
        // actual placement in the slot, not exact fractional pixel identity.
        if (!rect)
            return false;
        const tolerance = 2;
        return Math.abs(Number(rect.x) - discordX) <= tolerance
            && Math.abs(Number(rect.y) - discordY) <= tolerance
            && Math.abs(Number(rect.width) - discordWidth) <= tolerance
            && Math.abs(Number(rect.height) - discordHeight) <= tolerance;
    }

    function adoptSocialGeometry(rect) {
        if (!rect)
            return;

        sharedPanelX = Math.round(Number(rect.x));
        sharedPanelY = Math.round(Number(rect.y));
        sharedPanelWidth = Math.max(minimumSharedWidth, Math.round(Number(rect.width)));
        sharedPanelHeight = Math.max(minimumSharedHeight, Math.round(Number(rect.height)));
    }

    function adoptDiscordGeometry(rect, extraTop=0) {
        if (!rect)
            return;

        var newDiscordWidth = Math.max(contactListWidth + 1, Math.round(Number(rect.width)));

        sharedPanelX = Math.round(Number(rect.x)) - appSelectorWidth - discordGap - discordInset;

        sharedPanelY = Math.round(Number(rect.y)) - discordInset - extraTop;

        sharedPanelWidth = appSelectorWidth + discordGap + newDiscordWidth + (discordInset * 2);

        sharedPanelHeight = Math.max(minimumSharedHeight, Math.round(Number(rect.height)) + (discordInset * 2) + extraTop);
    }

    function sendGeometryHelper(payload) {
        if (!groupGeometryHelper.running)
            return false;
        if (headerBusy && payload.op!=="headerOwner" && payload.op!=="watch" && payload.op!=="sample")
            return false;

        groupGeometryHelper.write(JSON.stringify(payload) + "\n");

        return true;
    }

    function configureGeometryHelper() {
        sendGeometryHelper({
            op: "config",
            appSelectorWidth: appSelectorWidth,
            contactListWidth: contactListWidth,
            discordGap: discordGap,
            discordInset: discordInset,
            minimumSharedWidth: minimumSharedWidth,
            minimumSharedHeight: minimumSharedHeight
        });
    }

    function updateGeometryHelperMode() {
        sendGeometryHelper({
            op: "mode",
            discordSelected: discordSelected,
            discordReady: discordReady,
            discordDocked: discordDocked,
            xSelected: xSelected,
            xReady: xReady,
            xDocked: xDocked,
            browserSite: browserSite,
            browserExact: true,
            browserConId: browserExactConId,
            browserHeaderReserve: browserHeaderReserve,
            desktopService: providerDesktopManaged ? providerDesktopService : null,
            desktopConId:desktopExactConId, desktopPid:desktopExactPid,
            desktopHeaderReserve:desktopHeaderReserve, desktopReady:desktopReady,desktopDocked:desktopDocked,
            browserIdentityId: selectedBrowserScopeId() || null
        });
    }

    function setGeometryWatch(enabled) {
        sendGeometryHelper({
            op: "watch",
            enabled: enabled
        });
    }

    function requestGroupGeometry() {
        sendGeometryHelper({
            op: "sample"
        });
    }

    function syncHelperWindow(target, x, y, width, height, focusWindow, setupWindow) {
        var payload = {
            op: "sync",
            target: target,
            x: Math.round(x),
            y: Math.round(y),
            width: Math.max(1, Math.round(width)),
            height: Math.max(1, Math.round(height)),
            focus: focusWindow === true,
            setup: setupWindow === true
        };
        if (providerDesktopManaged && (target==="desktop" || target==="social") && desktopExactConId>0)
            payload.desktopConId=desktopExactConId;
        if (xSelected && (target===browserSite || target==="social") && browserExactConId>0) {
            payload.browserConId=browserExactConId;
            payload.browserWindowClass="post-apollo-"+browserSite+(selectedBrowserScopeId()!==""?"-"+selectedBrowserScopeId():"");
        }
        if (selectedBrowserScopeId() !== "" && target === browserSite) {
            // Sway con_id came from the bridge's scoped, exact-class
            // discovery snapshot, never from the account nickname.
            if (scopedBrowserConId <= 0)
                return;
            payload.browserIdentityId = browserActiveIdentityId;
            payload.windowClass = "post-apollo-" + browserSite
                                  + "-" + browserActiveIdentityId;
            payload.conId = scopedBrowserConId;
        }
        sendGeometryHelper(payload);
    }

    function helperCenterDiscord(x, y, width, height, focusWindow) {
        sendGeometryHelper({
            op: "centerDiscord",
            conId: discordWindowConId,
            x: Math.round(x),
            y: Math.round(y),
            width: Math.max(1, Math.round(width)),
            height: Math.max(1, Math.round(height)),
            focus: focusWindow === true
        });
    }

    function helperShowDiscord(focusWindow) {
        return sendGeometryHelper({
            op: "showDiscord",
            focus: focusWindow === true
        });
    }

    function helperHideDiscord() {
        sendGeometryHelper({ op: "hideDiscord" });
    }

    function helperFocusDiscord() {
        sendGeometryHelper({
            op: "focusDiscord"
        });
    }

    function reconcileGroupGeometry(payload) {
        if (!menuOpen || !payload)
            return;

        if (externalClosePending) {
            observeSocialPatchBacking(payload.social);
            if (Array.isArray(payload.visibleExternalIds) && !payload.visibleExternalIds.includes(externalClosePending.guestId))
                completeExternalClose();
            return;
        }
        // Observe real existing background windows, independent of selector
        // cursor movement or active-app docking/focus decisions below.
        updateOpenProviderServiceIds(payload);

        var now = Date.now();
        var socialNode = payload.social;
        // Capture the real backing before any paired/provider early return.
        observeSocialPatchBacking(socialNode);
        var discordNode = payload.discord;
        var socialRect = socialNode ? socialNode.rect : null;
        var discordConId = discordNode ? Number(discordNode.conId || 0) : 0;
        if (headerBusy) {
            if (payload.ownedLegacyState==="HOLD" || !socialNode || !discordNode
                    || !socialNode.visible || !discordNode.visible
                    || discordConId!==discordWindowConId)
                headerOwner.invalidate("native owner context lost");
            else if (socialRect) adoptSocialGeometry(socialRect);
            return;
        }
        maybeStartExternalHeader(payload);
        if (headerBusy) return;

        // Never carry docking authority from one Vesktop BrowserWindow to
        // another. This is the critical splash -> main handoff guard.
        if (discordSelected && discordConId > 0 && discordConId !== discordWindowConId) {
            discordWindowConId = discordConId;
            discordReady = false;
            discordDocked = false;
            discordConfigured = false;
            ignoreDiscordGeometryUntil = 0;
            updateGeometryHelperMode();
        } else if (discordSelected && discordConId === 0 && discordWindowConId !== 0) {
            // Tray-close/unmap is a full authority loss. A later reopen must
            // complete a fresh main-window placement handshake.
            discordWindowConId = 0;
            discordReady = false;
            discordDocked = false;
            discordConfigured = false;
            ignoreDiscordGeometryUntil = 0;
            updateGeometryHelperMode();
        }

        // Hidden scratchpad Vesktop nodes are still discoverable so the helper
        // can target them by con_id, but they do not participate in geometry
        // until the compositor reports the client visible.
        var discordRect = discordNode && discordNode.visible ? discordNode.rect : null;

        // First map/configure the social FloatingWindow at the shared default
        // geometry. Do not adopt Sway's temporary tiled/map geometry.
        if (!socialReady) {
            if (socialRect && initialSocialDockAligned(socialRect)) {
                socialReady = true;
            } else if (now >= ignoreSocialGeometryUntil) {
                syncSocialGeometry(!externalSelected);
            }
        }

        var socialChanged = socialReady && socialRect && now >= ignoreSocialGeometryUntil && !socialRectNearShared(socialRect);

        if (providerDesktopManaged) {
            const node=payload.desktop, host=payload.exactSocial;
            if (payload.ownedLegacyState==="HOLD" || !node || !host || !node.visible || node.serviceId!==providerDesktopService
                    || node.conId!==desktopExactConId || node.pid!==desktopExactPid) {
                desktopReady=false; desktopDocked=false;
                if (socialChanged && payload.ownedLegacyState!=="HOLD") adoptSocialGeometry(socialRect);
                return;
            }
            if(!socialReady) return;
            if(!desktopReady) { desktopReady=true; updateGeometryHelperMode(); }
            if(!desktopDocked) {
                if (rectNear(node.rect,discordX,discordY+desktopHeaderReserve,discordWidth,Math.max(1,discordHeight-desktopHeaderReserve)))
                    desktopDocked=true;
                else if(now>=ignoreDesktopGeometryUntil) syncDesktopGeometry(false);
                return;
            }
            if ((payload.fastLeader==="desktop" || payload.fastLeader==="social") && payload.shared
                    && payload.desktopGeometryContext?.[2]===desktopExactConId && payload.desktopGeometryContext?.[5]===desktopExactPid) {
                adoptSocialGeometry(payload.shared);return;
            }
            if(socialChanged && now>=ignoreDesktopGeometryUntil) {adoptSocialGeometry(socialRect);syncDesktopGeometry(false);}
            return;
        }
        if (xSelected) {
            // X uses the shared external window slot, but its own lifecycle.
            var xNode = payload.exactBrowser?.[browserSite];
            const identity=selectedBrowserScopeId() || null;
            const expectedClass="post-apollo-"+browserSite+(identity?"-"+identity:"");
            const cid=xNode ? Number(xNode.conId||0) : 0;
            if (payload.ownedLegacyState==="HOLD" || !payload.exactSocial || !xNode
                    || xNode.browserIdentityId!==identity || xNode.windowClass!==expectedClass
                    || !Number.isInteger(cid) || cid<=0 || !xNode.visible) {
                xReady=false; xDocked=false; xConfigured=false;
                browserExactConId=0; scopedBrowserConId=0;
                if (socialChanged && payload.ownedLegacyState!=="HOLD") adoptSocialGeometry(socialRect);
                return;
            }
            if (browserExactConId!==cid) {
                browserExactConId=cid;
                scopedBrowserConId=identity?cid:0;
                xReady=false; xDocked=false; xConfigured=false;
                updateGeometryHelperMode();
            }
            var xRect = xNode ? xNode.rect : null;
            if (!xRect) {
                if (socialChanged)
                    adoptSocialGeometry(socialRect);
                return;
            }
            if (!socialReady)
                return;
            if (!xReady) {
                xReady = true;
                syncXGeometry(true);
                return;
            }
            if (!xDocked) {
                // Startup geometry belongs to the new app, not Social.
                // Wait for the existing sync settling interval and verify
                // its actual Sway rectangle before enabling two-way follow.
                if (now < ignoreXGeometryUntil)
                    return;
                if (rectNear(xRect,discordX,browserY,discordWidth,browserHeight))
                    xDocked = true;
                else
                    syncXGeometry(false);
                return;
            }
            if ((payload.fastLeader===browserSite || payload.fastLeader==="social") && payload.shared
                    && payload.browserGeometryContext?.[2]===cid
                    && payload.browserGeometryContext?.[4]===browserHeaderReserve) {
                sharedPanelX = Math.round(Number(payload.shared.x));
                sharedPanelY = Math.round(Number(payload.shared.y));
                sharedPanelWidth = Math.max(minimumSharedWidth, Math.round(Number(payload.shared.width)));
                sharedPanelHeight = Math.max(minimumSharedHeight, Math.round(Number(payload.shared.height)));
                return;
            }
            var xChanged = now >= ignoreXGeometryUntil && !rectNear(xRect,discordX,browserY,discordWidth,browserHeight);
            if (socialChanged && xChanged) {
                if (xNode.focused && (!socialNode || !socialNode.focused)) {
                    adoptDiscordGeometry(xRect,browserHeaderReserve);
                    syncSocialGeometry(false);
                } else {
                    adoptSocialGeometry(socialRect);
                    syncXGeometry(false);
                    xRaiseDelay.restart();
                }
            } else if (xChanged) {
                adoptDiscordGeometry(xRect,browserHeaderReserve);
                syncSocialGeometry(false);
            } else if (socialChanged) {
                adoptSocialGeometry(socialRect);
                syncXGeometry(false);
                xRaiseDelay.restart();
            }
            return;
        }

        // Sessions / Telegram: the normal social window is the thing the user
        // Mod-moves/resizes, so it directly updates the shared geometry.
        if (!discordSelected) {
            if (socialChanged)
                adoptSocialGeometry(socialRect);

            return;
        }

        // The first mapped Social rectangle is authoritative on activation.
        if (!socialReady || !discordRect)
            return;

        // The little Vesktop/Vencord startup window is a guest inside the
        // already-full Discord slot. It is centered, never adopted as geometry.
        if (!discordReady) {
            if (discordLooksLikeStartup(discordNode)) {
                centerDiscordStartup();
                return;
            }

            // The real Discord main BrowserWindow has appeared. The existing
            // Social geometry wins its INITIAL placement/size. It still cannot
            // lead until the compositor reports that exact main window docked.
            discordReady = true;
            syncDiscordGeometry(true);
            return;
        }

        // On every activation Social places Discord first. A scratchpad view
        // can retain its old position; never let that pull Social away.
        if (!discordDocked) {
            // Initial Sway move/resize must settle before Discord can lead.
            if (now < ignoreDiscordGeometryUntil)
                return;
            if (initialDiscordDockAligned(discordRect)) {
                discordDocked = true;
            } else if (now >= ignoreDiscordGeometryUntil) {
                syncDiscordGeometry(false);
            }
            return;
        }

        // A confirmed native Stage Director pair updates both Sway windows
        // before one compositor transaction. Observe the shared outer frame,
        // but NEVER send a second QML/Python follower command during a drag.
        if (payload.ownedLegacyState === "HOLD") {
            // Uncertain ownership: do not send an independent follower.
            return;
        }
        if (payload.nativeStageDirector === true) {
            if (socialChanged)
                adoptSocialGeometry(socialRect);
            return;
        }

        // Only after confirmed docking can focused Discord lead geometry.
        if (payload.fastLeader && payload.shared) {
            sharedPanelX = Math.round(Number(payload.shared.x));
            sharedPanelY = Math.round(Number(payload.shared.y));
            sharedPanelWidth = Math.max(minimumSharedWidth, Math.round(Number(payload.shared.width)));
            sharedPanelHeight = Math.max(minimumSharedHeight, Math.round(Number(payload.shared.height)));

            return;
        }

        var discordChanged = now >= ignoreDiscordGeometryUntil && !discordRectNearShared(discordRect);

        if (!socialChanged && !discordChanged)
            return;

        // If both differ in the same compositor snapshot, use the focused one
        // as the user's active resize/move source.
        if (socialChanged && discordChanged) {
            if (discordNode.focused && !socialNode.focused) {
                adoptDiscordGeometry(discordRect);
                syncSocialGeometry(false);
            } else {
                adoptSocialGeometry(socialRect);
                syncDiscordGeometry(false);
                discordRaiseDelay.restart();
            }
            return;
        }

        if (discordChanged) {
            adoptDiscordGeometry(discordRect);
            syncSocialGeometry(false);
            return;
        }

        if (socialChanged) {
            adoptSocialGeometry(socialRect);
            syncDiscordGeometry(false);
            discordRaiseDelay.restart();
        }
    }

    function discordLooksLikeStartup(node) {
        return !!node && !discordReady && String(node.kind || "") === "splash";
    }

    function centerDiscordStartup() {
        if (!sharedPositionReady)
            return;

        var x = Math.round(discordX + Math.max(0, discordWidth - vesktopSplashWidth) / 2);
        var y = Math.round(discordY + Math.max(0, discordHeight - vesktopSplashHeight) / 2);

        // The splash is a fixed provider-owned loading surface. Force its
        // upstream nominal size and center it; never adopt or enlarge it.
        ignoreDiscordGeometryUntil = Date.now() + 180;

        const focus = restoreSelectorAfterDiscordShow !== true
            && discordWindowConId > 0 && discordRaisedSplashConId !== discordWindowConId;
        if (focus) discordRaisedSplashConId = discordWindowConId;
        helperCenterDiscord(x, y, vesktopSplashWidth, vesktopSplashHeight, focus);
    }

    function syncSocialGeometry(focusWindow) {
        if (!menuOpen || !sharedPositionReady)
            return;

        ignoreSocialGeometryUntil = Date.now() + 80;

        // Only repeat the floating/border setup while the social window is
        // still being mapped into its initial shared geometry. During live
        // following we send ONLY the newest geometry, so stale moves do not
        // queue behind the cursor.
        syncHelperWindow("social", sharedPanelX, sharedPanelY, sharedPanelWidth, sharedPanelHeight, focusWindow, !socialReady);
    }

    function syncDiscordGeometry(focusWindow) {
        if (!menuOpen || !discordSelected || !discordReady || !sharedPositionReady) {
            return;
        }

        ignoreDiscordGeometryUntil = Date.now() + 280;

        syncHelperWindow("discord", discordX, discordY, discordWidth, discordHeight, focusWindow, !discordConfigured);

        discordConfigured = true;
    }

    function syncDesktopGeometry(focusWindow) {
        if(!menuOpen || !providerDesktopManaged || !desktopReady || !sharedPositionReady) return;
        ignoreDesktopGeometryUntil=Date.now()+280;
        syncHelperWindow("desktop",discordX,discordY+desktopHeaderReserve,discordWidth,
            Math.max(1,discordHeight-desktopHeaderReserve),focusWindow,false);
    }
    function syncXGeometry(focusWindow) {
        if (!menuOpen || !xSelected || !xReady || !sharedPositionReady)
            return;

        ignoreXGeometryUntil = Date.now() + 280;
        // Existing discord* values describe the shared external-app slot.
        syncHelperWindow(browserSite, discordX, browserY, discordWidth,
                         browserHeight, focusWindow, !xConfigured);
        xConfigured = true;
    }

    function raiseX() {
        if (!menuOpen || externalClosePending || !xSelected || !xReady || appSelector.settingsOpen
                || appSelector.publisherOpen)
            return;
        sendGeometryHelper({ op: "focusX" });
    }

    function raiseDiscord() {
        if (!menuOpen || !discordSelected || !discordReady || appSelector.settingsOpen
                || appSelector.publisherOpen)
            return;

        helperFocusDiscord();
    }

    function refreshSwayGeometry() {
        if (swayGeometryProcess.running)
            swayGeometryProcess.running = false;

        swayGeometryProcess.exec(["swaymsg", "-r", "-t", "get_workspaces"]);
    }

    // ============================================================
    // DISCORD LIFECYCLE
    // ============================================================

    // Mode navigation never changes the selected phone grant/profile, nor
    // infers a conversation from notification text or display metadata.
    function openPhoneFromNotification() {
        if (afterHeader(function() { messagingWindow.openPhoneFromNotification(); }))
            return false;
        if (!menuOpen)
            menuOpen = true;
        // Retire the external actor through its normal owner before making
        // the Phone companion visible. In particular the external input mask
        // must not leave only the left app rail clickable.
        if (externalSelected)
            activateApp(0, false);
        appSelector.settingsOpen = false;
        appSelector.publisherOpen = false;
        phonePane.selectedSection = "MESSAGES";
        appSelector.phoneOpen = true;
        focusAppSelector();
        socialWindow.requestActivate();
        return appSelector.phoneOpen;
    }

    function openDiscordFromTray() {
        if (!menuOpen)
            menuOpen = true;

        // Finish the synchronous menu-open reset, not the compositor map.
        // Repeated notification/tray clicks while starting are not launches.
        Qt.callLater(function () {
            if (!messagingWindow.menuOpen) return;
            if (messagingWindow.discordSelected
                    && !appSelector.phoneOpen && !appSelector.settingsOpen
                    && !appSelector.publisherOpen) {
                if (messagingWindow.discordReady) messagingWindow.raiseDiscord();
                else messagingWindow.showDiscord();
                return;
            }
            messagingWindow.activateApp(1);
        });
    }

    function openDiscordFromExternal(conId) {
        // Only the event bridge can request this path. The bridge verifies
        // the exact focused Sway main-window con_id before emitting it.
        if (!Number.isInteger(conId) || conId <= 0)
            return;
        if (menuOpen && discordSelected)
            return;
        discordExternalActivationPending = true;
        if (!menuOpen)
            menuOpen = true;
        Qt.callLater(function () {
            if (messagingWindow.menuOpen)
                messagingWindow.activateApp(1);
            else
                messagingWindow.discordExternalActivationPending = false;
        });
    }

    property bool discordActivationStarted: false
    property bool discordDockRequestSent: false
    property int discordRaisedSplashConId: 0

    function showDiscord() {
        if (!menuOpen || !discordSelected)
            return;
        if (discordActivationStarted) {
            continueDiscordDock();
            return;
        }
        discordActivationStarted = true;
        discordDockRequestSent = false;
        discordRaisedSplashConId = 0;
        discordReady = false;
        discordDocked = false;
        discordConfigured = false;
        discordWindowConId = 0;
        ignoreDiscordGeometryUntil = 0;

        if (!swayGeometryReady && !swayGeometryProcess.running)
            refreshSwayGeometry();

        // Request exact docking immediately when the host is already ready.
        // Otherwise start the provider now, and arm geometry only after the
        // compositor acknowledges Social's intended rectangle.
        continueDiscordDock();
        var externallyActivated = discordExternalActivationPending;
        discordExternalActivationPending = false;
        if (!externallyActivated && !discordLaunchProcess.running) {
            discordLaunchProcess.exec([
                "bash", "-lc",
                "setsid -f flatpak run dev.vencord.Vesktop >/dev/null 2>&1"
            ]);
        }
        Qt.callLater(function () {
            if (messagingWindow.menuOpen && messagingWindow.discordSelected)
                messagingWindow.requestGroupGeometry();
        });
    }

    function continueDiscordDock() {
        if (!menuOpen || !discordSelected || !discordActivationStarted
                || !socialReady || discordDockRequestSent)
            return;
        discordDockRequestSent = helperShowDiscord(restoreSelectorAfterDiscordShow !== true);
    }

    function hideDiscord() {
        if (afterHeader(function() { messagingWindow.hideDiscord(); })) return;
        restoreSelectorAfterDiscordShow = false;
        discordActivationStarted = false;
        discordDockRequestSent = false;
        discordRaiseDelay.stop();
        discordReady = false;
        discordDocked = false;
        discordConfigured = false;
        discordWindowConId = 0;
        ignoreDiscordGeometryUntil = 0;

        helperHideDiscord();
    }

    // ============================================================
    // X APP LIFECYCLE
    // ============================================================

    function showX() {
        if (!menuOpen || !xSelected)
            return;
        // The browser is a real floating guest; admit the mapped backing
        // before opening it, so a late host focus cannot bury first paint.
        if (!socialReady || !sharedPositionReady) { if(!swayGeometryReady)refreshSwayGeometry(); return; }
        xError = "";
        browserExactConId = 0;
        xReady = false;
        xDocked = false;
        xConfigured = false;
        ignoreXGeometryUntil = 0;
        if (xHideProcess.running)
            xHideProcess.running = false;
        if (!swayGeometryReady)
            refreshSwayGeometry();
        if (xShowProcess.running)
            xShowProcess.running = false;
        xShowProcess.launchSite = browserSite;
        var identity = selectedBrowserScopeId();
        if (browserIsolationEnabled && (!validBrowserIdentity(identity)
                || !appSelector.identitySnapshot.writable
                || appSelector.identitySnapshot.activeId !== identity)) {
            xError = "Selected identity is not yet saved";
            return;
        }
        xShowProcess.launchIdentityId = identity;
        var command = ["python3", Quickshell.shellPath("widgets/messanger/XBrowser.py"),
                       "show", browserSite];
        if (identity !== "")
            command.push("--identity", identity);
        xShowProcess.exec(command);
    }

    function hideX() {
        restoreSelectorAfterXShow = false;
        xRaiseDelay.stop();
        xReady = false;
        xDocked = false;
        xConfigured = false;
        ignoreXGeometryUntil = 0;
        if (browserIsolationEnabled && validBrowserIdentity(browserActiveIdentityId))
            hideScopedIdentity(browserActiveIdentityId);
        if (xHideProcess.running)
            xHideProcess.running = false;
        xHideProcess.running = true;
    }

    // ============================================================
    // FOCUS / APP HELPERS
    // ============================================================

    function focusAppSelector() {
        focusZone = appZone;
        appSelector.keyboardActive = true;
        keyboardFocus.forceActiveFocus();
    }

    function focusContacts() {
        if (contactList.conversations.length === 0)
            return;

        focusZone = contactZone;
        contactList.keyboardActive = true;
        contactList.ensureValidIndex();
        keyboardFocus.forceActiveFocus();
    }

    function focusComposer() {
        if (!contactList.selectedConversation)
            return;

        focusZone = chatZone;
        chatFeed.focusMessageInput();
    }

    function hideProviderDesktop() {
        if (!providerDesktopManaged || providerDesktopService === "")
            return;
        const managedService = providerDesktopService;
        providerDesktopManaged = false;
        providerDesktopService = "";
        desktopReady=false;desktopDocked=false;desktopExactConId=0;desktopExactPid=0;desktopHeaderReserve=0;
        updateGeometryHelperMode();
        if (providerDesktopHideProcess.running)
            providerDesktopHideProcess.running = false;
        providerDesktopHideProcess.exec([
            "python3", Quickshell.shellPath("services/messaging/DesktopWindowBridge.py"),
            "hide", managedService
        ]);
    }

    function openProviderWeb(service) {
        // A provider website is a provider-owned UI, not a native message API.
        if (!menuOpen || providerWebOpen)
            return;
        if ((service === "whatsapp" && activeAppIndex !== 14)
                || (service === "messenger" && activeAppIndex !== 15)
                || (service === "line" && activeAppIndex !== 28))
            return;
        if (service !== "whatsapp" && service !== "messenger" && service !== "line")
            return;
        providerWebOpen = true;
        hideDiscord();
        xError = "";
        showX();
    }

    function activateApp(index, retainSelectorFocus) {
        if (externalClosePending) {
            if(Number.isInteger(externalClosePending.nextIndex))
                externalClosePending=Object.assign({},externalClosePending,{nextIndex:index,retainSelectorFocus:retainSelectorFocus});
            return;
        }
        if (afterHeader(function() { messagingWindow.activateApp(index,retainSelectorFocus); })) return;
        if(stageExternalSwitch(index,retainSelectorFocus))return;
        // Phone and Publisher are companion workspaces, never app indices.
        appSelector.phoneOpen = false;
        appSelector.publisherOpen = false;
        hideProviderDesktop();
        if (providerWebOpen) {
            hideX();
            providerWebOpen = false;
        }
        // Disarm Discord before the selector flips: otherwise an already
        // focused Vesktop could send one stale fast-follow update first.
        if (index === 1 && discordSelected && discordActivationStarted) {
            if (discordReady) raiseDiscord();
            else continueDiscordDock();
            return;
        }
        if (index === 1) {
            // Only a deliberate fresh selection after confirmed IDLE may open
            // a new owned header transaction. Never retry a HOLD.
            headerAttempted = false;
            discordReady = false;
            discordDocked = false;
        }
        // Disarm a previous browser leader BEFORE browserSite changes.
        // Its transient focused rect must not pull Social while switching.
        if (xSelected) {
            xReady = false;
            xDocked = false;
        }
        // Clear the old selection before swapping adapters; never briefly
        // render a Sessions thread under Telegram or vice versa.
        contactList.clearSelection();
        activeAppIndex = index;

        if (retainSelectorFocus === true) {
            focusZone = appZone;
            appSelector.keyboardActive = true;
        }

        if (index === 1) {
            hideX();
            restoreSelectorAfterDiscordShow = retainSelectorFocus === true;
            showDiscord();
            return;
        }

        if ((index >= 3 && index <= 13) || (index >= 16 && index <= 25)) {
            hideDiscord();
            restoreSelectorAfterXShow = retainSelectorFocus === true;
            showX();
            return;
        }

        hideDiscord();
        hideX();

        // Returning to native Sessions / Telegram / placeholder modes restores the normal
        // social FloatingWindow, preserving the same Mod move/resize controls.
        syncSocialGeometry(true);

        Qt.callLater(function () {
            keyboardFocus.forceActiveFocus();
        });

        if (messagingWindow.nativeChatSelected && contactList.conversations.length > 0)
            focusContacts();
    }

    function acceptSelectedApp() {
        // The cursor may have been inside a family that was just collapsed.
        // Never route Enter/Right to a hidden or no-longer-visible provider.
        if (appSelector.isAppVisible(appSelector.selectedIndex))
            activateApp(appSelector.selectedIndex);
    }

    function activateCurrentContact() {
        if (!contactList.activateCurrent())
            return;

        focusComposer();
    }

    function returnToContacts() {
        if (contactList.conversations.length === 0) {
            focusAppSelector();
            return;
        }

        focusZone = contactZone;
        contactList.keyboardActive = true;
        contactList.ensureValidIndex();
        keyboardFocus.forceActiveFocus();
    }

    // ============================================================
    // VISUAL CONTENT
    // ============================================================

    WindowPanelFrame {
        id: messagingContent

        parent: socialWindow.contentItem
        anchors.fill: parent

        visible: messagingWindow.menuOpen

        fillColor: Colors.black
        // External apps float above the normal Social pane surfaces. Keep the
        // same chassis underneath Discord that X/browser apps already use.
        // The verified PHONE stage bay must be genuinely transparent.
        // Leave every other Social provider's ordinary fill unchanged.
        fillOpacity: 0.20
        fillVisible: !phonePane.stageHoleActive
        borderVisible: false
        radius: 0

        // Social already composes its glow from its app/contact surfaces.
        // Preserve that visual balance instead of adding a second outer aura.
        glowVisible: false

        // DW7b: only a locally owned surface may reserve the header.
        // An external docked actor and PHONE must keep the full original
        // compositor rectangle. Settings has its own workspace parent.
        readonly property bool nativeChromeActive: messagingWindow.menuOpen
            && !messagingWindow.externalSelected
            && !appSelector.settingsOpen && !appSelector.phoneOpen
            && (appSelector.publisherOpen || messagingWindow.nativeChatSelected
                || (messagingWindow.providerAccessSelected && !messagingWindow.providerWebOpen))
        readonly property int nativeHeaderHeight: (nativeChromeActive || messagingWindow.externalHeaderVisible) ? 56 : 0
        onNativeChromeActiveChanged: if (!nativeChromeActive) {
            // A hidden contextual menu must not reappear on returning from
            // an external actor. Do not destroy the managed loader.
            for (let attempt = 0; attempt < 8; ++attempt) {
                if (!dismissMenus()) break;
            }
        }
        managed: true
        managedChrome.visible: nativeChromeActive || messagingWindow.externalHeaderVisible
        managedChrome.z: 20
        managedTitleDragObjectName:"socialPositionDrag"
        managedNativeTitleMoveAvailable:messagingWindow.nativeHeaderMoveReady
        managedNativeTitleMove:()=>messagingWindow.requestNativeHeaderMove()
        widgetName: "Messaging"
        widgetHeading: "SOCIAL // " + (appSelector.publisherOpen ? "PUBLISHER"
            : messagingWindow.externalSelected ? (appSelector.messagingApps[messagingWindow.activeAppIndex]?.name || "EXTERNAL")
            : messagingWindow.providerAccessSelected ? "PROVIDER ACCESS"
            : messagingWindow.discordSelected ? "DISCORD"
            : messagingWindow.activeAppIndex === 2 ? "TELEGRAM" : "SESSIONS")
        managedHeadingColor: Colors.magenta
        managedDividerColor: Colors.cyan
        managedCloseAccessibleName: "Close Social"
        soulExplanation: "Local conversations, provider access and Publisher retain their existing owner actions. Selection does not grant provider or message authority."
        prismExplanation: "Local surfaces, exact native Discord, verified browser slots and explicitly docked desktop providers share the header; PHONE retains its separately owned geometry."
        currentSize: "sway"
        sizeOptions: [{ id: "sway", label: "SWAY MANAGED" }]
        onManagedCloseRequested: if (nativeChromeActive || messagingWindow.externalHeaderVisible) messagingWindow.requestSocialClose()

        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            height: messagingContent.nativeHeaderHeight
            visible: messagingContent.nativeChromeActive || messagingWindow.externalHeaderVisible
            color: Colors.black
            z: 10
        }

        // ========================================================
        // KEYBOARD CONTROLLER
        // ========================================================

        Item {
            id: keyboardFocus

            anchors.fill: parent

            focus: messagingWindow.menuOpen && messagingWindow.focusZone !== messagingWindow.chatZone

            z: 0

            Keys.onPressed: function (event) {
                if (!messagingWindow.menuOpen)
                    return;
                if (event.key !== Qt.Key_Escape && MenuFocus.protectedFocus(messagingWindow.activeFocusItem)) {
                    event.accepted=false;
                    return;
                }

                if (event.key === Qt.Key_Escape && messagingContent.nativeChromeActive
                        && messagingContent.dismissMenus()) {
                    event.accepted = true;
                    return;
                }

                // The in-rail settings sheet is not an application.
                // Escape returns to the app rail; other keys must not invisibly
                // activate apps while their buttons are hidden.
                if (appSelector.settingsOpen) {
                    if (event.key === Qt.Key_Escape)
                        appSelector.settingsOpen = false;
                    event.accepted = true;
                    return;
                }
                if (appSelector.phoneOpen) {
                    if (event.key === Qt.Key_Escape)
                        appSelector.phoneOpen = false;
                    event.accepted = true;
                    return;
                }
                if (appSelector.publisherOpen) {
                    if (event.key === Qt.Key_Escape)
                        appSelector.publisherOpen = false;
                    event.accepted = true;
                    return;
                }

                // Nurse 3c // Main Modes are the existing app-selector choices.
                // Tab changes the active application just like its clicked mode
                // button; chat/composer focus stays reserved to the editor.
                if (messagingWindow.focusZone !== messagingWindow.chatZone
                        && (event.key === Qt.Key_Tab
                            || event.key === Qt.Key_Backtab)) {
                    const count = appSelector.visibleAppIndices.length;
                    if (count > 1) {
                        const reverse = event.key === Qt.Key_Backtab
                            || (event.modifiers & Qt.ShiftModifier) !== 0;
                        const index = appSelector.nextActiveAppIndex(
                            messagingWindow.activeAppIndex, reverse);
                        if (index >= 0) {
                            appSelector.selectedIndex = index;
                            messagingWindow.activateApp(index, true);
                        }
                    }
                    event.accepted = true;
                    return;
                }

                // ================================================
                // APP SELECTOR
                // ================================================

                if (messagingWindow.focusZone === messagingWindow.appZone) {
                    if (event.key === Qt.Key_Up) {
                        appSelector.keyboardActive = true;

                        appSelector.moveSelection(-1);

                        event.accepted = true;
                        return;
                    }

                    if (event.key === Qt.Key_Down) {
                        appSelector.keyboardActive = true;

                        appSelector.moveSelection(1);

                        event.accepted = true;
                        return;
                    }

                    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                        messagingWindow.acceptSelectedApp();

                        event.accepted = true;
                        return;
                    }

                    if (event.key === Qt.Key_Right) {
                        messagingWindow.acceptSelectedApp();

                        event.accepted = true;
                        return;
                    }

                    if (event.key === Qt.Key_Escape) {
                        messagingWindow.requestSocialClose();

                        event.accepted = true;
                        return;
                    }
                }

                // ================================================
                // CONTACT LIST
                // ================================================

                if (messagingWindow.focusZone === messagingWindow.contactZone) {
                    if (event.key === Qt.Key_Up) {
                        contactList.keyboardActive = true;

                        contactList.moveSelection(-1);

                        event.accepted = true;
                        return;
                    }

                    if (event.key === Qt.Key_Down) {
                        contactList.keyboardActive = true;

                        contactList.moveSelection(1);

                        event.accepted = true;
                        return;
                    }

                    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                        messagingWindow.activateCurrentContact();

                        event.accepted = true;
                        return;
                    }

                    if (event.key === Qt.Key_Right) {
                        messagingWindow.activateCurrentContact();

                        event.accepted = true;
                        return;
                    }

                    if (event.key === Qt.Key_Left) {
                        messagingWindow.focusAppSelector();

                        event.accepted = true;
                        return;
                    }

                    if (event.key === Qt.Key_Escape) {
                        messagingWindow.focusAppSelector();

                        event.accepted = true;
                        return;
                    }
                }
            }
        }

        // ========================================================
        // APP SELECTOR
        // ========================================================

        AppSelector {
            id: appSelector
            companionTransitionGuard: function(action) { return messagingWindow.afterHeader(action); }
            activeAppIndex: messagingWindow.activeAppIndex
            backgroundOpenServiceIds: messagingWindow.openProviderServiceIds
            sharedTelegramActive: messageRouter.telegramBackend.active
            telegramIdentityModeActive: messagingWindow.telegramIsolationEnabled
            telegramIdentityScopeId: messagingWindow.telegramActiveIdentityId
            telegramIsolationToggleAllowed: messagingWindow.telegramScopeChangeAllowed
            onTelegramIdentityModeToggleRequested: messagingWindow.toggleTelegramIsolation()
            sharedTelegramBackendMode: messageRouter.telegramBackend.backendMode
            sharedTelegramLoginInProgress:
                messageRouter.telegramBackend.loginInProgress
            onSharedTelegramOpenRequested: messagingWindow.openSharedTelegram()
            onSharedTelegramRecheckRequested: messagingWindow.recheckSharedTelegram()
            onSharedTelegramApplicationKeysRequested: function(keyScope) {
                messagingWindow.openTelegramAppKeyEditor(keyScope);
            }
            browserWindowInspection: messagingWindow.browserWindowInspection
            browserWindowInspectionServiceId:
                messagingWindow.browserWindowInspectionServiceId
            browserWindowInspectionIdentityId:
                messagingWindow.browserWindowInspectionIdentityId
            browserWindowInspectionBusy:
                messagingWindow.browserWindowInspectionBusy
            browserWindowActionAllowed:
                messagingWindow.browserIsolationEnabled
                && !xShowProcess.running && !xScopedHideProcess.running
                && !browserWindowInspectProcess.running
                && messagingWindow.browserActiveIdentityId ===
                   appSelector.identitySnapshot.activeId
            onAccountSelectedServiceIdChanged:
                messagingWindow.clearBrowserWindowInspection()
            onBrowserWindowCheckRequested: function(serviceId, identityId) {
                messagingWindow.inspectBrowserAccountWindow(serviceId, identityId);
            }
            onBrowserOpenSignInRequested: function(serviceId, identityId) {
                messagingWindow.openBrowserAccountSignIn(serviceId, identityId);
            }
            isolatedBrowserModeActive: messagingWindow.browserIsolationEnabled
            isolatedBrowserToggleAllowed: !xShowProcess.running
                                           && !xScopedHideProcess.running
            onIsolatedBrowserModeToggleRequested:
                messagingWindow.toggleBrowserIsolation()
            onIdentitySnapshotChanged: {
                messagingWindow.reconcilePersistedBrowserIdentity();
                messagingWindow.reconcilePersistedTelegramIdentity();
                messagingWindow.invalidateTelegramKeyEditorScope();
            }
            // One existing Social window; contact/chat space hosts Settings.
            settingsWorkspaceParent: messagingContent.contentItem
            settingsContactWidth: messagingWindow.contactListWidth
            // WhatsApp and Messenger are reserved for future Session-style adapters.
            // Do not show fake contacts or launch external browser windows.
            statusText: messagingWindow.xSelected ? messagingWindow.xError
                       : messagingWindow.discordSelected ? messagingWindow.externalHeaderStatus
                       : messagingWindow.activeAppIndex === 2 ? messageRouter.telegramStatus
                       : messagingWindow.providerAccessSelected
                           ? "NATIVE // " + messageRouter.accessBackendMode
                       : ""

            width: messagingWindow.appSelectorWidth
            height: Math.max(0, parent.height - messagingContent.nativeHeaderHeight)

            anchors {
                left: parent.left
                top: parent.top
                topMargin: messagingContent.nativeHeaderHeight
                bottom: parent.bottom
            }

            z: 3

            onSelectedIndexChanged: {
                // Hover / keyboard movement only changes the highlight.
                if (messagingWindow.focusZone === messagingWindow.appZone && !messagingWindow.discordSelected) {
                    keyboardFocus.forceActiveFocus();
                }
            }

            onPublisherOpenChanged: {
                if (!messagingWindow.menuOpen || !publisherOpen)
                    return;
                discordRaiseDelay.stop();
                xRaiseDelay.stop();
                messagingWindow.focusAppSelector();
                socialWindow.requestActivate();
            }

            onPhoneOpenChanged: {
                if (!messagingWindow.menuOpen || !phoneOpen)
                    return;
                discordRaiseDelay.stop();
                xRaiseDelay.stop();
                messagingWindow.focusAppSelector();
                socialWindow.requestActivate();
            }

            onSettingsOpenChanged: {
                if (!messagingWindow.menuOpen)
                    return;
                if (settingsOpen) {
                    discordRaiseDelay.stop();
                    xRaiseDelay.stop();
                    // Focus the existing Social FloatingWindow for editing.
                    messagingWindow.focusAppSelector();
                    socialWindow.requestActivate();
                } else if (messagingWindow.browserConnectionNavigationPending) {
                    // Any manual provider navigation from Settings must skip
                    // raising the previous Discord/browser surface first.
                    return;
                } else if (messagingWindow.discordSelected) {
                    messagingWindow.raiseDiscord();
                } else if (messagingWindow.xSelected) {
                    if (messagingWindow.browserConnectionNavigationPending)
                        return;
                    if (messagingWindow.browserIsolationEnabled)
                        messagingWindow.showX();
                    else
                        messagingWindow.raiseX();
                }
            }

            // The AppSelector's OWN MouseArea emits this only
            // on a real click.
            onAppActivated: function (index) {
                messagingWindow.activateApp(index);
            }
        }

        // ========================================================
        // PUBLISHER // LOCAL-ONLY COMPANION WORKSPACE
        // ========================================================

        PublisherUi.PublisherPane {
            id: publisherPane
            x: messagingWindow.appSelectorWidth
            y: messagingContent.nativeHeaderHeight
            width: Math.max(1, messagingContent.width - x)
            height: Math.max(0, messagingContent.height - y)
            visible: messagingWindow.menuOpen && appSelector.publisherOpen
                     && !appSelector.settingsOpen && !appSelector.phoneOpen
            z: 8
        }

        // ========================================================
        // PHONE // READ-ONLY COMPANION WORKSPACE
        // ========================================================

        PhonePane {
            id: phonePane
            // A local organization/identity selector never grants phone data.
            // Clear the Personal pilot when the selected Social identity changes.
            activeSocialIdentityId: String(appSelector.identitySnapshot.activeId || "")
            // The compositor owns the live Social rect. A move/resize
            // invalidates a previously aligned foot actor until reverified.
            stageHostX: messagingWindow.sharedPanelX
            stageHostY: messagingWindow.sharedPanelY
            stageHostWidth: messagingWindow.sharedPanelWidth
            stageHostHeight: messagingWindow.sharedPanelHeight
            x: messagingWindow.appSelectorWidth
            y: 0
            width: Math.max(1, messagingContent.width - x)
            height: messagingContent.height
            visible: messagingWindow.menuOpen && appSelector.phoneOpen
                     && !appSelector.settingsOpen
            z: 8
        }

        // ========================================================
        // CONTACT LIST
        // ========================================================

        ContactList {
            id: contactList

            x: messagingWindow.appSelectorWidth
            y: messagingContent.nativeHeaderHeight

            width: messagingWindow.contactListWidth
            height: Math.max(0, messagingContent.height - y)

            // Discord keeps the normal contact panel instantiated underneath
            // Vesktop; discordMode only empties its inner contents.
            visible: messagingWindow.menuOpen && !appSelector.settingsOpen
                     && !appSelector.phoneOpen && !appSelector.publisherOpen
                     && !providerAccessPanel.visible
                     && !messagingWindow.providerDesktopManaged

            discordMode: messagingWindow.externalSelected

            z: 2

            keyboardFocused: messagingWindow.focusZone === messagingWindow.contactZone

            // ----------------------------------------------------
            // ACTIVE BACKEND CONTACTS
            // ----------------------------------------------------

            conversations: messageRouter.conversations

            // ----------------------------------------------------
            // CONVERSATION CHANGE
            // ----------------------------------------------------

            onSelectedConversationChanged: {
                if (messagingWindow.nativeChatSelected && selectedConversation)
                    messageRouter.loadMessages(selectedConversation.id);
            }

            // ----------------------------------------------------
            // MOUSE CLICK
            // ----------------------------------------------------

            onContactClicked: {
                messagingWindow.focusZone = messagingWindow.contactZone;

                contactList.keyboardActive = false;

                keyboardFocus.forceActiveFocus();
            }
        }

        // ========================================================
        // IN-MENU TELEGRAM ACCOUNT CONNECTION
        // ========================================================

        TelegramConnectPanel {
            id: telegramConnectPanel
            adapter: messageRouter.telegramBackend
            editApplicationKeys: messagingWindow.telegramAppKeyEditorOpen
            keyIdentityId: messagingWindow.telegramAppKeyEditorIdentityId
            onCloseKeyEditorRequested: messagingWindow.closeTelegramAppKeyEditor()
            x: messagingWindow.appSelectorWidth + messagingWindow.contactListWidth
            y: messagingContent.nativeHeaderHeight
            width: Math.max(1, messagingContent.width - x)
            height: Math.max(0, messagingContent.height - y)
            visible: messagingWindow.menuOpen && !appSelector.settingsOpen
                     && !appSelector.phoneOpen && !appSelector.publisherOpen
                     && messagingWindow.activeAppIndex === 2
                     && (messageRouter.telegramNeedsSetup
                         || messagingWindow.telegramAppKeyEditorOpen)
            z: 2
        }

        // ========================================================
        // NON-NATIVE PROVIDER ACCESS // DESKTOP + WEB FALLBACKS
        // ========================================================

        ProviderAccessPanel {
            id: providerAccessPanel
            serviceIndex: messagingWindow.activeAppIndex
            backendMode: messageRouter.accessBackendMode
            backendDetail: messageRouter.accessBackendDetail
            x: messagingWindow.appSelectorWidth
            y: messagingContent.nativeHeaderHeight
            width: Math.max(1, messagingContent.width - x)
            height: Math.max(0, messagingContent.height - y)
            visible: messagingWindow.menuOpen && !appSelector.settingsOpen
                     && !appSelector.phoneOpen && !appSelector.publisherOpen
                     && messagingWindow.providerAccessSelected
                     && !messagingWindow.providerWebOpen && !messagingWindow.providerDesktopManaged
            z: 2
            onBrowserRequested: function(serviceId) {
                messagingWindow.openProviderWeb(serviceId);
            }
            desktopHeaderReserve: messagingWindow.externalHeaderEnabled ? 56 : 0
            onDesktopDocked: function(serviceId,receipt) {
                if (!messagingWindow.menuOpen)
                    return;
                if ((serviceId === "signal" && messagingWindow.activeAppIndex !== 26)
                    || (serviceId === "viber" && messagingWindow.activeAppIndex !== 29)
                    || (serviceId === "wechat" && messagingWindow.activeAppIndex !== 27))
                    return;
                if(messagingWindow.externalHeaderEnabled && (!receipt || receipt.headerReserve!==56
                        || !Number.isSafeInteger(receipt.conId) || receipt.conId<=0 || !Number.isSafeInteger(receipt.pid) || receipt.pid<=0))return;
                messagingWindow.providerDesktopService = serviceId;
                messagingWindow.desktopExactConId=receipt?.conId??0;
                messagingWindow.desktopExactPid=receipt?.pid??0;
                messagingWindow.desktopHeaderReserve=receipt?.headerReserve??0;
                messagingWindow.desktopReady=false;messagingWindow.desktopDocked=false;
                messagingWindow.providerDesktopManaged = true;
                messagingWindow.updateGeometryHelperMode();
                messagingWindow.requestGroupGeometry();
            }
        }

        // ========================================================
        // CHAT FEED
        // ========================================================

        ChatFeed {
            id: chatFeed

            x: messagingWindow.appSelectorWidth + messagingWindow.contactListWidth

            y: messagingContent.nativeHeaderHeight

            width: Math.max(1, messagingContent.width - x)

            height: Math.max(0, messagingContent.height - y)

            // Discord keeps the normal chat panel instantiated underneath
            // Vesktop; discordMode only empties its inner contents.
            visible: messagingWindow.menuOpen && !appSelector.settingsOpen
                     && !appSelector.phoneOpen && !appSelector.publisherOpen
                     && !telegramConnectPanel.visible
                     && !providerAccessPanel.visible
                     && !messagingWindow.providerDesktopManaged

            discordMode: messagingWindow.externalSelected

            z: 1

            // ----------------------------------------------------
            // ACTIVE CONVERSATION
            // ----------------------------------------------------

            conversation: messagingWindow.nativeChatSelected ? contactList.selectedConversation : null
            scopeId: messagingWindow.nativeChatSelected && conversation
                     ? (messagingWindow.activeAppIndex === 2
                         ? messageRouter.telegramScopedServiceId
                         : messageRouter.serviceId)
                       + ":" + String(conversation.id) : ""
            sendEnabled: messageRouter.sendEnabled

            // ----------------------------------------------------
            // MESSAGES
            // ----------------------------------------------------

            messages: messagingWindow.nativeChatSelected && contactList.selectedConversation
                      && String(messageRouter.selectedConversationId) === String(contactList.selectedConversation.id)
                      ? messageRouter.messages : []

            // ----------------------------------------------------
            // LOADING
            // ----------------------------------------------------

            loading: messagingWindow.nativeChatSelected ? messageRouter.messagesLoading : false

            // ----------------------------------------------------
            // LOAD ERROR
            // ----------------------------------------------------

            error: messagingWindow.nativeChatSelected ? messageRouter.messagesError : ""

            // ----------------------------------------------------
            // SENDING
            // ----------------------------------------------------

            sending: messagingWindow.nativeChatSelected ? messageRouter.sending : false

            // ----------------------------------------------------
            // SEND ERROR
            // ----------------------------------------------------

            sendError: messagingWindow.nativeChatSelected ? messageRouter.sendError : ""

            // ----------------------------------------------------
            // SEND SUCCESS
            // ----------------------------------------------------

            sendSuccessSerial: messagingWindow.nativeChatSelected ? messageRouter.sendSuccessSerial : 0

            // ----------------------------------------------------
            // SEND MESSAGE
            // ----------------------------------------------------

            onSendRequested: function (conversationId, text) {
                if (messagingWindow.nativeChatSelected)
                    messageRouter.sendMessage(conversationId, text);
            }

            // ----------------------------------------------------
            // LEFT / ESCAPE FROM CHAT
            // ----------------------------------------------------

            onComposerEscapeRequested: {
                if (!messagingContent.nativeChromeActive || !messagingContent.dismissMenus())
                    messagingWindow.returnToContacts();
            }
        }
    }

    // ============================================================
    // OPEN / CLOSE
    // ============================================================

    onMenuOpenChanged: {
        // BAR and other callers still assign menuOpen directly. Keep the
        // mapped host until the owned transport returns V1.
        if (!menuOpen && !externalCloseCommit && !headerClosing
                && (headerBusy || externalClosePending || (discordSelected && discordWindowConId>0) || (xSelected && browserExactConId>0) || (providerDesktopManaged && desktopExactConId>0))) {
            headerClosing=true;
            menuOpen=true;
            headerClosing=false;
            requestSocialClose();
            return;
        }
        if (headerClosing) return;
        // Every normal reopen waits for a fresh mapped backing observation.
        observeSocialPatchBacking(null);
        if (!menuOpen) {
            discordExternalActivationPending = false;
            hideProviderDesktop();
            telegramAppKeyEditorOpen = false;
            telegramAppKeyEditorIdentityId = "";
        }
        // Do not resume into a stale settings page after Social closes.
        // External-web fallbacks stay separate from each provider's native
        // unsupported status; reset without touching provider login sessions.
        providerWebOpen = false;
        appSelector.settingsOpen = false;
        appSelector.phoneOpen = false;
        appSelector.publisherOpen = false;
        setGeometryWatch(menuOpen);

        if (menuOpen) {
            messagingWindow.setGeometryWatch(true);

            // The BAR Sessions button opens the menu on Sessions.
            contactList.clearSelection();
            activeAppIndex = 0;
            appSelector.selectedIndex = 0;
            Qt.callLater(function() { appSelector.ensureValidSelection(); });

            if (!discordExternalActivationPending)
                messagingWindow.hideDiscord();
            messagingWindow.hideX();

            // sharedPanelX/Y/Width/Height are the canonical Social viewport
            // for this Quickshell runtime. Do NOT reset them on reopen:
            // whichever verified Social/external window the user last moved
            // or resized already updated this shared rectangle. Every newly
            // selected external app will snap to that same slot before it may
            // become a geometry leader.
            focusZone = appZone;
            appSelector.keyboardActive = true;

            socialReady = false;
            refreshSwayGeometry();

            Qt.callLater(function () {
                if (sharedPositionReady)
                    messagingWindow.syncSocialGeometry(!messagingWindow.externalSelected);
            });

            socialFocusDelay.attempts = 0;
            socialFocusDelay.restart();
        } else {
            messagingWindow.setGeometryWatch(false);
            // Do not carry old presence indicators across a closed menu;
            // the helper will reconstruct live providers on the next open.
            openProviderServiceIds = [];

            messagingWindow.hideDiscord();
            messagingWindow.hideX();

            contactList.clearSelection();
            activeAppIndex = 0;
            focusZone = appZone;
            keyboardFocus.focus = false;
            socialReady = false;
        }
    }
}
