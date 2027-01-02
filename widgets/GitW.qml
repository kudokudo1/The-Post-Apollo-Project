import QtQuick
import "../components/MenuKeyboardFocusPolicy.js" as MenuFocus
import Quickshell
import "../services/tesseract/ResizeCurve.js" as ResizeCurve
import Quickshell.Wayland
import qs.components
import qs.components as SharedComponents
import "../services/git"
import "git" as FullHistoryMap
import "../services/github"
import qs.services.notifications
import QtQuick.Effects
import Qt5Compat.GraphicalEffects

PanelWindow {
    id: root

    property bool menuOpen: false
    property var geometryStore:null
    readonly property alias placementOwner:placement
    // The shell may retire its cold chassis only after an open GitW
    // window actually queued a rendered controls frame, not on Loader.active.
    property bool firstOpenControlsFrame: false
    readonly property bool visiblePageControlsReady: gitChromeFrame.visible
        && gitBody.visible && gitBody.width > 0 && gitBody.height > 0
        && (activePage === "git"
            ? gitModeButtonRow.visible && gitModeButtonRow.width > 0
              && (gitView !== "control" || (branchControlStrip.visible
                  && branchControlStrip.width > 0 && branchControlStrip.height > 0))
            : githubModeButtonRow.visible && githubModeButtonRow.width > 0)
    readonly property bool warmCachedMapPreview:
        Quickshell.env("POST_APOLLO_GIT_WARM_MAP_PREVIEW") !== "0"
    readonly property bool githubFactoryProgressive:
        Quickshell.env("POST_APOLLO_GITHUB_FACTORY_PROGRESSIVE") !== "0"
    readonly property var factoryIgnitionControl: githubControlCamera.item?.ignitionControl ?? null
    readonly property bool firstLocalDataReady: gitService.available
        && gitService.publishedControlEpoch === gitService.repoSelectionEpoch
    readonly property bool repositoryCatalogPending: gitService.discoveringRepos
    Connections {
        target: root.menuOpen && !root.firstOpenControlsFrame
            ? root.contentItem.Window.window : null
        function onFrameSwapped() {
            if (root.firstOpenControlsFrame || !root.menuOpen || !root.visiblePageControlsReady)
                return;
            root.firstOpenControlsFrame = true;
            root.traceGitLifecycle("menu", "first-open-controls-frame-swapped", "");
        }
    }
    readonly property bool gitLifecycleTraceEnabled:
        Quickshell.env("POST_APOLLO_GIT_LIFECYCLE_TRACE") === "1"
    property int gitLifecycleSequence: 0
    property int gitTraceOpenCycle: 0
    property bool gitTraceCloseFramePending: false
    function traceGitClose(event) {
        if (!gitLifecycleTraceEnabled)
            return;
        traceGitLifecycle("menu", event, "cycle=" + gitTraceOpenCycle
            + " control-ready=" + openContentReady
            + " map-demand=" + controlMapDemand
            + " map-loader=" + controlMapLoader.status
            + " refreshing=" + gitService.refreshing);
    }
    FrameAnimation {
        running: root.gitLifecycleTraceEnabled && root.gitTraceCloseFramePending
        onTriggered: {
            root.gitTraceCloseFramePending = false;
            root.traceGitClose("close-next-qt-frame-opportunity");
        }
    }
    function traceGitLifecycle(page, event, detail) {
        if (!gitLifecycleTraceEnabled)
            return;
        console.info("GITW_LIFECYCLE // seq=" + (++gitLifecycleSequence)
            + " wallMs=" + Date.now() + " page=" + page + " event=" + event
            + " " + detail);
    }
    property bool gitDiagnosticsOpen: false
    // Ordinary launches use progressive construction and eligible page retirement.
    // Explicit zero overrides support comparison and rollback.
    readonly property bool githubProgressiveCandidate:
        Quickshell.env("POST_APOLLO_GITHUB_PROGRESSIVE") !== "0"
    readonly property bool gitOperationsProgressiveCandidate:
        Quickshell.env("POST_APOLLO_GIT_OPERATIONS_PROGRESSIVE") !== "0"
    readonly property bool gitOperationsRetirementCandidate:
        Quickshell.env("POST_APOLLO_GIT_OPERATIONS_RETIREMENT") !== "0"
    readonly property bool gitRepositoryProgressiveCandidate:
        Quickshell.env("POST_APOLLO_GIT_REPOSITORY_PROGRESSIVE") !== "0"
    readonly property bool gitRepositoryRetirementCandidate:
        Quickshell.env("POST_APOLLO_GIT_REPOSITORY_RETIREMENT") !== "0"
    readonly property bool gitHistoryProgressiveCandidate:
        Quickshell.env("POST_APOLLO_GIT_HISTORY_PROGRESSIVE") !== "0"
    readonly property bool gitHistoryRetirementCandidate:
        Quickshell.env("POST_APOLLO_GIT_HISTORY_RETIREMENT") !== "0"
    readonly property bool gitChangesProgressiveCandidate:
        Quickshell.env("POST_APOLLO_GIT_CHANGES_PROGRESSIVE") !== "0"
    readonly property bool gitChangesRetirementCandidate:
        Quickshell.env("POST_APOLLO_GIT_CHANGES_RETIREMENT") !== "0"
    readonly property bool gitBranchesProgressiveCandidate:
        Quickshell.env("POST_APOLLO_GIT_BRANCHES_PROGRESSIVE") !== "0"
    readonly property bool gitBranchesRetirementCandidate:
        Quickshell.env("POST_APOLLO_GIT_BRANCHES_RETIREMENT") !== "0"
    readonly property bool gitBlameRetirementCandidate:
        Quickshell.env("POST_APOLLO_GIT_BLAME_RETIREMENT") !== "0"
    // Candidate gate remains OFF pending combined native qualification.
    readonly property bool gitMapCustodyEnabled: false
    FullHistoryMap.GitMapCustodyController {
        id: sharedMapCustody
        v2Mode: true
        v2Base: Quickshell.env("XDG_CACHE_HOME") || (Quickshell.env("HOME")+"/.cache")
    }
    // Rapid passive reopenings reuse the most recently published Git data.
    // Explicit refresh / repository selection / Git actions are unaffected.
    readonly property int passiveGitOpenFreshnessMs: 8000
    property double lastGitPublishedAtMs: 0
    property string lastGitPublishedRepoPath: ""
    // Workflow/run freshness is independent of local Git topology.
    // The existing 15-second GitHub polling timer remains authoritative.
    readonly property int passiveGithubPageFreshnessMs: 15000
    property double lastGithubPublishedAtMs: 0
    property string lastGithubPublishedRepoSlug: ""
    property string githubRefreshStartedSlug: ""
    property bool keyboardActive: true
    property bool keyboardLock: false
    property bool relationshipFocusModeActive: false
    property bool relationshipFocused: false
    property bool focusKeyTraceEnabled: false

    // Notifications #2: GitHub is an event producer. It may report only
    // completed operation signals, never inferred results from polling.
    // Retain a stable source key so DND, snooze, and Favorites apply.
    function publishGitHubOutcome(repository, number, title, message, severity, eventType) {
        const repo = String(repository || "").trim();
        if (!/^[^/\s]+\/[^/\s]+$/.test(repo))
            return false;

        const parsedNumber = Number(number || 0);
        const prNumber = Number.isFinite(parsedNumber) && parsedNumber > 0
            ? Math.floor(parsedNumber) : 0;
        const target = prNumber > 0 ? " // #" + prNumber : "";

        NotificationsService.pushRich({
            "source": "GITHUB",
            "sourceId": "github",
            "category": "internal",
            "severity": severity,
            "title": title,
            "message": message + " // " + repo + target,
            "tags": ["github", "pull-request", eventType],
            "context": {
                "repository": repo,
                "pullRequestNumber": prNumber,
                "eventType": eventType
            }
        });
        return true;
    }

    function reportPullRequestMutation(succeeded, verified, operation, evidence) {
        const action = String(operation || "").trim().toLowerCase();
        const isMerge = action.indexOf("merge-") === 0;
        if (!isMerge && ["create", "close", "reopen"].indexOf(action) < 0)
            return;

        const result = evidence || {};
        const pr = result.pullRequest || {};
        const repository = String(
            result.repository || githubPullRequestLifecycleService.pendingRepository || ""
        ).trim();
        const number = Number(
            pr.number || githubPullRequestLifecycleService.pendingEvidenceTarget || 0
        );
        const state = String(pr.state || "").toUpperCase();
        const expectedState = isMerge ? "MERGED" : action === "close" ? "CLOSED" : "OPEN";
        const confirmed = succeeded && verified
            && Number.isFinite(number) && number > 0
            && state === expectedState
            && String(pr.url || "").length > 0;
        const display = isMerge ? "MERGE" : action.toUpperCase();

        if (confirmed) {
            const title = isMerge ? "PR MERGED"
                : action === "create" ? "PR CREATED"
                : action === "close" ? "PR CLOSED" : "PR REOPENED";
            root.publishGitHubOutcome(
                repository, number, title,
                "GitHub confirmed the pull request state.",
                "normal", "pr-" + action
            );
        } else {
            // The process may have succeeded while verification failed.
            // Do not call this a completed merge or include raw gh stderr.
            root.publishGitHubOutcome(
                repository, number,
                succeeded ? "PR " + display + " UNVERIFIED" : "PR " + display + " FAILED",
                succeeded
                    ? "The command succeeded but the requested GitHub state was not verified. Inspect the PR."
                    : "The operation did not complete. Inspect GitHub before retrying.",
                "warning", "pr-" + action + "-attention"
            );
        }
    }

    function reportMergeQueueMutation(succeeded, verified, operation, evidence) {
        const action = String(operation || "").trim().toLowerCase();
        if (action !== "enqueue" && action !== "dequeue")
            return;

        const result = evidence || {};
        const preview = githubMergeQueueLifecycleService.preview || {};
        const repository = String(result.repository || preview.repository || "").trim();
        const number = Number(result.pullRequestNumber || preview.number || 0);
        const confirmed = succeeded && verified
            && Number.isFinite(number) && number > 0
            && Boolean(result.queued) === (action === "enqueue");

        if (confirmed) {
            root.publishGitHubOutcome(
                repository, number,
                action === "enqueue" ? "PR QUEUED" : "PR DEQUEUED",
                "GitHub confirmed the merge-queue state.",
                "normal", "queue-" + action
            );
        } else {
            root.publishGitHubOutcome(
                repository, number,
                succeeded ? "MERGE QUEUE UNVERIFIED" : "MERGE QUEUE FAILED",
                succeeded
                    ? "The command succeeded but the queue state was not verified. Check GitHub."
                    : "The queue operation did not complete. Check GitHub before retrying.",
                "warning", "queue-" + action + "-attention"
            );
        }
    }

    // Permanent-mapped overlay: initial owner claim may precede compositor
    // commitment of the changed keyboard input region. Notifications already
    // uses this one-shot, bounded retry. Never retry if focus changed away,
    // a text editor/dial owns keys, or Qt reports our window active.
    Timer {
        id: gitOpenFocusRetry
        interval: 48
        repeat: false
        onTriggered: {
            if (!root.menuOpen || !root.keyboardActive
                    || gitKeyboardFocusAnchor.Window.active || root.activeTextEditor || root.dialControlMode)
                return;
            root.keyboardOwnershipRequested();
            root.restoreGitKeyboardFocus(false);
        }
    }
    signal keyboardOwnershipRequested()

    // Passive diagnostics only: no printable keys, editor text or shortcuts
    // are recorded. Keys handlers must NOT accept events or alter focus.
    function traceFocusNavigation(phase, event) {
        if (!focusKeyTraceEnabled || !menuOpen)
            return;
        const navigationKeys = [
            Qt.Key_Tab, Qt.Key_Backtab, Qt.Key_Left, Qt.Key_Right,
            Qt.Key_Up, Qt.Key_Down, Qt.Key_Return, Qt.Key_Enter
        ];
        if (navigationKeys.indexOf(event.key) < 0)
            return;
        console.warn("FOCUS_KEY_TRACE // git // " + phase
                     + " key=" + event.key
                     + " qtWindowActive=" + gitKeyboardFocusAnchor.Window.active
                     + " anchorActive=" + gitKeyboardFocusAnchor.activeFocus
                     + " keyboardActive=" + keyboardActive
                     + " keyboardLock=" + keyboardLock
                     + " koinoikosActive=" + relationshipFocusModeActive
                     + " selected=" + relationshipFocused);
    }

    property string activePage: "git"
    property string gitView: "control"
    property string githubView: "control"
    property bool pullRequestControlOpen: false
    property var selectedPullRequest: null
    property bool issueControlOpen: false
    property bool issueCreateMode: false
    property var selectedIssue: null
    property string pendingGithubPullRepository: ""
    property int pendingGithubPullNumber: 0
    property bool projectsExpanded: false
    property string factoryTemplate: "smoke"
    property string factoryTrigger: "manual"
    property int selectedWorkflowIndex: 0
    property bool workflowMenuOpen: false
    property bool localTargetMenuOpen: false
    property bool remoteTargetMenuOpen: false
    property string localTargetQuery: ""
    property string remoteTargetQuery: ""
    property string targetMatchSource: "local"
    property int selectedRunIndex: 0
    property bool runInspectorOpen: false
    property int runInspectorHeight: 400
    property string selectedGitCommitSha: ""
    property bool blameOpen: false
    property var activeTextEditor: null
    property var gitKeyboardControls: []
    property var gitKeyboardControl: null
    property bool dialControlMode: false
    // Explicit visual preview of SelectorDial's operation indicator.
    // Never triggers workflow execution or changes factory configuration.
    property bool dialVariantsPreviewOpen: false
    property bool dialFxDemoRunning: false
    property int dialFxDemoStage: -1
    readonly property string dialFxDemoLabel: !dialFxDemoRunning ? "DIAL FX // RUN"
        : dialFxDemoStage === 0 ? "DIAL FX // SPIN"
        : dialFxDemoStage === 1 ? "DIAL FX // 50%"
        : dialFxDemoStage === 2 ? "DIAL FX // PASS"
        : dialFxDemoStage === 3 ? "DIAL FX // FAIL"
        : dialFxDemoStage === 4 ? "DIAL FX // HOLD"
        : "DIAL FX // RUN"
    property string gitSelectorSource: "keyboard"
    property var gitNavigationStack: []

    // Nurse 3c // Standard menu keys. Do not steal input from nested editors,
    // modal controls, dial motion or an active history/inspection overlay.
    readonly property bool menuShortcutFocusAvailable:gitKeyboardFocusAnchor.Window.active
        && !MenuFocus.protectedFocus(root.activeFocusItem) && !root.activeTextEditor && !root.dialControlMode
    readonly property bool localMainModeKeysAvailable:
        root.menuOpen && root.keyboardActive
        && !MenuFocus.protectedFocus(root.activeFocusItem)
        && !root.activeTextEditor && !root.dialControlMode
        && !root.workflowMenuOpen && !root.runInspectorOpen
        && !root.localTargetMenuOpen && !root.remoteTargetMenuOpen
        && !root.issueCreateMode && !root.pullRequestControlOpen
        && !root.issueControlOpen && !root.blameOpen
    readonly property bool standardModeKeysAvailable:root.localMainModeKeysAvailable&&gitKeyboardFocusAnchor.Window.active
    readonly property bool topSubModeKeysAvailable:
        root.standardModeKeysAvailable && root.activePage === "git"
        && ["changes", "history", "repository"].indexOf(root.gitView) >= 0
        && !(root.gitView === "changes" && gitChangesViewLoader.item && gitChangesViewLoader.item.transferOpen)

    readonly property bool gitCanGoBack:
        gitNavigationStack.length > 0

    onGitViewChanged: {
        if (gitView !== "history")
            blameOpen = false;
    }
    readonly property string gitBackLabel:
        gitNavigationStack.length > 0
        ? root.gitNavigationContextLabel(
            gitNavigationStack[gitNavigationStack.length - 1]
          )
        : ""

    readonly property var selectedWorkflow:
        githubService.workflows.length > 0
        ? githubService.workflows[Math.min(selectedWorkflowIndex, githubService.workflows.length - 1)]
        : null

    readonly property var selectedRun:
        githubService.runs.length > 0
        ? githubService.runs[Math.min(selectedRunIndex, githubService.runs.length - 1)]
        : null

    readonly property string selectedRunStatus:
        selectedRun ? String(selectedRun.status || "").toLowerCase() : ""

    // One physical machine, two cameras. Only the new explicit size arrows
    // alter the mapped chassis; Git/GitHub page changes never resize it.
    property int sizeTick: 33
    // Existing shell integrations only treat exact 100% as fullscreen.
    readonly property int resizeLevel: sizeTick === 100 ? 3 : sizeTick >= 67 ? 2 : sizeTick >= 33 ? 1 : 0
    readonly property var resizeSteps: [
        { width: 1000, height: 720 },
        { width: 1120, height: 790 },
        { width: 1360, height: 920 },
        { width: 99999, height: 99999 }
    ]
    property int panelTopMargin: 0
    property int panelLeftMargin: 600
    property int frameInset: 8
    property int glowGutter: 14
    property int topGlowGutter: 9
    property var notificationsReference: null
    readonly property int visualBottomGap: notificationsReference
        ? notificationsReference.panelBottomMargin + notificationsReference.frameInset
        : 13
    // Fullscreen releases Git's normal 600px reserved left strip. Its
    // visible top stays at the original 9px. Measure the actual mapped
    // Notifications height, since screen.height includes the dock reserve.
    readonly property int visualBottomY: notificationsReference
        ? Math.max(1, Math.floor(notificationsReference.panelTopMargin
                                  + notificationsReference.height
                                  - notificationsReference.frameInset))
        : Math.max(1, (screen ? screen.height : 1440) - visualBottomGap)
    readonly property int effectivePanelLeftMargin:
        resizeLevel === resizeSteps.length - 1 ? glowGutter : panelLeftMargin
    readonly property int effectiveBottomGlowGutter:
        resizeLevel === resizeSteps.length - 1 ? visualBottomGap : glowGutter
    readonly property int normalWidthBudget: Math.max(1, (screen ? screen.width : 2560)
                                                        - panelLeftMargin - glowGutter)
    readonly property int heightBudget: Math.max(1, visualBottomY - panelTopMargin - topGlowGutter)
    readonly property int fullWidthBudget: Math.max(1, (screen ? screen.width : 2560) - 2 * glowGutter)
    readonly property int panelWidth: sizeTick === 100 ? fullWidthBudget : normalSize.width
    readonly property int panelHeight: sizeTick === 100 ? heightBudget : normalSize.height
    readonly property var managedSizeIds: ["compact", "standard", "large", "fullscreen"]
    readonly property var sizeTicks: [0, 33, 67, 100]
    // Stay inside the regular viewport through 99%. FULL retains its
    // longstanding discrete change of placement and bottom alignment.
    readonly property var sizeStops: resizeSteps.map((size, i) => ({
        tick: sizeTicks[i],
        label: i === 3 ? "FULL" : managedSizeIds[i].toUpperCase(),
        width: Math.min(size.width, normalWidthBudget),
        height: Math.min(size.height, heightBudget)
    }))
    readonly property var normalSize: ResizeCurve.sample(sizeTick, sizeStops) || sizeStops[1]
    function requestSizeTick(tick) {
        if (!menuOpen || !placement.ready || placement.dimensionLocked || !ResizeCurve.validTick(tick) || tick === sizeTick
                || (gitChromeFrame.managedManagementOpen && !gitChromeFrame.managedManagementOwnerActive))
            return false;
        sizeTick = tick;
        return true;
    }
    function requestWindowSize(level) {
        const index = managedSizeIds.indexOf(level);
        return index >= 0 && requestSizeTick(sizeTicks[index]);
    }
    function stepWindowSize(delta) {
        if (delta !== -1 && delta !== 1)
            return false;
        const next = delta > 0 ? sizeTicks.find(tick => tick > sizeTick)
            : sizeTicks.slice().reverse().find(tick => tick < sizeTick);
        return requestSizeTick(next);
    }

    implicitWidth: panelWidth + glowGutter * 2
    implicitHeight: panelHeight + topGlowGutter + effectiveBottomGlowGutter

    ManagedTopLeftPlacement {
        id:placement
        widgetId:"git";geometryStore:root.geometryStore;outputScreen:root.screen;open:root.menuOpen
        movable:root.sizeTick!==100
        footprint:({width:root.implicitWidth,height:root.implicitHeight})
        usableArea:root.screen?({x:0,y:0,width:root.screen.width,height:root.screen.height}):null
        defaultOrigin: Qt.point(root.effectivePanelLeftMargin-root.glowGutter,root.panelTopMargin)
        storedLevel:root.sizeTick===0?"compact":root.sizeTick===33?"expanded":root.sizeTick===67?"large":""
        restoreLevel:level=>{root.sizeTick=level==="compact"?0:level==="expanded"?33:67;return true;}
    }
    anchors {
        top: true
        bottom: false
        left: true
        right: false
    }

    margins {
        top: placement.top
        left: placement.left
        right: 0
        bottom: 0
    }

    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus:
        !root.menuOpen || !root.keyboardActive
        ? WlrKeyboardFocus.None
        : root.keyboardLock
        ? WlrKeyboardFocus.Exclusive
        : WlrKeyboardFocus.OnDemand

    color: "transparent"
    surfaceFormat.opaque: false
    // Live opening/closing A/B test (October 13, 2026) reproduced crashes
    // under repeated unmap/remap. Keep the surface mapped while closed.
    // Closed interaction stays disabled via the zero-size input mask.
    visible: true

    mask: Region {
        x: 0
        y: 0
        width: root.menuOpen ? root.width : 0
        height: root.menuOpen ? root.height : 0
    }

    // Stable keyboard home for Git. Editors/dials may temporarily take
    // focus, but ordinary Git navigation always has somewhere to return.
    Item {
        id: gitKeyboardFocusAnchor

        Keys.onShortcutOverride: function(event) {
            root.traceFocusNavigation("shortcut-override", event);
            event.accepted = false;
        }
        Keys.onPressed: function(event) {
            root.traceFocusNavigation("pressed", event);
            // Preserve the observed Qt-inactive layer handoff only when an
            // actual Tab key event arrives at this exact local anchor.
            if (!gitKeyboardFocusAnchor.Window.active && root.localMainModeKeysAvailable
                    && (event.key===Qt.Key_Tab||event.key===Qt.Key_Backtab)
                    && (event.modifiers===Qt.NoModifier||event.modifiers===Qt.ShiftModifier)) {
                root.cycleMainMode(event.key===Qt.Key_Backtab||event.modifiers===Qt.ShiftModifier?-1:1);
                event.accepted=true;
                return;
            }
            event.accepted = false;
        }
        onActiveFocusChanged: {
            if (root.focusKeyTraceEnabled && root.menuOpen)
                console.warn("FOCUS_KEY_TRACE // git // anchorFocus="
                             + gitKeyboardFocusAnchor.activeFocus
                             + " windowActive=" + gitKeyboardFocusAnchor.Window.active);
        }

        anchors.fill: parent
        focus:
            root.menuOpen
            && root.keyboardActive
            && !root.activeTextEditor
            && !root.dialControlMode
        enabled: root.menuOpen && root.keyboardActive
        z: -1000
    }

    Shortcut {
        sequence: "Esc"
        context: Qt.ApplicationShortcut
        enabled: root.menuOpen && root.keyboardActive && gitKeyboardFocusAnchor.Window.active
        onActivated: { if (root.gitDiagnosticsOpen) root.gitDiagnosticsOpen=false; else if (!gitChromeFrame.dismissMenus()) root.close(); }
    }

    Shortcut {
        sequence: "Left"
        context: Qt.ApplicationShortcut
        enabled:
            root.menuOpen
            && root.keyboardActive
            && root.menuShortcutFocusAvailable
            && !root.dialControlMode
            && !root.activeTextEditor
        onActivated: root.moveGitKeyboardControl(-1, 0)
    }

    Shortcut {
        sequence: "Right"
        context: Qt.ApplicationShortcut
        enabled:
            root.menuOpen
            && root.keyboardActive
            && root.menuShortcutFocusAvailable
            && !root.dialControlMode
            && !root.activeTextEditor
        onActivated: root.moveGitKeyboardControl(1, 0)
    }

    Shortcut {
        sequence: "Up"
        context: Qt.ApplicationShortcut
        enabled:
            root.menuOpen
            && root.keyboardActive
            && root.menuShortcutFocusAvailable
            && !root.dialControlMode
            && !root.activeTextEditor
        onActivated: root.moveGitKeyboardControl(0, -1)
    }

    Shortcut {
        sequence: "Down"
        context: Qt.ApplicationShortcut
        enabled:
            root.menuOpen
            && root.keyboardActive
            && root.menuShortcutFocusAvailable
            && !root.dialControlMode
            && !root.activeTextEditor
        onActivated: root.moveGitKeyboardControl(0, 1)
    }

    Shortcut {
        sequence: "Return"
        context: Qt.ApplicationShortcut
        enabled: root.menuOpen && root.keyboardActive && root.menuShortcutFocusAvailable && !root.activeTextEditor
        onActivated: root.activateGitKeyboardControl()
    }

    Shortcut {
        sequence: "Enter"
        context: Qt.ApplicationShortcut
        enabled: root.menuOpen && root.keyboardActive && root.menuShortcutFocusAvailable && !root.activeTextEditor
        onActivated: root.activateGitKeyboardControl()
    }

    // Shared navigation: Tab cycles the two primary Git/ GitHub pages.
    // Ctrl+Left/Right cycles the visible lower mode rail. Local Back and
    // nested context arrows remain owned by their original handlers.
    // ApplicationShortcut remains for the existing dispatch path, but real Qt
    // active-window and editor eligibility are now required. An inactive
    // layer handoff must recover focus; it must not steal another editor.
    Shortcut {
        sequence: "Tab"
        context: Qt.ApplicationShortcut
        enabled: root.standardModeKeysAvailable
        onActivated: root.cycleMainMode(1)
    }

    Shortcut {
        sequence: "Shift+Tab"
        context: Qt.ApplicationShortcut
        enabled: root.standardModeKeysAvailable
        onActivated: root.cycleMainMode(-1)
    }

    Shortcut {
        sequence: "Ctrl+Left"
        context: Qt.WindowShortcut
        enabled: root.standardModeKeysAvailable
        onActivated: root.cycleVisibleSubMode(-1)
    }

    Shortcut {
        sequence: "Ctrl+Right"
        context: Qt.WindowShortcut
        enabled: root.standardModeKeysAvailable
        onActivated: root.cycleVisibleSubMode(1)
    }

    // Shift horizontal arrows now own the *nested top Sub Mode* level,
    // rather than accidentally repeating the Main Mode shortcut.
    Shortcut {
        sequence: "Shift+Left"
        context: Qt.WindowShortcut
        enabled: root.topSubModeKeysAvailable
        onActivated: root.cycleTopSubMode(-1)
    }

    // Legacy Git primary-page aliases remain, but respect editor/overlay
    // ownership just like the new Tab grammar.
    Shortcut {
        sequence: "Shift+Up"
        context: Qt.WindowShortcut
        enabled: root.standardModeKeysAvailable
        onActivated: root.selectPrimaryMode(-1)
    }

    Shortcut {
        sequence: "Shift+Right"
        context: Qt.WindowShortcut
        enabled: root.topSubModeKeysAvailable
        onActivated: root.cycleTopSubMode(1)
    }

    Shortcut {
        sequence: "Shift+Down"
        context: Qt.WindowShortcut
        enabled: root.standardModeKeysAvailable
        onActivated: root.selectPrimaryMode(1)
    }

    Shortcut {
        sequence: "Alt+Left"
        context: Qt.ApplicationShortcut
        enabled:
            root.menuOpen
            && root.keyboardActive
            && root.menuShortcutFocusAvailable
            && root.activePage === "git"
            && root.gitCanGoBack
            && !root.activeTextEditor
        onActivated: root.goBackGitNavigation()
    }

    Shortcut {
        sequence: "Alt+Left"
        context: Qt.ApplicationShortcut
        enabled: root.menuOpen && root.keyboardActive && root.menuShortcutFocusAvailable && root.activePage === "github"
        onActivated: root.selectBottomMode(-1)
    }

    Shortcut {
        sequence: "Alt+Up"
        context: Qt.ApplicationShortcut
        enabled: root.menuOpen && root.keyboardActive && root.menuShortcutFocusAvailable && root.activePage === "github"
        onActivated: root.selectBottomMode(-1)
    }

    Shortcut {
        sequence: "Alt+Right"
        context: Qt.ApplicationShortcut
        enabled: root.menuOpen && root.keyboardActive && root.menuShortcutFocusAvailable && root.activePage === "github"
        onActivated: root.selectBottomMode(1)
    }

    Shortcut {
        sequence: "Alt+Down"
        context: Qt.ApplicationShortcut
        enabled: root.menuOpen && root.keyboardActive && root.menuShortcutFocusAvailable && root.activePage === "github"
        onActivated: root.selectBottomMode(1)
    }

    Shortcut {
        sequence: "Shift+S"
        context: Qt.ApplicationShortcut
        enabled: root.menuOpen && root.keyboardActive && root.menuShortcutFocusAvailable && !root.activeTextEditor
        onActivated: root.invokeGitHotkey("STATUS")
    }

    Shortcut {
        sequence: "Shift+D"
        context: Qt.ApplicationShortcut
        enabled: root.menuOpen && root.keyboardActive && root.menuShortcutFocusAvailable && !root.activeTextEditor
        onActivated: root.invokeGitHotkey("DIFF")
    }

    Shortcut {
        sequence: "Shift+F"
        context: Qt.ApplicationShortcut
        enabled: root.menuOpen && root.keyboardActive && root.menuShortcutFocusAvailable && !root.activeTextEditor
        onActivated: root.invokeGitHotkey("LOG")
    }

    Shortcut {
        sequence: "Shift+R"
        context: Qt.ApplicationShortcut
        enabled: root.menuOpen && root.keyboardActive && root.menuShortcutFocusAvailable && !root.activeTextEditor
        onActivated: root.invokeGitHotkey("REFRESH")
    }

    Shortcut {
        sequence: "Shift+G"
        context: Qt.ApplicationShortcut
        enabled: root.menuOpen && root.keyboardActive && root.menuShortcutFocusAvailable && !root.activeTextEditor
        onActivated: root.invokeGitHotkey("LAZYGIT")
    }

    Shortcut {
        sequence: "Shift+X"
        context: Qt.ApplicationShortcut
        enabled: root.menuOpen && root.keyboardActive && root.menuShortcutFocusAvailable && !root.activeTextEditor
        onActivated: root.invokeGitHotkey("PULL")
    }

    Shortcut {
        sequence: "Shift+U"
        context: Qt.ApplicationShortcut
        enabled: root.menuOpen && root.keyboardActive && root.menuShortcutFocusAvailable && !root.activeTextEditor
        onActivated: root.invokeGitHotkey("UP")
    }

    Shortcut {
        sequence: "Shift+P"
        context: Qt.ApplicationShortcut
        enabled: root.menuOpen && root.keyboardActive && root.menuShortcutFocusAvailable && !root.activeTextEditor
        onActivated: root.invokeGitHotkey("PUSH")
    }

    function restoreGitKeyboardFocus(requestSurface) {
        if (!root.menuOpen || !root.keyboardActive)
            return;

        Qt.callLater(function() {
            if (!root.menuOpen
                    || !root.keyboardActive
                    || MenuFocus.protectedFocus(root.activeFocusItem)
                    || root.activeTextEditor
                    || root.dialControlMode)
                return;

            gitKeyboardFocusAnchor.forceActiveFocus();
        });
    }

    function registerGitKeyboardControl(item) {
        if (!item || gitKeyboardControls.indexOf(item) >= 0)
            return;

        const next = gitKeyboardControls.slice();
        next.push(item);
        gitKeyboardControls = next;
    }

    function unregisterGitKeyboardControl(item) {
        const index = gitKeyboardControls.indexOf(item);

        if (index < 0)
            return;

        const next = gitKeyboardControls.slice();
        next.splice(index, 1);
        gitKeyboardControls = next;

        if (gitKeyboardControl === item) {
            gitKeyboardControl = null;
            dialControlMode = false;
        }
    }

    function gitControlIsDial(item) {
        return !!item && typeof item.stepIndex === "function";
    }

    function gitControlVisible(item) {
        if (!item)
            return false;

        let node = item;

        while (node && node !== frame) {
            if (node.visible === false || Number(node.opacity) <= 0)
                return false;

            node = node.parent;
        }

        return node === frame;
    }

    function gitControlEnabled(item) {
        if (!item || !gitControlVisible(item))
            return false;

        if (gitControlIsDial(item))
            return !!item.interactive;

        if (item.keyboardNavigable === false)
            return false;

        if (typeof item.enabledAction !== "undefined")
            return !!item.enabledAction;

        return true;
    }

    function availableGitKeyboardControls() {
        const available = [];

        for (let i = 0; i < gitKeyboardControls.length; ++i) {
            const item = gitKeyboardControls[i];

            if (gitControlEnabled(item))
                available.push(item);
        }

        return available;
    }

    function firstGitKeyboardControl() {
        const available = availableGitKeyboardControls();

        if (available.length === 0)
            return null;

        let best = available[0];
        let bestPoint = best.mapToItem(
            frame,
            best.width / 2,
            best.height / 2
        );

        for (let i = 1; i < available.length; ++i) {
            const candidate = available[i];
            const point = candidate.mapToItem(
                frame,
                candidate.width / 2,
                candidate.height / 2
            );

            if (point.y < bestPoint.y - 2
                    || (
                        Math.abs(point.y - bestPoint.y) <= 2
                        && point.x < bestPoint.x
                    )) {
                best = candidate;
                bestPoint = point;
            }
        }

        return best;
    }

    function ensureGitKeyboardControl() {
        if (gitControlEnabled(gitKeyboardControl))
            return;

        gitKeyboardControl = firstGitKeyboardControl();
        gitSelectorSource = "keyboard";
        dialControlMode = false;
    }

    function selectGitControlFromMouse(item) {
        if (!gitControlEnabled(item))
            return;

        gitKeyboardControl = item;
        gitSelectorSource = "mouse";

        if (dialControlMode && !gitControlIsDial(item))
            dialControlMode = false;
    }

    function clearGitKeyboardControl() {
        if (gitControlIsDial(gitKeyboardControl))
            gitKeyboardControl.focus = false;

        gitKeyboardControl = null;
        gitSelectorSource = "keyboard";
        dialControlMode = false;
    }

    function moveGitKeyboardControl(dx, dy) {
        if (dialControlMode)
            return;

        ensureGitKeyboardControl();
        gitSelectorSource = "keyboard";

        const current = gitKeyboardControl;

        if (!current)
            return;

        const available = availableGitKeyboardControls();
        const currentPoint = current.mapToItem(
            frame,
            current.width / 2,
            current.height / 2
        );

        // LOCAL Git has two explicit action rows. Vertical movement is the
        // only way to cross between them; horizontal movement stays in-row.
        const currentRow =
            typeof current.keyboardRow !== "undefined"
            ? Number(current.keyboardRow)
            : -1;

        if (Number(dy || 0) !== 0 && currentRow >= 0) {
            const targetRow =
                currentRow + (Number(dy) < 0 ? -1 : 1);
            let rowBest = null;
            let rowBestDistance = Number.MAX_VALUE;

            for (let i = 0; i < available.length; ++i) {
                const candidate = available[i];

                if (typeof candidate.keyboardRow === "undefined"
                        || Number(candidate.keyboardRow) !== targetRow)
                    continue;

                const point = candidate.mapToItem(
                    frame,
                    candidate.width / 2,
                    candidate.height / 2
                );
                const distance = Math.abs(point.x - currentPoint.x);

                if (distance < rowBestDistance) {
                    rowBest = candidate;
                    rowBestDistance = distance;
                }
            }

            if (rowBest)
                gitKeyboardControl = rowBest;

            return;
        }

        const horizontal = Number(dx || 0) !== 0;
        let best = null;
        let bestScore = Number.MAX_VALUE;

        for (let i = 0; i < available.length; ++i) {
            const candidate = available[i];

            if (candidate === current)
                continue;

            // Left/Right never crosses an explicit action-row boundary.
            if (horizontal && currentRow >= 0) {
                if (typeof candidate.keyboardRow === "undefined"
                        || Number(candidate.keyboardRow) !== currentRow)
                    continue;
            }

            const point = candidate.mapToItem(
                frame,
                candidate.width / 2,
                candidate.height / 2
            );
            const deltaX = point.x - currentPoint.x;
            const deltaY = point.y - currentPoint.y;

            if (dx < 0 && deltaX >= -2)
                continue;
            if (dx > 0 && deltaX <= 2)
                continue;
            if (dy < 0 && deltaY >= -2)
                continue;
            if (dy > 0 && deltaY <= 2)
                continue;

            const primary = horizontal
                ? Math.abs(deltaX)
                : Math.abs(deltaY);
            const secondary = horizontal
                ? Math.abs(deltaY)
                : Math.abs(deltaX);
            const score = primary * 1000 + secondary;

            if (score < bestScore) {
                best = candidate;
                bestScore = score;
            }
        }

        if (best)
            gitKeyboardControl = best;
    }

    function activateGitKeyboardControl() {
        ensureGitKeyboardControl();
        gitSelectorSource = "keyboard";

        const item = gitKeyboardControl;

        if (!gitControlEnabled(item))
            return;

        if (gitControlIsDial(item)) {
            dialControlMode = !dialControlMode;

            if (dialControlMode) {
                item.forceActiveFocus();
            } else {
                item.focus = false;
                root.restoreGitKeyboardFocus(false);
            }

            return;
        }

        if (typeof item.activateFromGitKeyboard === "function")
            item.activateFromGitKeyboard();
        else
            item.triggered();
    }

    function selectPrimaryMode(direction) {
        const target = Number(direction || 0) < 0
            ? "git"
            : "github";

        if (target === activePage)
            return;

        clearGitKeyboardControl();

        if (target === "git")
            showGitPage();
        else
            showGithubPage();

        Qt.callLater(ensureGitKeyboardControl);
        root.restoreGitKeyboardFocus(false);
    }

    function cycleMainMode(direction) {
        // This method is called directly by the existing Tab shortcuts.
        // Log the real navigation dispatch without replacing their bindings.
        const tracing = root.focusKeyTraceEnabled;
        const started = tracing ? Date.now() : 0;
        const before = root.activePage;
        if (tracing)
            console.warn("FOCUS_KEY_TRACE // git // tab-shortcut-activated"
                         + " tsMs=" + started
                         + " direction=" + direction
                         + " from=" + before
                         + " qtWindowActive=" + gitKeyboardFocusAnchor.Window.active
                         + " anchorActive=" + gitKeyboardFocusAnchor.activeFocus
                         + " keyboardActive=" + root.keyboardActive
                         + " keyboardLock=" + root.keyboardLock);

        // This top-level family has two pages. Both directions move to the
        // other page; the existing opener performs the safe page handoff.
        selectPrimaryMode(root.activePage === "git" ? 1 : -1);
        if (tracing)
            console.warn("FOCUS_KEY_TRACE // git // tab-shortcut-completed"
                         + " tsMs=" + Date.now()
                         + " elapsedMs=" + (Date.now() - started)
                         + " to=" + root.activePage);
    }

    function cycleTopSubMode(direction) {
        if (!topSubModeKeysAvailable)
            return;
        if (root.gitView === "changes")
            gitChangesViewLoader.ensureLoaded().cycleSubMode(direction);
        else if (root.gitView === "history")
            gitHistoryViewLoader.ensureLoaded().cycleSubMode(direction);
        else if (root.gitView === "repository")
            gitRepositoryViewLoader.ensureLoaded().cycleSubMode(direction);

        Qt.callLater(ensureGitKeyboardControl);
    }

    function cycleVisibleSubMode(direction) {
        if (root.activePage === "github") {
            selectBottomMode(direction);
            return;
        }
        if (root.activePage !== "git")
            return;

        const modes = [
            "control", "branches", "changes",
            "history", "repository", "operations"
        ];
        const current = Math.max(0, modes.indexOf(root.gitView));
        const step = Number(direction) < 0 ? -1 : 1;
        const target = modes[(current + step + modes.length) % modes.length];

        clearGitKeyboardControl();
        if (target === "control") showGitControl();
        else if (target === "branches") showGitBranches();
        else if (target === "changes") showGitChanges();
        else if (target === "history") showGitHistory();
        else if (target === "repository") showGitRepository();
        else if (target === "operations") showGitOperations();

        Qt.callLater(ensureGitKeyboardControl);
        root.restoreGitKeyboardFocus(false);
    }

    function selectBottomMode(direction) {
        if (activePage !== "github")
            return;

        const modes = [
            "control",
            "library",
            "profile",
            "projects",
            "issues",
            "pulls"
        ];
        let index = modes.indexOf(githubView);

        if (index < 0)
            index = 0;

        index =
            (
                index
                + (Number(direction || 0) < 0 ? -1 : 1)
                + modes.length
            )
            % modes.length;

        const target = modes[index];

        clearGitKeyboardControl();

        if (target === "control")
            showGithubControl();
        else if (target === "library")
            showGithubLibrary();
        else if (target === "profile")
            showGithubProfile();
        else if (target === "projects")
            showGithubProjects();
        else if (target === "issues")
            showGithubIssues();
        else
            showGithubPulls();

        Qt.callLater(ensureGitKeyboardControl);
        root.restoreGitKeyboardFocus(false);
    }

    function invokeGitHotkey(actionName) {
        if (!menuOpen)
            return;

        const action = String(actionName || "");

        if (action === "REFRESH") {
            if (activePage === "github") {
                if (githubView === "profile")
                    gitService.discoverRepos();
                else if (githubView === "projects")
                    githubProjectsService.refreshProjects();
                else if (githubView === "issues") {
                    if (root.issueControlOpen) {
                        const view = issueControlViewLoader.ensureLoaded();
                        if (view) view.refreshFacts();
                    }
                    else
                        githubWorkItemsService.refreshIssues(
                            gitService.repoRemoteSlug
                        );
                }
                else if (githubView === "pulls") {
                    if (root.pullRequestControlOpen) {
                        const view = pullRequestControlViewLoader.ensureLoaded();
                        if (view) view.refreshFacts();
                    }
                    else
                        githubWorkItemsService.refreshPulls(
                            gitService.repoRemoteSlug
                        );
                }
                else
                    githubService.refresh();
            } else {
                gitService.discoverRepos();
            }

            return;
        }

        if (activePage !== "git")
            return;

        if (action === "FETCH") {
            if (!gitService.actionBusy)
                gitService.runSyncAction("fetch");

            return;
        }

        if (action === "PULL") {
            if (gitService.actionBusy)
                return;

            if (!gitService.repoIsLocal) {
                if (gitService.repoRemoteSlug)
                    gitService.runSyncAction("clone");
            } else if (gitService.pullSourceTargetValid) {
                gitService.runSyncAction("pull");
            }

            return;
        }

        if (action === "UP") {
            if (!gitService.actionBusy && gitService.repoIsLocal)
                gitService.cyclePullSource();

            return;
        }

        if (action === "PUSH") {
            if (!gitService.actionBusy
                    && gitService.repoIsLocal
                    && !gitService.localTrackCheckoutMode
                    && !!gitService.selectedRemoteBranch)
                gitService.runSyncAction("push");

            return;
        }

        if (action === "STATUS") {
            gitService.runReadAction("status");
            return;
        }

        if (action === "DIFF") {
            gitService.runReadAction("diff");
            return;
        }

        if (action === "LOG") {
            gitService.runReadAction("log");
            return;
        }

        if (action === "LAZYGIT")
            gitService.launchLazygit();
    }

    function releaseTextFocusAt(item, x, y) {
        const focused = root.activeTextEditor;

        if (!focused || typeof focused.mapFromItem !== "function")
            return;

        const local = focused.mapFromItem(item, x, y);
        const inside =
            local.x >= 0
            && local.y >= 0
            && local.x <= focused.width
            && local.y <= focused.height;

        if (!inside) {
            focused.deselect();
            focused.focus = false;
            root.activeTextEditor = null;
            root.restoreGitKeyboardFocus(false);
        }
    }

    function open() {
        root.keyboardOwnershipRequested();
        root.menuOpen = true;
    }

    function close() {
        root.gitDiagnosticsOpen=false;
        root.localTargetMenuOpen = false;
        root.remoteTargetMenuOpen = false;
        root.menuOpen = false;
    }

    function stopDialFxDemo() {
        dialFxDemoTimer.stop();
        dialFxDemoRunning = false;
        dialFxDemoStage = -1;
        if (!factoryIgnitionControl) return;
        factoryIgnitionControl.loadingState = "idle";
        factoryIgnitionControl.loadingProgress = -1;
        factoryIgnitionControl.persistentFailure = false;
    }

    function nextDialFxDemoStage() {
        if (!factoryIgnitionControl || !menuOpen || activePage !== "github" || githubView !== "control") {
            stopDialFxDemo();
            return;
        }
        dialFxDemoStage++;
        // Loop the preview while enabled so there is time to observe every
        // phase in the actual Git menu; clicking the button stops it.
        if (dialFxDemoStage >= 5)
            dialFxDemoStage = 0;
        factoryIgnitionControl.loadingState = "idle";
        factoryIgnitionControl.loadingProgress = -1;
        factoryIgnitionControl.persistentFailure = false;
        if (dialFxDemoStage === 0) {
            factoryIgnitionControl.loadingState = "loading";
            dialFxDemoTimer.interval = 3000;
        } else if (dialFxDemoStage === 1) {
            factoryIgnitionControl.loadingProgress = 0.5;
            factoryIgnitionControl.loadingState = "loading";
            dialFxDemoTimer.interval = 2600;
        } else if (dialFxDemoStage === 2) {
            factoryIgnitionControl.loadingState = "success";
            dialFxDemoTimer.interval = 1800;
        } else if (dialFxDemoStage === 3) {
            factoryIgnitionControl.loadingState = "error";
            dialFxDemoTimer.interval = 1800;
        } else if (dialFxDemoStage === 4) {
            factoryIgnitionControl.persistentFailure = true;
            factoryIgnitionControl.loadingState = "error";
            dialFxDemoTimer.interval = 2500;
        } else {
            stopDialFxDemo();
            return;
        }
        dialFxDemoTimer.restart();
    }

    function startDialFxDemo() {
        if (!factoryIgnitionControl) return;
        stopDialFxDemo();
        dialFxDemoRunning = true;
        nextDialFxDemoStage();
    }

    Timer {
        id: dialFxDemoTimer
        repeat: false
        onTriggered: root.nextDialFxDemoStage()
    }

    onActivePageChanged: {
        if (activePage !== "github") {
            pullsPrewarmTimer.stop();
            if (dialFxDemoRunning)
                stopDialFxDemo();
            dialVariantsPreviewOpen = false;
        }
    }

    onGithubViewChanged: {
        if (githubView !== "control") {
            if (dialFxDemoRunning)
                stopDialFxDemo();
            dialVariantsPreviewOpen = false;
        }
    }

    function toggle() {
        if (root.menuOpen)
            root.close();
        else
            root.open();
    }

    function gitNavigationContextLabel(context) {
        const ctx = context || {};
        const view = String(ctx.view || "control");

        if (view === "branches") {
            const branch = String(ctx.branch || "");
            const sha = String(ctx.sha || "");
            return (
                "BRANCHES"
                + (branch ? " // " + branch : "")
                + (!branch && sha ? " // " + sha.slice(0, 10) : "")
            );
        }

        if (view === "changes") {
            const path = String(ctx.path || "");
            return "CHANGES" + (path ? " // " + path : "");
        }

        if (view === "history") {
            const history = ctx.history || {};
            const subMode = String(history.subMode || "log").toUpperCase();
            const queryPath = String(history.queryPath || "");
            const sha = String(history.selectedSha || "");
            const scopeRef = String(history.scopeRef || "ALL");
            let detail = "";

            if (subMode === "QUERY" && queryPath)
                detail = queryPath;
            else if (sha)
                detail = sha.slice(0, 10);
            else if (scopeRef && scopeRef !== "ALL")
                detail = scopeRef
                    .replace("refs/heads/", "")
                    .replace("refs/tags/", "");

            return (
                "HISTORY // "
                + subMode
                + (detail ? " // " + detail : "")
            );
        }

        if (view === "repository") {
            const subMode = String(ctx.subMode || "");
            return (
                "REPOSITORY"
                + (subMode ? " // " + subMode.toUpperCase() : "")
            );
        }

        return "CONTROL";
    }

    function captureGitNavigationContext() {
        if (root.gitView === "branches") {
            return {
                view: "branches",
                branch: String(gitBranchesViewLoader.ensureLoaded().selectedBranch || ""),
                sha: String(gitBranchesViewLoader.ensureLoaded().selectedSha || "")
            };
        }

        if (root.gitView === "changes") {
            return {
                view: "changes",
                path: String(gitChangesViewLoader.ensureLoaded().selectedPath || ""),
                subMode: String(gitChangesViewLoader.ensureLoaded().subMode || "files")
            };
        }

        if (root.gitView === "history") {
            return {
                view: "history",
                history: gitHistoryViewLoader.ensureLoaded().navigationContext()
            };
        }

        if (root.gitView === "repository") {
            return {
                view: "repository",
                subMode: String(gitRepositoryViewLoader.ensureLoaded().subMode || "remotes")
            };
        }

        return { view: "control" };
    }

    function clearGitNavigation() {
        root.gitNavigationStack = [];
    }

    function pushGitNavigationContext() {
        if (root.activePage !== "git")
            return;

        const context = root.captureGitNavigationContext();
        const next = root.gitNavigationStack.slice();

        next.push(context);

        while (next.length > 12)
            next.shift();

        root.gitNavigationStack = next;
    }

    function restoreGitNavigationContext(context) {
        const ctx = context || {};
        const view = String(ctx.view || "control");

        root.localTargetMenuOpen = false;
        root.remoteTargetMenuOpen = false;
        root.activePage = "git";
        root.gitView = view;

        if (view === "branches") {
            gitBranchesViewLoader.ensureLoaded().focusContext(
                String(ctx.branch || ""),
                String(ctx.sha || "")
            );
            branchWorkspaceService.refresh();
            return;
        }

        if (view === "changes") {
            const path = String(ctx.path || "");
            gitChangesViewLoader.ensureLoaded().subMode = String(ctx.subMode || "files");

            if (path)
                gitChangesViewLoader.ensureLoaded().focusPath(path);

            changesService.refresh();
            return;
        }

        if (view === "history") {
            gitService.refresh();
            gitHistoryViewLoader.ensureLoaded().restoreNavigationContext(
                ctx.history || {}
            );
            return;
        }

        if (view === "repository") {
            gitRepositoryViewLoader.ensureLoaded().subMode =
                String(ctx.subMode || "remotes");
            repositoryService.refresh();
            branchWorkspaceService.refresh();
            return;
        }

        root.gitView = "control";
        gitService.refresh();
    }

    function goBackGitNavigation() {
        if (!root.gitCanGoBack)
            return;

        const next = root.gitNavigationStack.slice();
        const context = next.pop();

        root.gitNavigationStack = next;
        root.restoreGitNavigationContext(context);
    }

    function gitSnapshotFresh() {
        const elapsedSincePublish = Date.now() - root.lastGitPublishedAtMs;
        return gitService.available
            && !gitService.lastError
            && root.lastGitPublishedRepoPath === gitService.repoPath
            && root.lastGitPublishedAtMs > 0
            && elapsedSincePublish >= 0
            && elapsedSincePublish < root.passiveGitOpenFreshnessMs;
    }

    function ensureGitSnapshot() {
        if (!gitService.repoPath) {
            gitService.discoverRepos();
            return;
        }
        if (!root.gitSnapshotFresh() && !gitService.refreshing)
            gitService.refresh();
    }

    function githubSnapshotFresh() {
        const elapsedSincePublish = Date.now() - root.lastGithubPublishedAtMs;
        return githubService.available
            && !githubService.lastError
            && root.lastGithubPublishedRepoSlug === githubService.repoSlug
            && root.lastGithubPublishedAtMs > 0
            && elapsedSincePublish >= 0
            && elapsedSincePublish < root.passiveGithubPageFreshnessMs;
    }

    function ensureGithubSnapshot() {
        if (githubService.refreshing || root.githubSnapshotFresh())
            return;

        // Do not repeatedly spawn PX probes for an invalid origin while
        // someone switches tabs. A newly valid slug still refreshes.
        if (!githubService.repoSlug
                && githubService.lastError === "ORIGIN IS NOT A GITHUB REPOSITORY")
            return;

        githubService.refresh();
    }

    function showGitPage() {
        root.workflowMenuOpen = false;
        root.localTargetMenuOpen = false;
        root.runInspectorOpen = false;
        root.activePage = "git";
        root.ensureGitSnapshot();

        if (root.gitView === "branches")
            branchWorkspaceService.refresh();
        else if (root.gitView === "changes")
            changesService.refresh();
        else if (root.gitView === "history")
            historyService.refresh(historyService.selectedRef || "ALL");
        else if (root.gitView === "repository") {
            repositoryService.refresh();
            branchWorkspaceService.refresh();
        }
    }

    function showGitControl() {
        root.clearGitNavigation();
        root.localTargetMenuOpen = false;
        root.remoteTargetMenuOpen = false;
        root.gitView = "control";
    }

    function showGitBranches() {
        root.clearGitNavigation();
        root.localTargetMenuOpen = false;
        root.remoteTargetMenuOpen = false;
        root.gitView = "branches";
        branchWorkspaceService.refresh();
    }

    function showGitChanges() {
        root.clearGitNavigation();
        root.localTargetMenuOpen = false;
        root.remoteTargetMenuOpen = false;
        root.gitView = "changes";
        changesService.refresh();
    }

    function showGitHistory() {
        root.clearGitNavigation();
        root.localTargetMenuOpen = false;
        root.remoteTargetMenuOpen = false;
        root.gitView = "history";
        // Ordinary mode navigation shares the existing passive snapshot policy.
        // Explicit refresh and contextual navigation retain their own requests.
        root.ensureGitSnapshot();
        historyService.refresh(historyService.selectedRef || "ALL");
    }

    function showGitRepository() {
        root.clearGitNavigation();
        root.localTargetMenuOpen = false;
        root.remoteTargetMenuOpen = false;
        root.gitView = "repository";
        repositoryService.refresh();
        branchWorkspaceService.refresh();
    }

    function showGitOperations() {
        root.clearGitNavigation();
        root.localTargetMenuOpen = false;
        root.remoteTargetMenuOpen = false;
        root.gitView = "operations";
    }

    function openHistoryForBranch(branchName) {
        const branch = String(branchName || "").trim();

        if (!branch)
            return;

        root.pushGitNavigationContext();
        root.localTargetMenuOpen = false;
        root.remoteTargetMenuOpen = false;
        // Branch navigation owns the initial scoped scan. A cold History
        // constructor must not start an ALL scan ahead of it.
        gitHistoryViewLoader.contextualRefreshOwned = true;
        try {
            root.activePage = "git";
            root.gitView = "history";
            gitService.refresh();
            gitHistoryViewLoader.ensureLoaded().openBranchScope(branch);
        } finally {
            gitHistoryViewLoader.contextualRefreshOwned = false;
        }
    }

    function openHistoryForPath(path) {
        const target = String(path || "").trim();

        if (!target)
            return;

        root.pushGitNavigationContext();
        root.localTargetMenuOpen = false;
        root.remoteTargetMenuOpen = false;
        root.activePage = "git";
        root.gitView = "history";
        gitHistoryViewLoader.ensureLoaded().openPathQuery(target);
    }

    function openBlameForPath(path, revision, line) {
        const target = String(path || "").trim();
        const rev = String(revision || "WORKTREE").trim() || "WORKTREE";
        const targetLine = Math.max(0, Number(line || 0));

        if (!target || !blameService.available)
            return false;

        root.activePage = "git";
        root.gitView = "history";
        root.blameOpen = true;
        gitBlameViewLoader.ensureLoaded().pathText = target;
        gitBlameViewLoader.ensureLoaded().revisionText = rev;
        gitBlameViewLoader.ensureLoaded().startLineText =
            targetLine > 0 ? String(targetLine) : "";
        gitBlameViewLoader.ensureLoaded().endLineText =
            targetLine > 0 ? String(targetLine) : "";

        return gitBlameViewLoader.ensureLoaded().requestLoad();
    }

    function closeBlame() {
        root.blameOpen = false;
    }

    function openCommitFromBlame(sha) {
        const commit = String(sha || "").trim();

        if (!commit)
            return false;

        root.blameOpen = false;
        root.activePage = "git";
        root.gitView = "history";
        gitHistoryViewLoader.ensureLoaded().inspectorMode = "detail";
        gitHistoryViewLoader.ensureLoaded().selectCommit(commit, "");
        return true;
    }

    function openHistoryFromBlame(sha, path, line) {
        const commit = String(sha || "").trim();
        const target = String(path || "").trim();

        if (!commit)
            return false;

        root.blameOpen = false;
        root.activePage = "git";
        root.gitView = "history";
        gitHistoryViewLoader.ensureLoaded().selectCommit(commit, "");

        if (target) {
            gitHistoryViewLoader.ensureLoaded().inspectorMode = "file";
            historyService.showFileDiff(commit, target);
        }

        return true;
    }

    function openChangesForPath(path) {
        const target = String(path || "").trim();

        root.pushGitNavigationContext();
        root.localTargetMenuOpen = false;
        root.remoteTargetMenuOpen = false;
        root.activePage = "git";
        root.gitView = "changes";

        if (target)
            gitChangesViewLoader.ensureLoaded().focusPath(target);

        changesService.refresh();
    }

    function openBranchesForContext(branchName, sha) {
        const branch = String(branchName || "").trim();
        const commit = String(sha || "").trim();

        if (!branch && !commit)
            return;

        root.pushGitNavigationContext();
        root.localTargetMenuOpen = false;
        root.remoteTargetMenuOpen = false;
        root.activePage = "git";
        root.gitView = "branches";
        gitBranchesViewLoader.ensureLoaded().focusContext(branch, commit);
        branchWorkspaceService.refresh();
    }

    // A single demand-bound snapshot per selector. Hidden dropdowns must
    // not query, sort or materialize branch delegates.
    readonly property bool controlPageDemand:
        root.menuOpen && root.activePage === "git" && root.gitView === "control"
        && root.openContentReady
    readonly property var localTargetRows:
        controlPageDemand && root.localTargetMenuOpen ? root.localTargetResults() : []
    readonly property var remoteTargetRows:
        controlPageDemand && root.remoteTargetMenuOpen ? root.remoteTargetResults(7) : []
    readonly property var controlRemoteActivity:
        controlPageDemand ? root.remoteActivityPoints() : []
    readonly property var controlLocalActivity:
        controlPageDemand && root.localTargetMenuOpen ? root.localActivityPoints() : []

    function localTargetResults() {
        const count = gitService.localBranchCount;
        const revision = gitService.topologyRevision;
        return gitService.fuzzyLocalMatches(
            root.localTargetQuery,
            Math.max(1, count)
        );
    }

    function remoteTargetResults(limit) {
        const count = gitService.remoteBranchCount;
        const revision = gitService.topologyRevision;
        return gitService.fuzzyRemoteMatches(
            root.remoteTargetQuery,
            Math.max(1, Number(limit || count))
        );
    }

    function showTrackChoice() {
        const query = String(root.localTargetQuery || "")
            .trim()
            .toLowerCase();

        return !query
            || "track".indexOf(query) === 0
            || query.indexOf("track") === 0
            || query.indexOf("checkout") === 0;
    }

    function recentGlowIntensity(rank) {
        const index = Number(rank || 0);

        if (index <= 0)
            return 0.92;
        if (index === 1)
            return 0.80;
        if (index === 2)
            return 0.68;
        if (index === 3)
            return 0.58;

        return 0.50;
    }

    function remoteActivityPoints() {
        const candidates = [];
        const count = gitService.remoteBranchCount;
        const revision = gitService.topologyRevision;

        for (let i = 0; i < count; ++i) {
            const row = gitService.remoteBranchAt(i);
            if (!row)
                continue;

            const unpulled = Number(row.unpulledCount || 0);
            if (unpulled <= 0)
                continue;

            candidates.push({
                index: i,
                unpulledCount: unpulled,
                lastChangedEpoch: Number(row.lastChangedEpoch || 0),
                label: String(row.name || "")
            });
        }

        candidates.sort(function(a, b) {
            if (a.lastChangedEpoch !== b.lastChangedEpoch)
                return b.lastChangedEpoch - a.lastChangedEpoch;
            return a.label.localeCompare(b.label);
        });

        const points = candidates.slice(0, 5);

        for (let i = 0; i < points.length; ++i)
            points[i].intensity = root.recentGlowIntensity(i);

        return points;
    }

    function remoteRecentRank(branchName) {
        const needle = String(branchName || "");
        const points = root.controlRemoteActivity;

        for (let i = 0; i < points.length; ++i) {
            if (String(points[i].label || "") === needle)
                return i;
        }

        return -1;
    }

    function localActivityPoints() {
        const rows = root.localTargetRows;
        const candidates = [];

        for (let i = 0; i < rows.length; ++i) {
            const unpulled = Number(rows[i].unpulledCount || 0);
            if (unpulled <= 0)
                continue;

            candidates.push({
                rowIndex: i,
                unpulledCount: unpulled,
                lastChangedEpoch: Number(rows[i].lastChangedEpoch || 0),
                name: String(rows[i].name || "")
            });
        }

        candidates.sort(function(a, b) {
            if (a.lastChangedEpoch !== b.lastChangedEpoch)
                return b.lastChangedEpoch - a.lastChangedEpoch;
            return a.name.localeCompare(b.name);
        });

        const points = candidates.slice(0, 5);

        for (let i = 0; i < points.length; ++i)
            points[i].intensity = root.recentGlowIntensity(i);

        return points;
    }

    function scrollLocalResultIntoView(rowIndex) {
        const trackOffset = root.showTrackChoice() ? 1 : 0;
        const rowY = (Number(rowIndex || 0) + trackOffset) * 30;
        const targetY =
            rowY
            - Math.max(0, localTargetFlick.height - 30) / 2;

        localTargetFlick.contentY =
            Math.max(
                0,
                Math.min(
                    localTargetScrollRail.maxContentY,
                    targetY
                )
            );
    }

    function remoteBranchLeaf(remoteBranch) {
        let value = String(remoteBranch || "").trim();
        value = value.replace(/^refs\/remotes\//, "");

        const slash = value.indexOf("/");
        return slash >= 0 ? value.slice(slash + 1) : value;
    }

    function matchingRemoteForLocal() {
        const localBranch = String(gitService.selectedLocalBranch || "");

        if (!localBranch)
            return "";

        const upstream = String(gitService.selectedLocalUpstream || "");

        if (upstream && root.remoteBranchLeaf(upstream) === localBranch)
            return upstream;

        return "origin/" + localBranch;
    }

    function trackRemoteLocalBranch() {
        if (!gitService.localTrackCheckoutMode)
            return "";

        const remoteBranch = String(
            gitService.selectedRemoteBranch || ""
        );
        const localBranch = root.remoteBranchLeaf(remoteBranch);

        if (!remoteBranch || !localBranch)
            return "";

        return gitService.localIndexOf(localBranch) >= 0
            ? localBranch
            : "";
    }

    function targetsAreMatched() {
        const remoteBranch = String(gitService.selectedRemoteBranch || "");

        if (!remoteBranch || gitService.localTrackCheckoutMode)
            return false;

        const localBranch = String(gitService.selectedLocalBranch || "");
        return !!localBranch
            && root.remoteBranchLeaf(remoteBranch) === localBranch;
    }

    function matchTargetSelectors() {
        if (gitService.actionBusy || gitService.refreshing)
            return;

        if (root.targetMatchSource === "remote") {
            const remoteBranch = String(
                gitService.selectedRemoteBranch || ""
            );
            const localBranch = root.remoteBranchLeaf(remoteBranch);

            if (!remoteBranch || !localBranch)
                return;

            if (gitService.localIndexOf(localBranch) >= 0) {
                if (gitService.selectLocalText(localBranch))
                    localTargetInput.syncDisplay(localBranch);

                gitService.actionTitle = "TARGET MATCH";
                gitService.actionExitCode = 0;
                gitService.actionOutput =
                    "MATCH REMOTE → LOCAL\n"
                    + remoteBranch + " → " + localBranch
                    + "\nSelectors only. LIVE checkout was not changed.";
            } else {
                gitService.selectTrackCheckoutRemote();
                localTargetInput.syncDisplay(
                    gitService.localTargetDisplay
                );

                gitService.actionTitle = "TARGET MATCH";
                gitService.actionExitCode = 0;
                gitService.actionOutput =
                    "MATCH REMOTE → LOCAL\n"
                    + remoteBranch
                    + "\nNo matching local branch exists."
                    + "\nLOCAL TARGET prepared as TRACK // CHECKOUT REMOTE."
                    + "\nNothing was created or checked out.";
            }

            return;
        }

        if (gitService.localTrackCheckoutMode)
            return;

        const localBranch = String(
            gitService.selectedLocalBranch || ""
        );
        const remoteBranch = root.matchingRemoteForLocal();

        if (!localBranch || !remoteBranch)
            return;

        gitService.selectRemoteText(remoteBranch);
        gitService.actionTitle = "TARGET MATCH";
        gitService.actionExitCode = 0;
        gitService.actionOutput =
            "MATCH LOCAL → REMOTE\n"
            + localBranch + " → " + remoteBranch
            + "\nSelectors only. No Git operation occurred.";
    }

    // One bounded read after entering the remote view. No desktop-start
    // polling and no selected-PR operation is displaced by speculative work.
    function schedulePullsPrewarm() {
        if (!root.menuOpen || root.activePage !== "github")
            return;
        const repo = String(gitService.repoRemoteSlug || "").trim();
        if (!repo || root.pullRequestControlOpen)
            return;
        pullsPrewarmTimer.repository = repo;
        pullsPrewarmTimer.restart();
    }

    Timer {
        id: pullsPrewarmTimer
        interval: 300
        repeat: false
        property string repository: ""
        onTriggered: {
            if (!root.menuOpen || root.activePage !== "github"
                    || root.pullRequestControlOpen
                    || repository !== gitService.repoRemoteSlug
                    || githubWorkItemsService.pullsBusy)
                return;
            githubWorkItemsService.ensurePulls(repository);
        }
    }

    function showGithubPage() {
        root.localTargetMenuOpen = false;
        root.remoteTargetMenuOpen = false;
        root.activePage = "github";
        root.ensureGitSnapshot();
        root.ensureGithubSnapshot();
        root.schedulePullsPrewarm();
    }

    function showGithubControl() {
        root.workflowMenuOpen = false;
        root.githubView = "control";
        // Returning to the control dashboard may require one snapshot after
        // time spent in other GitHub pages. Respect the existing fresh cache.
        if (root.menuOpen && root.activePage === "github")
            root.ensureGithubSnapshot();
    }

    function showGithubLibrary() {
        root.workflowMenuOpen = false;
        root.runInspectorOpen = false;
        root.githubView = "library";
    }

    function showGithubProfile() {
        root.workflowMenuOpen = false;
        root.runInspectorOpen = false;
        root.githubView = "profile";
        gitService.discoverRepos();
    }

    function showGithubProjects() {
        root.workflowMenuOpen = false;
        root.runInspectorOpen = false;
        root.githubView = "projects";

        if (!githubProjectsService.busy
                && githubProjectsService.projects.length === 0)
            githubProjectsService.refreshProjects();
    }

    function showGithubIssues() {
        root.workflowMenuOpen = false;
        root.runInspectorOpen = false;
        root.issueControlOpen = false;
        root.issueCreateMode = false;
        root.selectedIssue = null;
        root.githubView = "issues";

        githubWorkItemsService.refreshIssues(
            gitService.repoRemoteSlug
        );

        if (!githubProjectsService.busy
                && githubProjectsService.projects.length === 0)
            githubProjectsService.refreshProjects();
    }

    function openIssueControl(row) {
        const candidate = row || {};
        const number = githubWorkItemsService.rowNumber(candidate);

        if (number <= 0 || !gitService.repoRemoteSlug)
            return false;

        root.selectedIssue = candidate;
        root.issueCreateMode = false;
        root.issueControlOpen = true;
        root.clearGitKeyboardControl();
        Qt.callLater(root.ensureGitKeyboardControl);
        root.restoreGitKeyboardFocus(false);
        return true;
    }

    function openIssueCreate() {
        if (!gitService.repoRemoteSlug)
            return false;

        root.selectedIssue = null;
        root.issueCreateMode = true;
        root.issueControlOpen = true;
        root.clearGitKeyboardControl();
        Qt.callLater(root.ensureGitKeyboardControl);
        root.restoreGitKeyboardFocus(false);
        return true;
    }

    function closeIssueControl() {
        root.issueControlOpen = false;
        root.issueCreateMode = false;
        root.selectedIssue = null;

        if (gitService.repoRemoteSlug
                && !githubWorkItemsService.issuesBusy) {
            githubWorkItemsService.refreshIssues(
                gitService.repoRemoteSlug
            );
        }

        root.clearGitKeyboardControl();
        Qt.callLater(root.ensureGitKeyboardControl);
        root.restoreGitKeyboardFocus(false);
    }

    function refreshSelectedIssue() {
        if (!root.issueControlOpen
                || root.issueCreateMode
                || !root.selectedIssue)
            return;

        const number =
            githubWorkItemsService.rowNumber(root.selectedIssue);
        const rows =
            Array.isArray(githubWorkItemsService.issues)
            ? githubWorkItemsService.issues
            : [];

        for (let i = 0; i < rows.length; ++i) {
            if (githubWorkItemsService.rowNumber(rows[i]) === number) {
                root.selectedIssue = rows[i];
                return;
            }
        }
    }

    function showGithubPulls() {
        root.workflowMenuOpen = false;
        root.runInspectorOpen = false;
        root.pullRequestControlOpen = false;
        root.selectedPullRequest = null;
        root.githubView = "pulls";
        pullsPrewarmTimer.stop();

        githubWorkItemsService.ensurePulls(
            gitService.repoRemoteSlug
        );

        if (!githubProjectsService.busy
                && githubProjectsService.projects.length === 0)
            githubProjectsService.refreshProjects();
    }

    function openPullRequestControl(row) {
        const candidate = row || {};
        const number = githubWorkItemsService.rowNumber(candidate);

        if (number <= 0 || !gitService.repoRemoteSlug)
            return false;

        root.selectedPullRequest = candidate;
        root.pullRequestControlOpen = true;
        root.clearGitKeyboardControl();
        Qt.callLater(root.ensureGitKeyboardControl);
        root.restoreGitKeyboardFocus(false);
        return true;
    }

    function closePullRequestControl() {
        root.pullRequestControlOpen = false;
        root.selectedPullRequest = null;

        if (gitService.repoRemoteSlug
                && !githubWorkItemsService.pullsBusy) {
            githubWorkItemsService.ensurePulls(
                gitService.repoRemoteSlug
            );
        }

        root.clearGitKeyboardControl();
        Qt.callLater(root.ensureGitKeyboardControl);
        root.restoreGitKeyboardFocus(false);
    }

    function refreshSelectedPullRequest() {
        if (!root.pullRequestControlOpen
                || !root.selectedPullRequest)
            return;

        const number =
            githubWorkItemsService.rowNumber(
                root.selectedPullRequest
            );
        const rows =
            Array.isArray(githubWorkItemsService.pulls)
            ? githubWorkItemsService.pulls
            : [];

        for (let i = 0; i < rows.length; ++i) {
            if (githubWorkItemsService.rowNumber(rows[i]) === number) {
                root.selectedPullRequest = rows[i];
                return;
            }
        }
    }

    function clearPendingGithubPullNavigation() {
        root.pendingGithubPullRepository = "";
        root.pendingGithubPullNumber = 0;
    }

    function resolvePendingGithubPullRequest() {
        const repository =
            String(root.pendingGithubPullRepository || "").trim();
        const number = Number(root.pendingGithubPullNumber || 0);

        if (!repository || number <= 0)
            return false;

        if (String(gitService.repoRemoteSlug || "").toLowerCase()
                !== repository.toLowerCase())
            return false;

        const rows =
            Array.isArray(githubWorkItemsService.pulls)
            ? githubWorkItemsService.pulls
            : [];

        for (let i = 0; i < rows.length; ++i) {
            if (githubWorkItemsService.rowNumber(rows[i]) === number) {
                root.clearPendingGithubPullNavigation();
                return root.openPullRequestControl(rows[i]);
            }
        }

        return false;
    }

    function continueGithubPullNavigation() {
        const repository =
            String(root.pendingGithubPullRepository || "").trim();

        if (!repository)
            return false;

        const index = gitService.repoIndexOfSlug(repository);

        if (index < 0) {
            if (!gitService.discoveringRepos)
                gitService.discoverRepos();

            return false;
        }

        gitService.selectRepo(index);
        root.showGithubPage();
        root.showGithubPulls();
        return true;
    }

    function openGithubPullRequest(repository, number) {
        const slug = String(repository || "").trim();
        const pr = Number(number || 0);

        if (!/^[^/\s]+\/[^/\s]+$/.test(slug)
                || !Number.isFinite(pr)
                || pr <= 0)
            return false;

        root.pendingGithubPullRepository = slug;
        root.pendingGithubPullNumber = Math.floor(pr);
        root.open();
        root.showGithubPage();
        root.continueGithubPullNavigation();
        return true;
    }

    function githubStateText() {
        if (root.githubView === "issues")
            return githubWorkItemsService.issuesStateText;

        if (root.githubView === "pulls")
            return githubWorkItemsService.pullsStateText;

        if (root.githubView === "projects")
            return githubProjectsService.stateText;

        if (root.githubView === "profile") {
            if (repositoryProfileViewLoader.item && repositoryProfileViewLoader.item.profileMode === "account")
                return githubAccountProfileService.stateText;

            if (repositoryProfileService.busy)
                return repositoryProfileService.resultText;

            if (repositoryProfileService.reviewReady)
                return "PROFILE BATCH // REVIEWED + ARMED";

            return repositoryProfileService.resultText;
        }

        if (root.githubView === "control"
                || root.githubView === "library") {
            if (githubService.pxRuntimeState === "STALE")
                return "PX STALE // "
                    + githubService.pxRuntimeDetail;

            if (githubService.pxRuntimeState === "MISSING")
                return "PX MISSING // "
                    + githubService.pxRuntimeDetail;

            if (githubService.pxRuntimeState === "SOURCE_MISSING")
                return "PX SOURCE UNKNOWN // "
                    + githubService.pxRuntimeDetail;

            if (githubService.pxRuntimeState === "ERROR")
                return "PX CHECK ERROR // "
                    + githubService.pxRuntimeDetail;
        }

        if (githubService.factoryBusy)
            return githubService.factoryMode === "install"
                   ? "SAVING // VALIDATING + INSTALLING"
                   : "PREVIEWING // VALIDATING";

        if (githubService.factoryInstallCommit)
            return "WORKFLOW INSTALLED // "
                   + githubService.factoryInstallCommit.slice(0, 10);

        if (githubService.factoryPullRequest)
            return "WORKFLOW PR READY // " + githubService.factoryPullRequest;

        if (githubService.factoryValidationStatus === "PASS")
            return "FACTORY PASS // " + githubService.factoryPath;

        if (githubService.factoryValidationStatus === "FAIL"
                || githubService.factoryValidationStatus === "ERROR")
            return githubService.factoryValidationStatus
                   + " // "
                   + (githubService.factoryValidationMessage || "PX FACTORY ERROR");

        if (githubService.actionBusy)
            return githubService.actionResult;

        if (githubService.actionResult !== "READY")
            return githubService.actionResult;

        return githubService.available
               ? "ACTIVE // PX CONTROL READY"
               : "WAITING";
    }

    function githubStateColor() {
        if (root.githubView === "issues") {
            if (githubWorkItemsService.issuesError)
                return Colors.red;

            return githubWorkItemsService.issuesBusy
                   ? Colors.orange
                   : Colors.white;
        }

        if (root.githubView === "pulls") {
            if (githubWorkItemsService.pullsError)
                return Colors.red;

            return githubWorkItemsService.pullsBusy
                   ? Colors.orange
                   : Colors.white;
        }

        if (root.githubView === "projects") {
            if (githubProjectsService.lastError)
                return Colors.red;

            return githubProjectsService.busy
                   ? Colors.orange
                   : Colors.white;
        }

        if (root.githubView === "profile") {
            if (repositoryProfileViewLoader.item && repositoryProfileViewLoader.item.profileMode === "account") {
                if (githubAccountProfileService.lastError)
                    return Colors.red;

                return githubAccountProfileService.busy
                       ? Colors.blue
                       : Colors.white;
            }

            if (repositoryProfileService.lastError)
                return Colors.red;

            if (repositoryProfileService.reviewReady)
                return Colors.orange;

            return repositoryProfileService.busy
                   ? Colors.blue
                   : Colors.white;
        }

        if (root.githubView === "control"
                || root.githubView === "library") {
            if (githubService.pxRuntimeState === "MISSING"
                    || githubService.pxRuntimeState === "ERROR")
                return Colors.red;

            if (githubService.pxRuntimeState === "STALE"
                    || githubService.pxRuntimeState === "SOURCE_MISSING")
                return Colors.orange;
        }

        if (githubService.factoryValidationStatus === "FAIL"
                || githubService.factoryValidationStatus === "ERROR"
                || githubService.lastError
                || String(githubService.actionResult || "").indexOf("ERROR") === 0)
            return Colors.red;

        if (githubService.factoryValidationStatus === "PASS"
                || githubService.factoryInstallCommit)
            return Colors.orange;

        return Colors.white;
    }

    function cycleWorkflow() {
        const count = githubService.workflows.length;

        if (count <= 0)
            return;

        root.selectedWorkflowIndex = (root.selectedWorkflowIndex + 1) % count;
    }

    function selectWorkflow(index) {
        const count = githubService.workflows.length;

        if (count <= 0)
            return;

        root.selectedWorkflowIndex = Math.max(0, Math.min(count - 1, index));
        root.workflowMenuOpen = false;
    }

    function cycleRun() {
        const count = githubService.runs.length;

        if (count <= 0)
            return;

        root.selectedRunIndex = (root.selectedRunIndex + 1) % count;

        if (root.runInspectorOpen) {
            const run = githubService.runs[root.selectedRunIndex];

            if (run)
                githubService.inspectRun(run.databaseId);
        }
    }

    function toggleRunInspector() {
        if (!root.selectedRun)
            return;

        root.workflowMenuOpen = false;
        root.runInspectorOpen = !root.runInspectorOpen;

        if (root.runInspectorOpen)
            githubService.inspectRun(root.selectedRun.databaseId);
    }

    onKeyboardActiveChanged: {
        if (root.menuOpen && root.keyboardActive) {
            gitOpenFocusRetry.restart();
            root.restoreGitKeyboardFocus(true);
        } else {
            gitOpenFocusRetry.stop();
        }
    }

    // Give the opening chassis a render opportunity before passive page work.
    property bool openContentReady: false
    property bool controlMapFrameReady: false
    readonly property bool controlMapDemand: controlPageDemand && controlMapFrameReady
        && controlMapLoader.viewportExposed

    function controlMapIntersectsViewport(top, height, viewportHeight) {
        return height > 0 && viewportHeight > 0 && top < viewportHeight && top + height > 0;
    }
    onControlPageDemandChanged: {
        if (!controlPageDemand) {
            controlMapFrames.sawControlFrame = false;
            controlMapFrameReady = false;
        }
    }
    FrameAnimation {
        id: controlMapFrames
        property bool sawControlFrame: false
        running: root.controlPageDemand && !root.controlMapFrameReady
            && !gitService.initialControlReadPending
        onRunningChanged: if (!running && !root.controlMapFrameReady) sawControlFrame = false
        onTriggered: {
            if (!sawControlFrame) {
                sawControlFrame = true;
                return;
            }
            root.controlMapFrameReady = true;
        }
    }
    FrameAnimation {
        id: gitOpeningFrames
        property bool sawFirstTick: false
        running: root.menuOpen && !root.openContentReady
        onTriggered: {
            if (!sawFirstTick) {
                sawFirstTick = true;
                return;
            }
            root.openContentReady = true;
            root.traceGitLifecycle("menu", "content-requested", "");
            root.refreshOpenedPage();
        }
    }

    onMenuOpenChanged: {
        if (root.gitLifecycleTraceEnabled) {
            if (root.menuOpen) {
                root.gitTraceCloseFramePending = false;
                root.gitTraceOpenCycle++;
            }
            root.traceGitClose(root.menuOpen ? "open-handler-enter" : "close-handler-enter");
        }
        if (root.menuOpen && root.keyboardActive)
            gitOpenFocusRetry.restart();
        else if (!root.menuOpen)
            gitOpenFocusRetry.stop();
        if (!root.menuOpen) {
            gitOpeningFrames.sawFirstTick = false;
            root.openContentReady = false;
            pullsPrewarmTimer.stop();
            root.dialVariantsPreviewOpen = false;
            if (root.dialFxDemoRunning)
                root.stopDialFxDemo();
            root.clearGitKeyboardControl();
            if (root.gitLifecycleTraceEnabled) {
                root.traceGitClose("close-handler-return");
                root.gitTraceCloseFramePending = true;
            }
            return;
        }

        Qt.callLater(root.ensureGitKeyboardControl);
        root.restoreGitKeyboardFocus(true);
        if (root.gitLifecycleTraceEnabled)
            root.traceGitLifecycle("menu", "open-handler-return", "");
    }

    function refreshOpenedPage() {
        // Dock open and mode switching share the same bounded local cache.
        root.ensureGitSnapshot();

        if (root.activePage === "git"
                && root.gitView === "branches")
            branchWorkspaceService.refresh();
        else if (root.activePage === "git"
                && root.gitView === "changes")
            changesService.refresh();
        else if (root.activePage === "git"
                && root.gitView === "history")
            historyService.refresh(historyService.selectedRef || "ALL");
        else if (root.activePage === "git"
                && root.gitView === "repository") {
            repositoryService.refresh();
            branchWorkspaceService.refresh();
        }

        if (root.activePage === "github") {
            root.ensureGithubSnapshot();
            root.schedulePullsPrewarm();
        }
    }

    GitService {
        id: gitService
        discoverOnStartup: false
        progressiveLocalDiscovery: Quickshell.env("POST_APOLLO_GIT_LOCAL_FIRST") !== "0"
        operationJournal: operationJournalService
        snapshotService: repositorySnapshotService
    }

    GitRepositoryService {
        id: repositoryService
        operationJournal: operationJournalService
        snapshotService: repositorySnapshotService
        repositoryPath:
            gitService.repoIsLocal
            ? gitService.repoRoot
            : ""
    }

    GitHistoryService {
        id: historyService
        operationJournal: operationJournalService
        snapshotService: repositorySnapshotService
        repositoryPath:
            gitService.repoIsLocal
            ? gitService.repoRoot
            : ""
    }

    GitBlameService {
        id: blameService
        repositoryPath:
            gitService.repoIsLocal
            ? gitService.repoRoot
            : ""
    }

    Connections {
        target: blameService

        function onCommitRequested(sha) {
            root.openCommitFromBlame(sha);
        }

        function onHistoryRequested(sha, path, line) {
            root.openHistoryFromBlame(
                sha,
                path,
                line
            );
        }
    }

    GitInteractiveRebaseService {
        id: interactiveRebaseService
        operationJournal: operationJournalService
        snapshotService: repositorySnapshotService
        repositoryPath:
            gitService.repoIsLocal
            ? gitService.repoRoot
            : ""
    }

    GitInteractiveRebaseSessionService {
        id: interactiveRebaseSessionService
        operationJournal: operationJournalService
        snapshotService: repositorySnapshotService
        repositoryPath:
            gitService.repoIsLocal
            ? gitService.repoRoot
            : ""
    }

    GitHistoryFoldService {
        id: historyFoldService
        operationJournal: operationJournalService
        snapshotService: repositorySnapshotService
        repositoryPath:
            gitService.repoIsLocal
            ? gitService.repoRoot
            : ""
    }

    GitHistorySplitService {
        id: historySplitService
        operationJournal: operationJournalService
        snapshotService: repositorySnapshotService
        repositoryPath:
            gitService.repoIsLocal
            ? gitService.repoRoot
            : ""
    }

    GitHistorySplitPatchService {
        id: historySplitPatchService
        operationJournal: operationJournalService
        snapshotService: repositorySnapshotService
        repositoryPath:
            gitService.repoIsLocal
            ? gitService.repoRoot
            : ""
    }

    GitHistorySplitLineService {
        id: historySplitLineService
        operationJournal: operationJournalService
        snapshotService: repositorySnapshotService
        repositoryPath:
            gitService.repoIsLocal
            ? gitService.repoRoot
            : ""
    }

    GitHistoryAbsorbService {
        id: historyAbsorbService
        operationJournal: operationJournalService
        snapshotService: repositorySnapshotService
        repositoryPath:
            gitService.repoIsLocal
            ? gitService.repoRoot
            : ""
    }

    GitChangesService {
        id: changesService
        operationJournal: operationJournalService
        selectionEpoch: gitService.repoSelectionEpoch
        snapshotService: repositorySnapshotService
        repositoryPath:
            gitService.repoIsLocal
            ? gitService.repoRoot
            : ""
    }

    GitConflictEditorService {
        id: conflictEditorService
        operationJournal: operationJournalService
        snapshotService: repositorySnapshotService
        repositoryPath:
            gitService.repoIsLocal
            ? gitService.repoRoot
            : ""
    }

    GitChangeTransferService {
        id: changeTransferService
        operationJournal: operationJournalService
        snapshotService: repositorySnapshotService
        repositoryPath:
            gitService.repoIsLocal
            ? gitService.repoRoot
            : ""
    }

    GitRepositorySnapshotService {
        id: repositorySnapshotService
        repositoryPath:
            gitService.repoIsLocal
            ? gitService.operationRepoRoot
            : ""
    }

    readonly property bool tomographGitDiscovery: gitService.discoveringRepos
    readonly property bool tomographGitRefreshRead: gitService.refreshReadBusy
    readonly property bool tomographGitControlAction: gitService.actionBusy
    readonly property bool tomographGitRepositoryRefresh: repositoryService.refreshing
    readonly property bool tomographGitRepositoryAction: repositoryService.actionBusy
    readonly property bool tomographGitHistoryRefresh: historyService.refreshing
    readonly property bool tomographGitHistoryDetail: historyService.detailBusy
    readonly property bool tomographGitHistoryDiff: historyService.diffBusy
    readonly property bool tomographGitHistoryQuery: historyService.queryBusy
    readonly property bool tomographGitHistoryReflog: historyService.reflogBusy
    readonly property bool tomographGitHistoryAction: historyService.actionBusy
    readonly property bool tomographGitBlameBusy: blameService.busy
    readonly property bool tomographGitChangesRefresh: changesService.refreshing
    readonly property bool tomographGitChangesPreview: changesService.previewBusy
    readonly property bool tomographGitChangesHunk: changesService.hunkBusy
    readonly property bool tomographGitChangesAction: changesService.actionBusy
    readonly property bool tomographGitBranchRefresh: branchWorkspaceService.refreshing
    readonly property bool tomographGitBranchAction: branchWorkspaceService.actionBusy
    readonly property bool tomographGitSnapshotBusy: repositorySnapshotService.busy
    readonly property bool tomographGitRecoveryBusy: operationRecoveryService.busy
    readonly property bool tomographGitConflictLoading: conflictEditorService.loading
    readonly property bool tomographGitConflictBusy: conflictEditorService.busy
    readonly property bool tomographGitTransferPreview: changeTransferService.previewBusy
    readonly property bool tomographGitTransferBusy: changeTransferService.transferBusy
    readonly property bool tomographGithubWorkflowRefresh: githubService.refreshing
    readonly property bool tomographGithubWorkflowEvidence: githubService.evidenceRunsBusy
    readonly property bool tomographGithubWorkflowInspector: githubService.inspectorBusy
    readonly property bool tomographGithubWorkflowFactory: githubService.factoryBusy
    readonly property bool tomographGithubWorkflowAction: githubService.actionBusy
    readonly property bool tomographGithubProjectsBusy: githubProjectsService.busy
    readonly property bool tomographGithubIssuesBusy: githubWorkItemsService.issuesBusy
    readonly property bool tomographGithubPullsBusy: githubWorkItemsService.pullsBusy
    readonly property bool tomographGithubRepoProfileBusy: repositoryProfileService.busy
    readonly property bool tomographGithubRepoReviewBusy: repositoryProfileService.reviewBusy
    readonly property bool localJournalLoadRequested: operationJournalService.loadRequested
    // The retained client owns its writer and load request; do not expose
    // repository, journal record, receipt, error text or review authority.
    readonly property string tomographJournalState: operationJournalService.reviewAvailability !== "AVAILABLE"
        ? "REVIEW_UNAVAILABLE" : operationJournalService.storageError ? "ERROR_REPORTED"
        : operationJournalService.loadRequested ? "LOAD_REQUESTED" : "LOAD_NOT_REQUESTED"
    readonly property bool localJournalReviewDemand:
        menuOpen && activePage === "git" && gitView === "operations"
    onLocalJournalReviewDemandChanged: if (localJournalReviewDemand)
        Qt.callLater(loadLocalJournalForReview)
    function loadLocalJournalForReview() {
        if (localJournalReviewDemand)
            operationJournalService.ensureLoaded();
    }

    GitJournalClient {
        id: operationJournalService
        selectionEpoch: gitService.repoSelectionEpoch
        repositoryPath:
            gitService.repoIsLocal
            ? gitService.operationRepoRoot
            : gitService.cloneDestinationPath
    }

    // Read-only notifications ONLY when the existing operation journal emits
    // a confirmed completion/failure record. Never initiates a Git action.
    LocalGitJournalNotificationProducer {
        operationJournal: operationJournalService
    }

    GitOperationRecoveryService {
        id: operationRecoveryService
        operationJournal: operationJournalService
        snapshotService: repositorySnapshotService
        repositoryPath:
            gitService.repoIsLocal
            ? gitService.repoRoot
            : ""
    }

    Connections {
        target: operationRecoveryService
        ignoreUnknownSignals: true

        function onRecoveryFinished(operationId, success, detail) {
            if (!success)
                return;

            const record = operationJournalService.recordById(operationId);
            if (!record || String(record.kind || "") !== "CONTROL/CLONE")
                return;

            gitService.discoverRepos();
        }
    }

    GitBranchWorkspaceService {
        id: branchWorkspaceService
        operationJournal: operationJournalService
        selectionEpoch: gitService.repoSelectionEpoch
        snapshotService: repositorySnapshotService
        repositoryPath:
            gitService.repoIsLocal
            ? gitService.repoRoot
            : ""
    }

    GitBranchStackStore {
        id: branchStackStore
        repositoryKey:
            gitService.repoRemoteSlug
            || gitService.repoRoot
    }

    GitStackPlanner {
        id: stackPlanner
        branchStackStore: branchStackStore
        branchWorkspaceService: branchWorkspaceService
        repositoryPath:
            gitService.repoIsLocal
            ? gitService.repoRoot
            : ""
    }

    GitStackExecutor {
        id: stackExecutor
        stackPlanner: stackPlanner
        branchWorkspaceService: branchWorkspaceService
        operationJournal: operationJournalService
        snapshotService: repositorySnapshotService
        repositoryPath:
            gitService.repoIsLocal
            ? gitService.repoRoot
            : ""
    }

    GitStackSubmitService {
        id: stackSubmitService
        branchStackStore: branchStackStore
        branchWorkspaceService: branchWorkspaceService
        operationJournal: operationJournalService
        snapshotService: repositorySnapshotService
        repositoryPath:
            gitService.repoIsLocal
            ? gitService.repoRoot
            : ""
        repoSlug: gitService.repoRemoteSlug
    }

    GitHubService {
        id: githubService
        originUrl: gitService.origin
    }

    WorkflowLibraryStore {
        id: workflowLibraryStore
        githubService: githubService
    }

    RepositoryProfileService {
        id: repositoryProfileService
    }

    GitHubAccountProfileService {
        id: githubAccountProfileService
    }

    RepositoryProfileStore {
        id: repositoryProfileStore
    }

    GitHubProjectsService {
        id: githubProjectsService
    }

    GitHubWorkItemsService {
        id: githubWorkItemsService
        repoSlug: gitService.repoRemoteSlug
    }

    GitHubIssueLifecycleService {
        id: githubIssueLifecycleService
    }

    GitHubPullRequestLifecycleService {
        id: githubPullRequestLifecycleService
    }

    GitHubMergeQueueProvider {
        id: githubMergeQueueProvider
    }

    GitHubMergeQueueLifecycleService {
        id: githubMergeQueueLifecycleService
    }

    // Actual PR/queue mutation completion, not polling or preview events.
    Connections {
        target: githubPullRequestLifecycleService
        function onMutationFinished(mutationSucceeded, evidenceVerified, operation, evidence) {
            root.reportPullRequestMutation(
                mutationSucceeded, evidenceVerified, operation, evidence
            );
        }
    }

    Connections {
        target: githubMergeQueueLifecycleService
        function onMutationFinished(mutationSucceeded, evidenceVerified, operation, evidence) {
            root.reportMergeQueueMutation(
                mutationSucceeded, evidenceVerified, operation, evidence
            );
        }
    }

    GitHubPullRequestReviewThreadProvider {
        id: githubPullRequestReviewThreadProvider
    }

    GitHubPullRequestReviewThreadLifecycleService {
        id: githubPullRequestReviewThreadLifecycleService
    }

    // Only existing Issue/Review mutationFinished evidence. PR + merge
    // queue outcomes keep their separate already-wired handlers above.
    GitHubActionNotificationProducer {
        issueLifecycle: githubIssueLifecycleService
        reviewLifecycle: githubPullRequestReviewThreadLifecycleService
    }

    Connections {
        target: githubWorkItemsService

        function onIssuesRefreshed() {
            root.refreshSelectedIssue();
        }

        function onPullsRefreshed() {
            root.refreshSelectedPullRequest();
            root.resolvePendingGithubPullRequest();
        }
    }

    Connections {
        target: stackSubmitService

        function onSubmissionFinished(success, result) {
            if (!success)
                return;

            gitService.refresh();
            branchWorkspaceService.refresh();

            if (gitService.repoRemoteSlug)
                githubWorkItemsService.refreshPulls(
                    gitService.repoRemoteSlug
                );
        }
    }

    Connections {
        target: gitService

        function onRepositoriesChanged() {
            if (root.pendingGithubPullRepository)
                root.continueGithubPullNavigation();
        }

        function onRepoRemoteSlugChanged() {
            root.pullRequestControlOpen = false;
            root.selectedPullRequest = null;
            root.issueControlOpen = false;
            root.issueCreateMode = false;
            root.selectedIssue = null;
            pullsPrewarmTimer.stop();
            root.schedulePullsPrewarm();
        }

        function onRefreshed() {
            // Store the timestamp only after successful model publication.
            if (gitService.available && !gitService.lastError) {
                root.lastGitPublishedAtMs = Date.now();
                root.lastGitPublishedRepoPath = gitService.repoPath;
            }
            if (!root.menuOpen || !root.openContentReady)
                return;
            if (root.activePage === "git"
                    && root.gitView === "branches")
                branchWorkspaceService.refresh();
            else if (root.activePage === "git"
                    && root.gitView === "changes")
                changesService.refresh();
            else if (root.activePage === "git"
                    && root.gitView === "history")
                historyService.refresh(historyService.selectedRef || "ALL");
            else if (root.activePage === "git"
                    && root.gitView === "repository") {
                repositoryService.refresh();
                branchWorkspaceService.refresh();
            }
        }
    }

    Connections {
        target: historyService

        function onActionFinished(action, success, detail) {
            if (success) {
                gitService.refresh();
                changesService.refresh();
                branchWorkspaceService.refresh();
            }
        }
    }

    Connections {
        target: repositoryService

        function onActionFinished(action, success, detail) {
            if (success) {
                gitService.refresh();
                branchWorkspaceService.refresh();
            }
        }
    }

    Connections {
        target: changesService

        function onActionFinished(action, success, detail) {
            if (success)
                gitService.refresh();
        }
    }

    Connections {
        target: branchWorkspaceService

        function onActionFinished(action, success, detail) {
            const kind = String(action || "");

            if (kind !== "SWITCH")
                return;

            gitService.actionTitle = "SWITCH";
            gitService.actionExitCode = success ? 0 : 1;
            gitService.actionOutput =
                success
                ? "SWITCH COMPLETE // " + String(detail || "")
                : "SWITCH REFUSED // " + String(detail || "");

            if (success)
                gitService.refresh();
        }
    }

    Connections {
        target: githubService

        function onRefreshingChanged() {
            if (githubService.refreshing) {
                // Capture the identity at request start so completion of a
                // previous repository cannot validate a new repository.
                root.githubRefreshStartedSlug = githubService.repoSlug;
                return;
            }

            if (githubService.available && !githubService.lastError
                    && root.githubRefreshStartedSlug === githubService.repoSlug) {
                root.lastGithubPublishedAtMs = Date.now();
                root.lastGithubPublishedRepoSlug = githubService.repoSlug;
            } else if (root.menuOpen && root.activePage === "github"
                    && root.githubRefreshStartedSlug !== githubService.repoSlug) {
                // Repo changed while an old PX query was running. Fetch the
                // new identity once the old in-flight request has completed.
                root.ensureGithubSnapshot();
            }
        }

        function onRepoSlugChanged() {
            if (root.menuOpen && root.activePage === "github")
                root.ensureGithubSnapshot();
        }

        function onWorkflowsChanged() {
            if (githubService.workflows.length === 0)
                root.selectedWorkflowIndex = 0;
            else if (root.selectedWorkflowIndex >= githubService.workflows.length)
                root.selectedWorkflowIndex = 0;
        }

        function onRunsChanged() {
            if (githubService.runs.length === 0)
                root.selectedRunIndex = 0;
            else if (root.selectedRunIndex >= githubService.runs.length)
                root.selectedRunIndex = 0;
        }
    }

    Timer {
        interval: 15000
        repeat: true
        // The dashboard needs live workflows/runs; Issues, PRs, Profile,
        // Projects and Library already have their own explicit readers.
        // Polling the dashboard behind those pages overloaded Toolbox.
        running: root.menuOpen && root.activePage === "github"
            && root.githubView === "control"

        onTriggered: {
            if (!githubService.refreshing)
                githubService.refresh();
        }
    }

    component SectionLabel: GohuText {
        font.pixelSize: 12
        color: Colors.magenta

        layer.enabled: Window.window !== null
        layer.effect: DropShadow {
            radius: 6
            samples: 7
            opacity: 0.46
            color: Colors.magenta
            transparentBorder: true
        }
    }

    component MetaLabel: GohuText {
        font.pixelSize: 10
        color: Colors.cyan

        layer.enabled: Window.window !== null
        layer.effect: DropShadow {
            radius: 4
            samples: 5
            opacity: 0.28
            color: Colors.cyan
            transparentBorder: true
        }
    }

    component MetaValue: GohuText {
        font.pixelSize: 11
        color: Colors.white
        elide: Text.ElideRight

        layer.enabled: Window.window !== null
        layer.effect: DropShadow {
            radius: 5
            samples: 7
            opacity: 0.10
            color: Colors.cyan
            transparentBorder: true
        }
    }

    component ScrollingStatusValue: Item {
        id: statusValue

        property string value: ""
        property color valueColor: Colors.white
        property int valuePixelSize: 9

        clip: true

        onValueChanged: {
            Qt.callLater(function() {
                statusScroll.contentX = 0;
            });
        }

        Flickable {
            id: statusScroll

            anchors.fill: parent
            clip: true
            contentWidth:
                Math.max(
                    width,
                    statusText.implicitWidth + 4
                )
            contentHeight: height
            flickableDirection: Flickable.HorizontalFlick
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentWidth > width

            GohuText {
                id: statusText

                width: implicitWidth
                height: statusScroll.height - 2
                verticalAlignment: Text.AlignVCenter
                text: statusValue.value
                font.pixelSize: statusValue.valuePixelSize
                color: statusValue.valueColor
                wrapMode: Text.NoWrap
            }
        }

        Rectangle {
            visible: statusScroll.contentWidth > statusScroll.width
            height: 2
            width:
                Math.max(
                    8,
                    parent.width
                    * statusScroll.width
                    / statusScroll.contentWidth
                )
            x:
                (
                    parent.width - width
                )
                * (
                    statusScroll.contentX
                    / Math.max(
                        1,
                        statusScroll.contentWidth
                        - statusScroll.width
                    )
                  )
            anchors.bottom: parent.bottom
            color: Colors.magenta
            opacity: 0.74
        }
    }

    component OrangeValue: GohuText {
        font.pixelSize: 11
        color: Colors.orange
        elide: Text.ElideRight

        layer.enabled: Window.window !== null
        layer.effect: DropShadow {
            radius: 6
            samples: 9
            opacity: 0.46
            color: Colors.orange
            transparentBorder: true
        }
    }

    component BlueValue: GohuText {
        font.pixelSize: 11
        color: Colors.blue
        elide: Text.ElideRight

        layer.enabled: Window.window !== null
        layer.effect: DropShadow {
            radius: 7
            samples: 9
            opacity: 0.48
            color: Colors.cyan
            transparentBorder: true
        }
    }

    component DimValue: GohuText {
        font.pixelSize: 11
        color: Colors.white
        opacity: 0.68
        elide: Text.ElideRight

        layer.enabled: Window.window !== null
        layer.effect: DropShadow {
            radius: 3
            samples: 5
            opacity: 0.12
            color: Colors.white
            transparentBorder: true
        }
    }

    component OrangeLabel: GohuText {
        font.pixelSize: 10
        color: Colors.orange

        layer.enabled: Window.window !== null
        layer.effect: DropShadow {
            radius: 5
            samples: 7
            opacity: 0.38
            color: Colors.orange
            transparentBorder: true
        }
    }

    component BlueLabel: GohuText {
        font.pixelSize: 10
        color: Colors.blue

        layer.enabled: Window.window !== null
        layer.effect: DropShadow {
            radius: 6
            samples: 7
            opacity: 0.48
            color: Colors.cyan
            transparentBorder: true
        }
    }

    component CyanValue: GohuText {
        font.pixelSize: 11
        color: Colors.cyan
        elide: Text.ElideRight

        layer.enabled: Window.window !== null
        layer.effect: DropShadow {
            radius: 5
            samples: 7
            opacity: 0.30
            color: Colors.cyan
            transparentBorder: true
        }
    }

    component SelectorInput: Rectangle {
        id: selectorInput

        property string valueText: ""
        property string placeholderText: ""
        property color accentColor: Colors.cyan
        property color textColor: accentColor
        property bool editable: true
        property bool userEditing: false

        signal submitted(string value)
        signal edited(string value)

        function syncDisplay(value) {
            selectorInput.userEditing = false;
            input.text =
                value === undefined
                ? selectorInput.valueText
                : String(value || "");
        }

        height: 28
        color: Colors.black
        border.width: 1
        border.color: input.activeFocus ? Colors.yellow : selectorInput.accentColor

        onValueTextChanged: {
            if (!selectorInput.userEditing)
                input.text = valueText;
        }

        TextInput {
            id: input

            anchors {
                fill: parent
                leftMargin: 7
                rightMargin: 7
            }

            readOnly: !selectorInput.editable
            selectByMouse: true
            clip: true

            font.family: GohuFont.family
            font.pixelSize: 10
            color: selectorInput.textColor
            selectionColor: Colors.orange
            selectedTextColor: Colors.black
            verticalAlignment: TextInput.AlignVCenter

            layer.enabled: Window.window !== null
            layer.effect: DropShadow {
                radius: 7
                samples: 9
                opacity: input.activeFocus ? 0.64 : 0.52
                color: selectorInput.textColor
                transparentBorder: true
            }

            Component.onCompleted: text = selectorInput.valueText

            onTextEdited: {
                selectorInput.userEditing = true;
                selectorInput.edited(String(text || ""));
            }

            onAccepted: {
                const candidate = String(text || "").trim();

                selectorInput.userEditing = false;

                if (candidate)
                    selectorInput.submitted(candidate);

                text = selectorInput.valueText;
                focus = false;
                root.activeTextEditor = null;
                root.restoreGitKeyboardFocus(false);
            }

            Keys.onEscapePressed: function(event) {
                selectorInput.userEditing = false;
                text = selectorInput.valueText;
                focus = false;
                root.activeTextEditor = null;
                root.restoreGitKeyboardFocus(false);
                event.accepted = true;
            }

            onActiveFocusChanged: {
                if (activeFocus) {
                    root.activeTextEditor = input;
                    selectorInput.userEditing = false;
                    text = selectorInput.valueText;
                    selectAll();
                } else {
                    selectorInput.userEditing = false;
                    text = selectorInput.valueText;

                    if (root.activeTextEditor === input)
                        root.activeTextEditor = null;
                }
            }
        }

        GohuText {
            anchors {
                left: parent.left
                leftMargin: 7
                verticalCenter: parent.verticalCenter
            }

            visible: !input.activeFocus && !selectorInput.valueText
            text: selectorInput.placeholderText
            font.pixelSize: 9
            color: Colors.white
            opacity: 0.48
        }

        layer.enabled: input.activeFocus && Window.window !== null
        layer.effect: DropShadow {
            radius: 7
            samples: 9
            opacity: input.activeFocus ? 0.62 : 0.0
            color: Colors.yellow
            transparentBorder: true
        }
    }

    // Main Git execution/read actions share the Syntagma ActionButton shell.
    // Other controls retain their local selector/workflow implementations.
    // The existing keyboard router still owns primary selection and activation.
    component GitPrimaryAction: SharedComponents.ActionButton {
        id: gitAction

        property bool compactRepositoryArrow: false
        property bool enabledAction: false
        property bool selectedAction: false
        property bool keyboardNavigable: true
        property int keyboardRow: -1
        property string leftIcon: ""
        property string rightIcon: ""
        property int iconPixelSize: 24
        property int iconVerticalOffset: 0
        property bool blueAccent: false
        property bool orangeAccent: false
        property bool redAccent: false
        // The action's identity is independent from its selection/fill state.
        property color actionAccentColor: Colors.cyan
        // Operation-owned loading only; never change the control's colors.
        property string operationKey: ""
        property string operationPhase: "idle"
        property double operationClock: 0
        readonly property bool operationBusy: operationKey.length > 0
            && gitService.actionBusy
            && (gitService.pendingProcessAction === operationKey
                || (operationKey === "pull"
                    && gitService.pendingProcessAction === "track-checkout"))
        readonly property bool operationQuiet: operationBusy
            && gitService.actionLastActivityAt > 0
            && operationClock - gitService.actionLastActivityAt >= 7000
        onOperationBusyChanged: {
            if (operationBusy) {
                operationPhase = "running";
                operationClock = Date.now();
                operationResultHold.stop();
            } else if (operationPhase === "running") {
                // Some early refusal paths update the exit code just after
                // lowering actionBusy. Read once the synchronous writer ends.
                Qt.callLater(function() {
                    if (gitAction.operationBusy
                            || gitAction.operationPhase !== "running")
                        return;
                    gitAction.operationPhase = gitService.actionExitCode === 0
                        ? "success" : "failure";
                    operationResultHold.restart();
                });
            }
        }
        Timer {
            interval: 400
            repeat: true
            running: gitAction.operationBusy && gitAction.visible && root.menuOpen
            onTriggered: gitAction.operationClock = Date.now()
        }
        Timer {
            id: operationResultHold
            interval: 1600
            repeat: false
            onTriggered: gitAction.operationPhase = "idle"
        }

        readonly property bool gitKeyboardSelector:
            root.gitKeyboardControl === gitAction
            && root.gitSelectorSource === "keyboard"
        readonly property bool gitMouseSelector:
            root.gitKeyboardControl === gitAction
            && root.gitSelectorSource === "mouse"
        readonly property color semanticAccent:
            redAccent ? Colors.red
            : orangeAccent ? Colors.orange
            : blueAccent ? Colors.blue : actionAccentColor
        readonly property real contentBudget: Math.max(0, width - 16)
        readonly property real iconBudget:
            (leftIcon.length > 0 ? iconPixelSize + 6 : 0)
            + (rightIcon.length > 0 ? iconPixelSize + 6 : 0)
        readonly property bool fullTextFits:
            minimumLabelMeasure.implicitWidth <= contentBudget - iconBudget
        readonly property bool standaloneTextFits:
            minimumLabelMeasure.implicitWidth <= contentBudget
        readonly property bool showCompactIcon:
            !fullTextFits
            && (leftIcon.length > 0 || rightIcon.length > 0)

        // Shared ActionButton.triggered takes an event; keyboard routing
        // has no pointer event. Preserve the same availability gate.
        function activateFromGitKeyboard() {
            if (enabledAction)
                triggered(null);
        }

        Component.onCompleted: root.registerGitKeyboardControl(gitAction)
        Component.onDestruction: root.unregisterGitKeyboardControl(gitAction)

        onHoverEntered: root.selectGitControlFromMouse(gitAction)
        onPointerMoved: root.selectGitControlFromMouse(gitAction)
        onClicked: root.selectGitControlFromMouse(gitAction)

        implicitWidth: 112
        implicitHeight: 35
        width: 112
        height: 36
        available: enabledAction
        keyboardSelected: gitKeyboardSelector
        selected: selectedAction
        acceptedButtons: Qt.LeftButton
        unavailableOpacity: 1.0
        unavailableContentOpacity: compactRepositoryArrow ? 1 : 0.34
        unavailableContentGlowOpacity: 0.10
        unavailableSoftGlowOpacity: 0.06
        unavailableWideGlowOpacity: 0.015
        showLabel: false
        contentItem.clip: !compactRepositoryArrow

        Accessible.role: Accessible.Button
        Accessible.name: label

        scale:
            pressed ? 0.99
            : keyboardSelected || selected ? 1.01 : 1.0
        Behavior on scale {
            NumberAnimation {
                duration: 90
                easing.type: Easing.OutQuad
            }
        }

        idleFillColor: Colors.black
        hoverFillColor: compactRepositoryArrow ? Colors.black : Colors.yellow
        selectedFillColor: Colors.yellow
        keyboardSelectedFillColor: Colors.yellow
        pressedFillColor: redAccent ? Colors.red : Colors.magenta

        idleForegroundColor: semanticAccent
        hoverForegroundColor: compactRepositoryArrow ? Colors.cyan : Colors.orange
        selectedForegroundColor: Colors.magenta
        keyboardSelectedForegroundColor: Colors.magenta
        pressedForegroundColor: Colors.black

        idleBorderColor: semanticAccent
        hoverBorderColor: Colors.orange
        selectedBorderColor: Colors.magenta
        keyboardSelectedBorderColor: Colors.orange
        pressedBorderColor: redAccent ? Colors.red : Colors.magenta
        idleBorderWidth: gitMouseSelector ? 2 : 1
        hoverBorderWidth: gitMouseSelector ? 2 : 1
        selectedBorderWidth: gitMouseSelector ? 2 : 1
        keyboardSelectedBorderWidth: 2
        pressedBorderWidth: 1

        contentGlowSource: gitArtwork
        contentGlowEnabled: !compactRepositoryArrow
        idleContentGlowColor: semanticAccent
        hoverContentGlowColor: Colors.orange
        selectedContentGlowColor: Colors.magenta
        keyboardSelectedContentGlowColor: Colors.magenta
        pressedContentGlowColor: Colors.magenta
        contentGlowIdleOpacity: 0.35
        contentGlowHoverOpacity: 0.75
        contentGlowSelectedOpacity: 0.75
        contentGlowKeyboardSelectedOpacity: 0.75
        contentGlowPressedOpacity: 1.0

        softGlowEnabled: !compactRepositoryArrow
        softGlowSpread: 3
        idleSoftGlowColor: semanticAccent
        hoverSoftGlowColor: Colors.orange
        selectedSoftGlowColor: Colors.magenta
        keyboardSelectedSoftGlowColor: Colors.orange
        pressedSoftGlowColor: redAccent ? Colors.red : Colors.magenta
        softGlowIdleOpacity: 0.25
        softGlowHoverOpacity: 0.55
        softGlowSelectedOpacity: 0.55
        softGlowKeyboardSelectedOpacity: 0.55
        softGlowPressedOpacity: 0.60

        // Use the existing outline-only renderer; the broad recipe is not
        // appropriate for a bordered Git action. Keep the legacy values
        // as configuration, but never activate its full-rectangle layers.
        washSafePerimeter: true
        wideGlowEnabled: !compactRepositoryArrow
        wideGlowSpread: 10
        idleWideGlowColor: semanticAccent
        hoverWideGlowColor: Colors.orange
        selectedWideGlowColor: Colors.magenta
        keyboardSelectedWideGlowColor: Colors.orange
        pressedWideGlowColor: redAccent ? Colors.red : Colors.magenta
        wideGlowIdleOpacity: 0.015
        wideGlowHoverOpacity: 0.075
        wideGlowSelectedOpacity: 0.075
        wideGlowKeyboardSelectedOpacity: 0.075
        wideGlowPressedOpacity: 0.10

        RectangularShadow {
            anchors.fill: parent
            spread: 3
            z: -1
            visible: gitAction.compactRepositoryArrow
            opacity: gitAction.pressed ? 0.42 : gitAction.hovered ? 0.34
                : gitAction.enabledAction ? 0.30 : 0.06
            color: gitAction.pressed ? Colors.magenta
                : gitAction.hovered ? Colors.orange : Colors.cyan
        }

        GohuText {
            id: minimumLabelMeasure
            visible: false
            text: gitAction.label
            font.pixelSize: 8
        }

        Item {
            id: gitArtwork
            anchors.fill: parent
            clip: !gitAction.compactRepositoryArrow

            EnergyProgressFace {
                anchors.fill: parent
                z: 0
                variant: "omnitrix"
                energyColor: gitAction.semanticAccent
                chassisColor: gitAction.semanticAccent
                phase: gitAction.operationPhase
                progressMode: "indeterminate"
                activityMotionEnabled: !gitAction.operationQuiet
                visible: gitAction.operationPhase !== "idle"
            }

            GohuText {
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.rightMargin: 3
                font.pixelSize: 6
                color: gitAction.semanticAccent
                text: "NO NEW OUTPUT"
                visible: gitAction.operationQuiet
                z: 3
            }

            // Compact navigation retains the old fixed glyph and glow.
            GohuText {
                anchors.centerIn: parent
                visible: gitAction.compactRepositoryArrow
                text: gitAction.label
                font.pixelSize: 11
                color: gitAction.pressed ? Colors.black : Colors.cyan
                opacity: gitAction.enabledAction ? 1.0 : 0.34
                layer.enabled: visible && !gitAction.pressed && Window.window !== null
                layer.effect: DropShadow {
                    radius: 10
                    samples: 11
                    opacity: gitAction.hovered ? 0.64 : gitAction.enabledAction ? 0.68 : 0.10
                    color: gitAction.hovered ? Colors.orange : Colors.cyan
                    transparentBorder: true
                }
            }

            // Label-only actions shrink before falling back to a compact glyph.
            GohuText {
                anchors.centerIn: parent
                width: gitAction.contentBudget
                height: Math.max(0, parent.height - 8)
                visible: !gitAction.compactRepositoryArrow && gitAction.leftIcon.length === 0
                    && gitAction.rightIcon.length === 0 && width > 0
                text: gitAction.label
                font.pixelSize: 11
                fontSizeMode: Text.HorizontalFit
                minimumPixelSize: 8
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideNone
                color: gitAction.foregroundColor
            }

            Row {
                anchors.centerIn: parent
                spacing: 6
                visible:
                    (gitAction.leftIcon.length > 0
                     || gitAction.rightIcon.length > 0)
                    && gitAction.fullTextFits

                NotoText {
                    visible: gitAction.leftIcon.length > 0
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.verticalCenterOffset: gitAction.iconVerticalOffset
                    text: gitAction.leftIcon
                    font.pixelSize: gitAction.iconPixelSize
                    color: gitAction.foregroundColor
                }
                GohuText {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(0, gitAction.contentBudget - gitAction.iconBudget)
                    text: gitAction.label
                    font.pixelSize: 11
                    fontSizeMode: Text.HorizontalFit
                    minimumPixelSize: 8
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideNone
                    color: gitAction.foregroundColor
                }
                NotoText {
                    visible: gitAction.rightIcon.length > 0
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.verticalCenterOffset: gitAction.iconVerticalOffset
                    text: gitAction.rightIcon
                    font.pixelSize: gitAction.iconPixelSize
                    color: gitAction.foregroundColor
                }
            }

            NotoText {
                anchors.centerIn: parent
                visible: gitAction.showCompactIcon
                text: gitAction.leftIcon.length > 0
                    ? gitAction.leftIcon : gitAction.rightIcon
                font.pixelSize: Math.min(18, gitAction.iconPixelSize)
                color: gitAction.foregroundColor
            }
        }
    }

    component GitActionButton: Rectangle {
        id: actionButton

        property string label: ""
        property bool repeatArtwork: false
        property var repeatLifecycle: null
        readonly property bool showRepeatArtwork: repeatArtwork && (!!repeatLifecycle || (!loading && !loadingComplete))
        Accessible.name: repeatArtwork ? label : ""
        property bool enabledAction: false
        property bool selectedAction: false
        property bool keyboardNavigable:
            label !== "<"
            && label !== ">"
            && label !== "▲"
            && label !== "▼"
        property int keyboardRow: -1
        readonly property bool keyboardSelected:
            root.gitKeyboardControl === actionButton
        readonly property bool keyboardSelector:
            keyboardSelected
            && root.gitSelectorSource === "keyboard"
        readonly property bool mouseSelector:
            keyboardSelected
            && root.gitSelectorSource === "mouse"
        property bool primaryBlue: false
        property bool blueAccent: false
        property bool orangeAccent: false
        property bool orangeTextOnly: false
        property bool selectedBorderMagenta: true
        property bool redAccent: false
        property bool loading: false
        property bool loadingSucceeded: true
        property bool loadingComplete: false
        property bool loadingWasActive: false
        property real loadingProgress: 0.0
        // Opt-in presentation; preserve the existing operation and keyboard owner.
        property string loadingEnergyVariant: ""
        property color loadingEnergyColor: primaryBlue ? Colors.blue
            : orangeAccent ? Colors.orange : Colors.cyan
        property string loadingEnergyPhase: "idle"
        property string leftIcon: ""
        property string rightIcon: ""
        property int iconPixelSize: 24
        property int iconVerticalOffset: 0

        signal triggered()

        Component.onCompleted:
            root.registerGitKeyboardControl(actionButton)

        Component.onDestruction:
            root.unregisterGitKeyboardControl(actionButton)

        readonly property bool hovered:
            enabledAction && actionMouse.containsMouse
        readonly property bool pressed:
            enabledAction && actionMouse.pressed

        readonly property color contentColor:
            pressed
            ? Colors.black
            : keyboardSelector
            ? Colors.magenta
            : primaryBlue
            ? Colors.white
            : blueAccent
            ? Colors.blue
            : redAccent
            ? Colors.red
            : orangeAccent || orangeTextOnly
            ? Colors.orange
            : selectedAction
            ? Colors.magenta
            : Colors.cyan

        readonly property real contentOpacity:
            pressed
            || hovered
            || selectedAction
            || enabledAction
            || loading
            || loadingComplete
            ? 1.0
            : 0.34

        width: 112
        height: 36

        scale:
            pressed
            ? 0.99
            : keyboardSelector || selectedAction
            ? 1.01
            : 1.0

        color:
            pressed
            ? (redAccent ? Colors.red : Colors.magenta)
            : keyboardSelector
            ? Colors.yellow
            : primaryBlue
            ? (loading ? Colors.dark : enabledAction ? Colors.blue : Colors.dark)
            : selectedAction
            ? Colors.yellow
            : Colors.black

        border.width:
            keyboardSelector || mouseSelector
            ? 2 : 1
        border.color:
            keyboardSelector || mouseSelector
            ? Colors.orange
            : pressed
            ? (redAccent ? Colors.red : Colors.magenta)
            : selectedAction && selectedBorderMagenta
            ? Colors.magenta
            : primaryBlue
            ? (hovered ? Colors.cyan : Colors.blue)
            : blueAccent
            ? Colors.blue
            : redAccent
            ? Colors.red
            : orangeAccent
            ? Colors.orange
            : orangeTextOnly
            ? (hovered ? Colors.orange : Colors.cyan)
            : hovered
            ? Colors.orange
            : selectedAction
            ? Colors.orange
            : Colors.cyan

        opacity: 1.0

        Behavior on scale {
            NumberAnimation {
                duration: 90
                easing.type: Easing.OutQuad
            }
        }

        onLoadingChanged: {
            if (loading) {
                loadingWasActive = true;
                loadingComplete = false;
                loadingProgress = 0.0;
                loadingEnergyPhase = "running";
                loadingPrefill.restart();
                loadingCompletion.stop();
                loadingReset.stop();
                return;
            }

            if (loadingWasActive) {
                loadingWasActive = false;
                loadingPrefill.stop();

                if (loadingSucceeded) {
                    loadingComplete = true;
                    loadingCompletion.restart();
                } else {
                    loadingComplete = false;
                    loadingProgress = 0.0;
                    loadingEnergyPhase = "idle";
                }
            }
        }

        NumberAnimation {
            id: loadingPrefill

            target: actionButton
            property: "loadingProgress"
            from: 0.0
            to: 0.90
            duration: 3600
            easing.type: Easing.OutCubic
        }

        NumberAnimation {
            id: loadingCompletion

            target: actionButton
            property: "loadingProgress"
            to: 1.0
            duration: 260
            easing.type: Easing.OutQuad

            onFinished: {
                actionButton.loadingEnergyPhase = "success";
                loadingReset.restart();
            }
        }

        Timer {
            id: loadingReset
            interval: 2200
            repeat: false

            onTriggered: {
                actionButton.loadingComplete = false;
                actionButton.loadingProgress = 0.0;
                actionButton.loadingEnergyPhase = "idle";
            }
        }

        Rectangle {
            id: loadingFill

            visible: actionButton.loadingEnergyVariant === "" && (
                actionButton.loading
                || actionButton.loadingComplete
                || actionButton.loadingProgress > 0.0)

            anchors {
                left: parent.left
                top: parent.top
                bottom: parent.bottom
                leftMargin: 1
                topMargin: 1
                bottomMargin: 1
            }

            width: Math.max(
                0,
                (parent.width - 2) * actionButton.loadingProgress
            )
            z: 1

            color:
                actionButton.primaryBlue
                ? Colors.blue
                : actionButton.orangeAccent
                ? Colors.orange
                : Colors.cyan

            opacity: 0.98
        }

        Loader {
            id: loadingEnergyLoader
            anchors.fill: parent
            anchors.margins: actionButton.border.width
            z: 1
            clip: true
            active: actionButton.loadingEnergyVariant !== ""
            visible: active && actionButton.loadingEnergyPhase !== "idle"
            sourceComponent: EnergyProgressFace {
                variant: actionButton.loadingEnergyVariant
                energyColor: actionButton.loadingEnergyColor
                chassisColor: actionButton.loadingEnergyColor
                progressMode: "timed"
                progress: actionButton.loadingProgress
                phase: actionButton.loadingEnergyPhase
            }
        }

        GohuText {
            id: actionText
            anchors.centerIn: parent
            visible:
                !actionButton.showRepeatArtwork && actionButton.leftIcon.length === 0
                && actionButton.rightIcon.length === 0
            text: actionButton.label
            font.pixelSize: 11
            z: 2
            color: actionButton.contentColor
            opacity: actionButton.contentOpacity

            layer.enabled: !actionButton.pressed && Window.window !== null
            layer.effect: DropShadow {
                radius: 10
                samples: 11
                opacity:
                    actionButton.hovered
                    ? 0.64
                    : actionButton.selectedAction
                    ? 0.60
                    : actionButton.enabledAction
                    ? 0.68
                    : 0.10
                color:
                    actionButton.redAccent
                    ? Colors.red
                    : actionButton.orangeAccent
                    ? Colors.orange
                    : actionButton.orangeTextOnly
                    ? Colors.orange
                    : actionButton.hovered || actionButton.selectedAction
                    ? Colors.orange
                    : Colors.cyan
                transparentBorder: true
            }
        }

        Loader {
            active:actionButton.showRepeatArtwork
            anchors.fill:parent; z:2; opacity:actionButton.contentOpacity
            sourceComponent:ResetActionContent {
                activationTarget: actionButton
                activationMode: "triggered"
                repeatLifecycle: actionButton.repeatLifecycle
                failureInk: actionButton.hovered || actionButton.pressed || actionButton.selectedAction ? actionButton.contentColor : Colors.red
                caption:actionButton.label; captionPixelSize:11; ink:actionButton.contentColor
                glowEnabled:actionButton.enabledAction && !actionButton.pressed
                showToolTip:actionButton.hovered
            }
        }

        Row {
            anchors.centerIn: parent
            spacing: 6
            z: 2
            visible:
                actionButton.leftIcon.length > 0
                || actionButton.rightIcon.length > 0

            layer.enabled: !actionButton.pressed && Window.window !== null
            layer.effect: DropShadow {
                radius: 10
                samples: 11
                opacity:
                    actionButton.hovered
                    ? 0.64
                    : actionButton.selectedAction
                    ? 0.60
                    : actionButton.enabledAction
                    ? 0.68
                    : 0.10
                color:
                    actionButton.redAccent
                    ? Colors.red
                    : actionButton.orangeAccent
                    ? Colors.orange
                    : actionButton.orangeTextOnly
                    ? Colors.orange
                    : actionButton.hovered || actionButton.selectedAction
                    ? Colors.orange
                    : Colors.cyan
                transparentBorder: true
            }

            NotoText {
                visible: actionButton.leftIcon.length > 0
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: actionButton.iconVerticalOffset
                text: actionButton.leftIcon
                font.pixelSize: actionButton.iconPixelSize
                color: actionButton.contentColor
                opacity: actionButton.contentOpacity
            }

            GohuText {
                anchors.verticalCenter: parent.verticalCenter
                text: actionButton.label
                font.pixelSize: 11
                color: actionButton.contentColor
                opacity: actionButton.contentOpacity
            }

            NotoText {
                visible: actionButton.rightIcon.length > 0
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: actionButton.iconVerticalOffset
                text: actionButton.rightIcon
                font.pixelSize: actionButton.iconPixelSize
                color: actionButton.contentColor
                opacity: actionButton.contentOpacity
            }
        }

        MouseArea {
            id: actionMouse
            anchors.fill: parent
            hoverEnabled: true
            enabled: actionButton.enabledAction

            onEntered:
                root.selectGitControlFromMouse(actionButton)

            onPositionChanged:
                root.selectGitControlFromMouse(actionButton)

            onClicked: {
                root.selectGitControlFromMouse(actionButton);
                actionButton.triggered();
            }
        }

        RectangularShadow {
            anchors.fill: parent
            spread: 3
            z: -1
            opacity:
                actionButton.pressed
                ? 0.42
                : actionButton.hovered
                ? 0.34
                : actionButton.selectedAction
                ? 0.30
                : actionButton.enabledAction
                ? 0.30
                : 0.06
            color:
                actionButton.pressed
                ? (actionButton.redAccent ? Colors.red : Colors.magenta)
                : actionButton.primaryBlue
                ? Colors.blue
                : actionButton.redAccent
                ? Colors.red
                : actionButton.orangeAccent
                ? Colors.orange
                : actionButton.orangeTextOnly
                ? Colors.cyan
                : actionButton.hovered || actionButton.selectedAction
                ? Colors.orange
                : Colors.cyan
        }

        RectangularShadow {
            anchors.fill: parent
            spread: 10
            z: -2
            opacity:
                actionButton.pressed
                ? 0.10
                : actionButton.hovered
                ? 0.08
                : actionButton.selectedAction
                ? 0.07
                : actionButton.enabledAction
                ? 0.045
                : 0.015
            color:
                actionButton.pressed
                ? (actionButton.redAccent ? Colors.red : Colors.magenta)
                : actionButton.primaryBlue
                ? Colors.blue
                : actionButton.redAccent
                ? Colors.red
                : actionButton.orangeAccent
                ? Colors.orange
                : actionButton.orangeTextOnly
                ? Colors.cyan
                : actionButton.hovered || actionButton.selectedAction
                ? Colors.orange
                : Colors.cyan
        }
    }

    component PageTab: Rectangle {
        id: pageTab

        property string label: ""
        property bool selected: false

        signal triggered()

        readonly property bool hovered: tabMouse.containsMouse
        readonly property bool pressed: tabMouse.pressed

        height: 36

        scale: 1.0

        color:
            pressed
            ? Colors.magenta
            : hovered || selected
            ? Colors.yellow
            : Colors.black

        border.width: 1
        border.color:
            pressed
            ? Colors.magenta
            : hovered
            ? Colors.orange
            : selected
            ? Colors.orange
            : Colors.cyan

        GohuText {
            anchors.centerIn: parent
            text: pageTab.label
            font.pixelSize: 11
            color:
                pageTab.pressed
                ? Colors.black
                : pageTab.selected
                ? Colors.magenta
                : pageTab.hovered
                ? Colors.orange
                : Colors.cyan
            opacity: 1.0

            layer.enabled: !pageTab.pressed && Window.window !== null
            layer.effect: DropShadow {
                radius: 10
                samples: 11
                opacity:
                    pageTab.hovered
                    ? 0.64
                    : pageTab.selected
                    ? 0.60
                    : 0.62
                color:
                    pageTab.hovered || pageTab.selected
                    ? Colors.orange
                    : Colors.cyan
                transparentBorder: true
            }
        }

        MouseArea {
            id: tabMouse
            anchors.fill: parent
            hoverEnabled: true
            onClicked: pageTab.triggered()
        }

        RectangularShadow {
            anchors.fill: parent
            spread: 3
            z: -1
            opacity:
                pageTab.pressed
                ? 0.42
                : pageTab.hovered
                ? 0.34
                : pageTab.selected
                ? 0.30
                : 0.26
            color:
                pageTab.pressed
                ? Colors.magenta
                : pageTab.hovered || pageTab.selected
                ? Colors.orange
                : Colors.cyan
        }

        RectangularShadow {
            anchors.fill: parent
            spread: 10
            z: -2
            opacity:
                pageTab.pressed
                ? 0.10
                : pageTab.hovered
                ? 0.08
                : pageTab.selected
                ? 0.07
                : 0.045
            color:
                pageTab.pressed
                ? Colors.magenta
                : pageTab.hovered || pageTab.selected
                ? Colors.orange
                : Colors.cyan
        }
    }

    Rectangle {
        id: chassisGeometry

        width: root.panelWidth
        height: root.panelHeight
        anchors.top: parent.top
        anchors.topMargin: root.topGlowGutter
        anchors.horizontalCenter: parent.horizontalCenter

        color: "transparent"
        opacity: root.menuOpen ? 1.0 : 0.0
    }

    RectangularShadow {
        anchors.fill: chassisGeometry
        spread: 6
        z: -20
        opacity: root.menuOpen
                 ? (root.relationshipFocusModeActive
                    ? (root.relationshipFocused ? 0.46 : 0.09) : 0.21)
                 : 0.0
        color: Colors.orange
    }

    RectangularShadow {
        anchors.fill: chassisGeometry
        spread: 12
        z: -21
        opacity: root.menuOpen
                 ? (root.relationshipFocusModeActive
                    ? (root.relationshipFocused ? 0.14 : 0.02) : 0.05)
                 : 0.0
        color: Colors.orange
    }

    Rectangle {
        id: frame

        width: root.panelWidth
        height: root.panelHeight
        anchors.top: parent.top
        anchors.topMargin: root.topGlowGutter
        anchors.horizontalCenter: parent.horizontalCenter

        color: Colors.black
        opacity: root.menuOpen ? 0.97 : 0.0

        border.width: 1
        border.color: Colors.orange

        HoverHandler {
            enabled: root.menuOpen

            onHoveredChanged: {
                // Pointer entry is an intentional new focus request even if
                // the previous intent still names this menu. Compositor seat
                // focus may have moved to Kitty/Discord in the meantime.
                if (hovered)
                    root.keyboardOwnershipRequested();
            }
        }

        TapHandler {
            acceptedButtons: Qt.LeftButton

            onTapped: function(eventPoint, button) {
                root.releaseTextFocusAt(
                    frame,
                    eventPoint.position.x,
                    eventPoint.position.y
                );
            }
        }

        Rectangle {
            anchors.fill: parent
            anchors.margins: root.frameInset

            color: "transparent"
            border.width: 1
            border.color: Colors.cyan
            opacity: 0.70
        }

        SelectorSlider {
            id: repoSlider

            visible:
                root.activePage === "git"
                && root.gitView === "control"
            z: 100
            anchors {
                left: parent.left
                leftMargin: 18
                top: parent.top
                topMargin: 148
                bottom: parent.bottom
                bottomMargin: 18
            }

            count: gitService.repoCount
            currentIndex: gitService.repoIndexOfPath(gitService.repoPath)
            accentColor: Colors.magenta
            handleGlowColor: Colors.orange
            sideLabel: "REPO"

            onIndexRequested: function(index) {
                gitService.selectRepo(index);
            }
        }

        SelectorSlider {
            id: remoteSlider

            visible:
                root.activePage === "git"
                && root.gitView === "control"
            z: 100
            anchors {
                right: parent.right
                rightMargin: 18
                top: parent.top
                topMargin: 148
                bottom: parent.bottom
                bottomMargin: 18
            }

            count: gitService.remoteBranchCount
            currentIndex: gitService.selectedRemoteIndex
            accentColor: Colors.orange
            handleGlowColor: Colors.cyan
            activityGlowColor: Colors.orange
            // The Git panel is kept alive while closed. Avoid repeatedly
            // rescanning every remote row as GitService populates the model.
            activityPoints: root.controlRemoteActivity
            sideLabel: "REMOTE"

            onIndexRequested: function(index) {
                gitService.selectRemote(index);
                root.targetMatchSource = "remote";
            }
        }

        Loader {
            id: gitDiagnosticsLoader
            z: 110
            active: root.menuOpen && root.activePage === "git" && root.gitDiagnosticsOpen
            anchors.fill: parent
            anchors.topMargin: 80
            anchors.leftMargin: 18
            anchors.rightMargin: 18
            anchors.bottomMargin: 12
            sourceComponent: FullHistoryMap.GitDiagnosticsDashboard {
                service: gitService
                onCloseRequested: root.gitDiagnosticsOpen=false
            }
        }

        // Git selectors intentionally use the shared component's legacy
        // immediate-selection mode: the actual repository/branch context and
        // branch map update while dragging, without a release-to-commit gate.

        // Keep Git's double border, glow and frame-local selectors. The
        // transparent managed frame supplies only canonical chrome and body.
        SharedComponents.WindowPanelFrame {
            id: gitChromeFrame
            objectName: "gitChromeFrame"
            anchors.fill: parent
            z: 120
            visible: root.menuOpen
            fillVisible: false
            borderVisible: false
            glowVisible: false
            managed: true
            widgetName: "GIT"
            managedWashSafePerimeter: true
            managedCloseAccessibleName: "Close Git/GitHub window"
            widgetHeading:
                        root.activePage === "git"
                        ? root.gitView === "branches"
                          ? "GIT // BRANCHES"
                          : root.gitView === "changes"
                          ? "GIT // CHANGES"
                          : root.gitView === "history"
                          ? "GIT // HISTORY"
                          : root.gitView === "repository"
                          ? "GIT // REPOSITORY"
                          : "GIT // LOCAL REPOSITORY"
                        : "GITHUB // REMOTE AUTOMATION"
            managedHeadingColor: Colors.magenta
            managedDividerColor: Colors.cyan
            soulExplanation: "Git manages the local repository; GitHub presents remote automation and work items. Existing owner actions retain their authority."
            prismExplanation: "Orange identifies Git's frame and live status; cyan marks its inner frame and navigation; magenta identifies the active workspace."
            currentSize: root.managedSizeIds[root.resizeLevel]
            sizeOptions: root.managedSizeIds.map(level => ({
                id: level, label: level.toUpperCase()
            }))
            tesseractResizeParent: true
            tesseractResizeProgress: root.sizeTick
            tesseractResizeStops: root.sizeStops
            onManagedResizeProgressRequested: tick => root.requestSizeTick(tick)
            onManagedSizeRequested: level => root.requestWindowSize(level)
            geometryReady: placement.ready
            positionSupported: placement.movable
            geometryOutputName: root.screen?root.screen.name:""
            geometryOutput: placement.output
            geometryArea: placement.usableArea
            geometryFootprint: placement.footprint
            managedTitlePosition: placement.titleMargins
            managedTitleDragObjectName: "gitPositionDrag"
            managedTitleDragSubmit: (operation,args)=>placement.submit(operation,args)
            positionCustom: placement.custom
            positionReadout: placement.custom?"CUSTOM":"DEFAULT"
            lockSupported: true
            positionLocked: placement.positionLocked
            dimensionLocked: placement.dimensionLocked
            onManagedPositionRequested: (output,x,y)=>placement.request(output,x,y)
            onManagedPositionResetRequested: placement.reset()
            onManagedLocksRequested: (position,dimensions)=>placement.locks(position,dimensions)
            persistenceSupported: !!root.geometryStore
            persistenceAvailable: placement.saveAvailable
            persistenceDeferred: placement.deferred
            persistenceReadout: placement.readout
            onManagedGeometrySaveRequested: replace=>placement.save(replace)
            reloadSupported: true
            reloadAvailable: root.menuOpen && !gitService.actionBusy
                             && !(root.activePage === "git" && gitService.refreshing)
                             && !(root.activePage === "github" && githubService.refreshing)
            managedReloadAccessibleName: root.activePage === "github"
                     ? "Resync visible GitHub information" : "Refresh local Git information"
            onManagedReloadRequested: root.invokeGitHotkey("REFRESH")
            onManagedClosePointerPressDispatched: root.traceGitClose("close-pointer-press-dispatched")
            onManagedCloseRequested: {
                root.traceGitClose("close-activation-dispatched");
                root.close();
            }
            onVisibleChanged: {
                if (!visible && root.gitTraceOpenCycle > 0)
                    root.traceGitClose("close-frame-logically-hidden");
            }
            managedHeaderExtras: Component {
                Item {
                    implicitWidth: gitStatusRow.implicitWidth
                    Row {
                        id: gitStatusRow
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 8
                            Rectangle {
                                width: 94
                                height: 26
                                anchors.verticalCenter: parent.verticalCenter
        
                                color: Colors.dark
                                border.width: 1
                                border.color: Colors.orange
        
                                RectangularShadow {
                                    anchors.fill: parent
                                    spread: 3
                                    z: -1
                                    opacity: {
                                        if (root.activePage === "git")
                                            return gitService.available ? 0.50 : 0.30;
        
                                        return githubService.available ? 0.50 : 0.30;
                                    }
                                    color: {
                                        if (root.activePage === "git")
                                            return (gitService.refreshing || gitService.available) ? Colors.orange : Colors.red;
        
                                        return githubService.available ? Colors.orange : Colors.red;
                                    }
                                }
        
                                GohuText {
                                    id: pageStatusText
                                    anchors.centerIn: parent
        
                                    text: {
                                        if (root.activePage === "git")
                                            return gitService.refreshing ? (gitService.refreshDiagTimedOut ? "READING // SLOW" : "READING") : gitService.available ? "LOCAL LIVE" : "OFFLINE";
        
                                        return githubService.refreshing ? "READING" : githubService.available ? "PX LIVE" : "OFFLINE";
                                    }
        
                                    font.pixelSize: 8
                                    color: {
                                        if (root.activePage === "git")
                                            return (gitService.refreshing || gitService.available) ? Colors.orange : Colors.red;
        
                                        return githubService.available ? Colors.orange : Colors.red;
                                    }
        
                                    layer.enabled: Window.window !== null
                                    layer.effect: DropShadow {
                                        radius: 10
                                        samples: 11
                                        opacity: 0.82
                                        color: pageStatusText.color
                                        transparentBorder: true
                                    }
                                }
                            }
        
                            SharedComponents.DiagnosticsDockButton {
                                id: gitDiagnosticsButton
                                washSafePerimeter: true
                                anchors.verticalCenter: parent.verticalCenter
                                visible: root.activePage === "git"
                                available: root.menuOpen && visible
                                diagnosticsOpen: root.gitDiagnosticsOpen
                                onToggleRequested: root.gitDiagnosticsOpen = !root.gitDiagnosticsOpen
                            }
                    }
                }
            }
        }

        // Keep content and native overlays in their existing frame plane.
        Column {
            id: gitBody
            x: gitChromeFrame.managedBodyHost ? gitChromeFrame.managedBodyHost.x : 12
            y: gitChromeFrame.managedBodyHost ? gitChromeFrame.managedBodyHost.y : 63
            width: gitChromeFrame.managedBodyHost ? gitChromeFrame.managedBodyHost.width : 0
            height: gitChromeFrame.managedBodyHost ? gitChromeFrame.managedBodyHost.height : 0
            spacing: 12

            GohuText {
                width: parent.width
                text:
                        root.activePage === "git"
                        ? root.gitView === "branches"
                          ? "OPERATING MAP // BRANCHES + WORKSPACES + STACKS"
                          : root.gitView === "changes"
                          ? "WORKTREE // STAGE + COMMIT + STASH"
                          : root.gitView === "history"
                          ? "COMMIT GRAPH // LOCAL HISTORY"
                          : root.gitView === "repository"
                          ? "REMOTES // CONFIG + WORKTREES"
                          : "CONTROL SURFACE // LOCAL GIT"
                        : "PX CONTROL SURFACE // GITHUB ACTIONS"
                font.pixelSize: 10
                color: Colors.cyan
                elide: Text.ElideRight
            }

            Row {
                width: parent.width
                spacing: 10

                PageTab {
                    width: (parent.width - 10) / 2
                    objectName: "gitPageLocal"
                    label: "GIT // LOCAL"
                    selected: root.activePage === "git"
                    onTriggered: root.showGitPage()
                }

                PageTab {
                    width: (parent.width - 10) / 2
                    objectName: "gitPageGithub"
                    label: "GITHUB // REMOTE"
                    selected: root.activePage === "github"
                    onTriggered: root.showGithubPage()
                }
            }

            Item {
                width: parent.width
                height: Math.max(0, gitBody.height - 36 - 24 - 14)

                Item {
                    id: gitLocalPage

                    anchors.fill: parent
                    visible: root.activePage === "git"

                    Rectangle {
                        id: gitContextBar

                        anchors {
                            top: parent.top
                            left: parent.left
                            right: parent.right
                        }

                        height: root.gitCanGoBack ? 28 : 0
                        visible: root.gitCanGoBack
                        z: 1600
                        color: Colors.black
                        border.width: 1
                        border.color: Colors.magenta

                        BackDaggerButton {
                            id: gitBackButton
                            objectName: "gitNavigationBack"
                            anchors {
                                left: parent.left
                                top: parent.top
                                bottom: parent.bottom
                                margins: 3
                            }
                            width: 76
                            available: root.gitCanGoBack
                            Accessible.name: "Back to " + root.gitBackLabel
                            onBackRequested: root.goBackGitNavigation()
                        }

                        GohuText {
                            anchors {
                                left: gitBackButton.right
                                right: gitStackCount.left
                                verticalCenter: parent.verticalCenter
                                leftMargin: 8
                                rightMargin: 8
                            }

                            text: "FROM // " + root.gitBackLabel
                            font.pixelSize: 9
                            color: Colors.white
                            elide: Text.ElideMiddle
                        }

                        GohuText {
                            id: gitStackCount

                            anchors {
                                right: parent.right
                                verticalCenter: parent.verticalCenter
                                rightMargin: 7
                            }

                            width: 64
                            horizontalAlignment: Text.AlignRight
                            text:
                                "STACK "
                                + String(root.gitNavigationStack.length)
                            font.pixelSize: 8
                            color: Colors.magenta
                        }
                    }

                    MouseArea {
                        id: localTargetMenuShield

                        anchors.fill: parent
                        visible:
                            root.gitView === "control"
                            && root.localTargetMenuOpen
                        z: 1500
                        hoverEnabled: true
                        acceptedButtons: Qt.AllButtons

                        onClicked:
                            root.localTargetMenuOpen = false

                        onWheel: function(wheel) {
                            wheel.accepted = true;
                        }
                    }

                    Column {
                        id: gitControlCamera

                        // The repository map and output pane share the camera's
                        // remaining height. A chassis increase must enlarge
                        // useful work areas, not create a blank purple void.
                        // Control rows and action ownership stay at their
                        // established sizes at every tier.
                        readonly property int fixedRowsHeight:
                            branchControlStrip.height
                            + gitSyncControlStrip.height
                            + gitLocalToolStrip.height
                            + spacing * 4
                        readonly property int flexibleRowsHeight:
                            Math.max(0, height - fixedRowsHeight)
                        readonly property int branchMapHeight:
                            Math.max(140, Math.round(flexibleRowsHeight * 0.67))
                        readonly property int outputPanelHeight:
                            Math.max(70, flexibleRowsHeight - branchMapHeight)

                        anchors {
                            fill: parent
                            leftMargin: 46
                            rightMargin: 46
                            topMargin: root.gitCanGoBack ? 34 : 0
                            bottomMargin: 66
                        }
                        spacing: 10
                        visible: root.gitView === "control"

                        // ===== REPOSITORY / BRANCH CONTROL STRIP =====

                        Row {
                            id: branchControlStrip
                            objectName: "gitRepositoryControlStrip"

                            width: parent.width
                            height: 82
                            z: root.localTargetMenuOpen ? 900 : 0
                            spacing: 10

                            Rectangle {
                                width: (parent.width - 20) / 3
                                height: parent.height
                                color: Colors.dark
                                border.width: 1
                                border.color: Colors.orange

                                Column {
                                    anchors {
                                        fill: parent
                                        margins: 8
                                    }
                                    spacing: 5

                                    MetaLabel {
                                        text: "REPOSITORY"
                                        color: Colors.orange

                                        layer.effect: DropShadow {
                                            radius: 5
                                            samples: 7
                                            opacity: 0.38
                                            color: Colors.orange
                                            transparentBorder: true
                                        }
                                    }

                                    Row {
                                        width: parent.width
                                        height: 28
                                        spacing: 4

                                        GitActionButton {
                                            objectName: "gitRepositoryArrowPrevious"
                                            width: 28
                                            height: 28
                                            label: "<"
                                            keyboardNavigable: false
                                            activeFocusOnTab: false
                                            Accessible.role: Accessible.Button
                                            Accessible.name: label
                                            enabledAction: gitService.repoCount > 1
                                            onTriggered: if (enabledAction) gitService.cycleRepo(-1)
                                        }

                                        SelectorInput {
                                            width: parent.width - 64
                                            valueText: gitService.repoLabel
                                            placeholderText: "TYPE REPO NAME"
                                            accentColor: Colors.orange

                                            onSubmitted: function(value) {
                                                gitService.selectRepoText(value);
                                            }
                                        }

                                        GitActionButton {
                                            objectName: "gitRepositoryArrowNext"
                                            width: 28
                                            height: 28
                                            label: ">"
                                            keyboardNavigable: false
                                            activeFocusOnTab: false
                                            Accessible.role: Accessible.Button
                                            Accessible.name: label
                                            enabledAction: gitService.repoCount > 1
                                            onTriggered: if (enabledAction) gitService.cycleRepo(1)
                                        }
                                    }

                                    DimValue {
                                        width: parent.width
                                        text: gitService.repository + "  //  " + gitService.repoRoot
                                        font.pixelSize: 8
                                    }
                                }
                            }

                            Rectangle {
                                id: localTargetCard

                                width: (parent.width - 20) / 3
                                height: parent.height
                                z: root.localTargetMenuOpen ? 800 : 0
                                color: Colors.dark
                                border.width: 1
                                border.color: Colors.blue

                                Column {
                                    anchors {
                                        fill: parent
                                        margins: 8
                                    }
                                    spacing: 5

                                    BlueLabel {
                                        text: "LOCAL TARGET"

                                        layer.effect: DropShadow {
                                            radius: 6
                                            samples: 7
                                            opacity: 0.52
                                            color: Colors.blue
                                            transparentBorder: true
                                        }
                                    }

                                    Row {
                                        width: parent.width
                                        height: 28
                                        spacing: 4

                                        GitActionButton {
                                            id: localTargetSwitchButton

                                            width: 56
                                            height: 28
                                            label:
                                                branchWorkspaceService.actionBusy
                                                && branchWorkspaceService.actionName
                                                   === "SWITCH"
                                                ? "SWITCHING"
                                                : (
                                                    !gitService.localTrackCheckoutMode
                                                    && gitService.selectedLocalBranch
                                                    === gitService.branch
                                                  )
                                                ? "LIVE"
                                                : "SWITCH"
                                            enabledAction:
                                                gitService.repoIsLocal
                                                && !gitService.localTrackCheckoutMode
                                                && !!gitService.selectedLocalBranch
                                                && gitService.selectedLocalBranch
                                                   !== gitService.branch
                                                && !gitService.actionBusy
                                                && !gitService.refreshing
                                                && !branchWorkspaceService.actionBusy
                                                && !branchWorkspaceService.refreshing
                                            selectedAction:
                                                !gitService.localTrackCheckoutMode
                                                && !!gitService.selectedLocalBranch
                                                && gitService.selectedLocalBranch
                                                   === gitService.branch

                                            onTriggered: {
                                                root.localTargetMenuOpen = false;
                                                branchWorkspaceService.switchBranch(
                                                    gitService.selectedLocalBranch,
                                                    "origin",
                                                    false
                                                );
                                            }
                                        }

                                        SelectorInput {
                                            id: localTargetInput

                                            width: parent.width - 92
                                            valueText:
                                                gitService.localTargetDisplay
                                            placeholderText: "TYPE LOCAL TARGET"
                                            accentColor: Colors.blue
                                            textColor: Colors.blue
                                            editable:
                                                !gitService.actionBusy
                                                && !gitService.refreshing

                                            onEdited: function(value) {
                                                root.localTargetQuery = value;
                                                root.remoteTargetMenuOpen = false;
                                                root.localTargetMenuOpen = true;
                                                localTargetFlick.contentY = 0;
                                            }

                                            onSubmitted: function(value) {
                                                root.localTargetMenuOpen = false;

                                                if (gitService.selectLocalText(value)) {
                                                    root.targetMatchSource = "local";

                                                    Qt.callLater(function() {
                                                        localTargetInput
                                                            .syncDisplay(
                                                                gitService
                                                                    .localTargetDisplay
                                                            );
                                                    });
                                                }

                                                root.localTargetQuery = "";
                                            }
                                        }

                                        GitActionButton {
                                            width: 28
                                            height: 28
                                            label:
                                                root.localTargetMenuOpen
                                                ? "▲"
                                                : "▼"
                                            enabledAction:
                                                !gitService.actionBusy
                                                && !gitService.refreshing
                                            selectedAction:
                                                root.localTargetMenuOpen

                                            onTriggered: {
                                                root.localTargetQuery = "";
                                                root.remoteTargetMenuOpen = false;
                                                root.localTargetMenuOpen =
                                                    !root.localTargetMenuOpen;
                                            }
                                        }
                                    }

                                    Row {
                                        width: parent.width
                                        height: 20
                                        spacing: 6

                                        MetaLabel {
                                            width: 38
                                            text:
                                                gitService.localTrackCheckoutMode
                                                ? "MODE"
                                                : "TARGET"
                                        }

                                        OrangeValue {
                                            width: 64
                                            text:
                                                gitService.localTrackCheckoutMode
                                                ? "NEW"
                                                : gitService.selectedLocalHead
                                            font.pixelSize: 9
                                        }

                                        MetaValue {
                                            width:
                                                parent.width
                                                - 38
                                                - 64
                                                - 62
                                                - 18
                                            text:
                                                "LIVE "
                                                + gitService.branch
                                                + " // "
                                                + gitService.worktree
                                            font.pixelSize: 8
                                        }

                                        GitActionButton {
                                            id: targetMatchButton

                                            width: 62
                                            height: 20
                                            label:
                                                gitService.localTrackCheckoutMode
                                                ? (
                                                    root.trackRemoteLocalBranch()
                                                    ? "R→L"
                                                    : gitService.selectedRemoteBranch
                                                      ? "TRACK"
                                                      : "R→L"
                                                  )
                                                : root.targetsAreMatched()
                                                ? "MATCHED"
                                                : root.targetMatchSource === "remote"
                                                ? "R→L"
                                                : "L→R"
                                            enabledAction:
                                                !gitService.actionBusy
                                                && !gitService.refreshing
                                                && (
                                                    gitService.localTrackCheckoutMode
                                                    ? !!root.trackRemoteLocalBranch()
                                                    : (
                                                        !root.targetsAreMatched()
                                                        && (
                                                            root.targetMatchSource === "remote"
                                                            ? !!gitService.selectedRemoteBranch
                                                            : !!gitService.selectedLocalBranch
                                                          )
                                                      )
                                                   )
                                            selectedAction:
                                                gitService.localTrackCheckoutMode
                                                ? (
                                                    !!gitService.selectedRemoteBranch
                                                    && !root.trackRemoteLocalBranch()
                                                  )
                                                : root.targetsAreMatched()

                                            onTriggered:
                                                root.matchTargetSelectors()
                                        }
                                    }
                                }

                                Rectangle {
                                    id: localTargetDropdown

                                    parent: gitLocalPage
                                    visible: root.controlPageDemand && root.localTargetMenuOpen
                                    z: 1600
                                    x:
                                        branchControlStrip.x
                                        + localTargetCard.x
                                        + 8
                                    y:
                                        branchControlStrip.y
                                        + localTargetCard.y
                                        + 63
                                    width: localTargetCard.width - 16
                                    height:
                                        Math.min(
                                            root.localTargetRows.length
                                            + (root.showTrackChoice() ? 1 : 0),
                                            7
                                        ) * 30 + 8
                                    color: Colors.black
                                    border.width: 1
                                    border.color: Colors.blue
                                    clip: true

                                    RectangularShadow {
                                        anchors.fill: parent
                                        spread: 4
                                        z: -1
                                        opacity: 0.32
                                        color: Colors.blue
                                    }

                                    ListView {
                                        id: localTargetFlick

                                        anchors {
                                            left: parent.left
                                            right: parent.right
                                            top: parent.top
                                            bottom: parent.bottom
                                            leftMargin: 4
                                            rightMargin:
                                                localTargetScrollRail.visible
                                                ? 15
                                                : 4
                                            topMargin: 4
                                            bottomMargin: 4
                                        }

                                        clip: true
                                        orientation: ListView.Vertical
                                        cacheBuffer: 0
                                        reuseItems: true
                                        model: root.localTargetRows
                                        boundsBehavior: Flickable.StopAtBounds

                                        header: Rectangle {
                                            width: localTargetFlick.width
                                            height: visible ? 30 : 0
                                            visible: root.showTrackChoice()
                                            color:
                                                gitService.localTrackCheckoutMode
                                                ? Colors.yellow
                                                : trackChoiceMouse.containsMouse
                                                ? Colors.dark
                                                : Colors.black
                                        
                                            GohuText {
                                                anchors {
                                                    left: parent.left
                                                    right: parent.right
                                                    verticalCenter: parent.verticalCenter
                                                    leftMargin: 8
                                                    rightMargin: 8
                                                }
                                        
                                                text:
                                                    "TRACK // CHECKOUT REMOTE"
                                                font.pixelSize: 10
                                                color: Colors.white
                                                elide: Text.ElideRight
                                            }
                                        
                                            Rectangle {
                                                anchors {
                                                    left: parent.left
                                                    right: parent.right
                                                    bottom: parent.bottom
                                                }
                                                height: 1
                                                color: Colors.blue
                                                opacity: 0.30
                                            }
                                        
                                            MouseArea {
                                                id: trackChoiceMouse
                                        
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                        
                                                onClicked: {
                                                    gitService
                                                        .selectTrackCheckoutRemote();
                                                    root.targetMatchSource = "remote";
                                                    root.localTargetMenuOpen = false;
                                        
                                                    Qt.callLater(function() {
                                                        localTargetInput
                                                            .syncDisplay(
                                                                gitService
                                                                    .localTargetDisplay
                                                            );
                                                    });
                                                }
                                            }
                                        }

                                        delegate: Rectangle {
                                            required property int index
                                            required property var modelData
                                        
                                            width: localTargetFlick.width
                                            height: 30
                                        
                                            readonly property string branchName:
                                                String(
                                                    modelData.name
                                                    || ""
                                                )
                                            readonly property bool selected:
                                                !gitService.localTrackCheckoutMode
                                                && branchName
                                                   === gitService.selectedLocalBranch
                                            readonly property bool live:
                                                branchName
                                                === gitService.branch
                                        
                                            color:
                                                selected
                                                ? Colors.yellow
                                                : localChoiceMouse.containsMouse
                                                ? Colors.dark
                                                : Colors.black
                                        
                                            GohuText {
                                                anchors {
                                                    left: parent.left
                                                    right: parent.right
                                                    verticalCenter: parent.verticalCenter
                                                    leftMargin: 8
                                                    rightMargin: 8
                                                }
                                        
                                                text:
                                                    (parent.live
                                                     ? "LIVE // "
                                                     : "")
                                                    + String(
                                                        modelData.name
                                                        || "UNKNOWN"
                                                    )
                                                font.pixelSize: 10
                                                color:
                                                    parent.branchName === "main"
                                                    ? Colors.magenta
                                                    : parent.selected
                                                    ? Colors.magenta
                                                    : parent.live
                                                    ? Colors.orange
                                                    : Colors.blue
                                                elide: Text.ElideRight
                                            }
                                        
                                            Rectangle {
                                                anchors {
                                                    left: parent.left
                                                    right: parent.right
                                                    bottom: parent.bottom
                                                }
                                                height: 1
                                                color: Colors.blue
                                                opacity: 0.20
                                            }
                                        
                                            MouseArea {
                                                id: localChoiceMouse
                                        
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape:
                                                    Qt.PointingHandCursor
                                        
                                                onClicked: {
                                                    const branchName =
                                                        String(
                                                            parent.branchName
                                                            || ""
                                                        );
                                        
                                                    if (!branchName)
                                                        return;
                                        
                                                    if (
                                                        gitService
                                                            .selectLocalText(
                                                                branchName
                                                            )
                                                    ) {
                                                        root.targetMatchSource = "local";
                                                        root.localTargetQuery = "";
                                                        root.localTargetMenuOpen = false;
                                        
                                                        Qt.callLater(function() {
                                                            localTargetInput
                                                                .syncDisplay(
                                                                    gitService
                                                                        .localTargetDisplay
                                                                );
                                                        });
                                                    }
                                                }
                                            }
                                        }
                                    }
                                    NeonScrollBar {
                                        flickable: localTargetFlick
                                        handleStyle: "star"
                                        visible: localTargetFlick.visible && scrollable
                                    }

                                    Rectangle {
                                        id: localTargetScrollRail

                                        anchors {
                                            top: parent.top
                                            right: parent.right
                                            bottom: parent.bottom
                                            topMargin: 4
                                            rightMargin: 4
                                            bottomMargin: 4
                                        }

                                        width: 7
                                        visible:
                                            localTargetFlick.contentHeight
                                            > localTargetFlick.height + 1
                                        color: Colors.cyan
                                        opacity: 0.72
                                        border.width: 1
                                        border.color: Colors.cyan

                                        readonly property real maxContentY:
                                            Math.max(
                                                0,
                                                localTargetFlick.contentHeight
                                                - localTargetFlick.height
                                            )

                                        Repeater {
                                            model: root.controlLocalActivity

                                            Item {
                                                required property int index
                                                required property var modelData

                                                width: 11
                                                height: 7
                                                x: (parent.width - width) / 2
                                                z: 6

                                                y:
                                                    root.localTargetRows.length <= 1
                                                    ? (
                                                        localTargetScrollRail.height
                                                        - height
                                                      ) / 2
                                                    : (
                                                        localTargetScrollRail.height
                                                        - height
                                                      )
                                                      * Number(
                                                          modelData.rowIndex || 0
                                                        )
                                                      / Math.max(
                                                          1,
                                                          root.localTargetRows.length
                                                          - 1
                                                        )

                                                RectangularShadow {
                                                    anchors.centerIn: parent
                                                    width: 2
                                                    height: 2
                                                    radius: 1
                                                    spread: 2
                                                    opacity:
                                                        0.30
                                                        * Number(
                                                            parent.modelData
                                                                .intensity || 0
                                                          )
                                                    color: Colors.orange
                                                }

                                                RectangularShadow {
                                                    anchors.centerIn: parent
                                                    width: 1
                                                    height: 1
                                                    radius: 1
                                                    spread: 1
                                                    opacity:
                                                        0.90
                                                        * Number(
                                                            parent.modelData
                                                                .intensity || 0
                                                          )
                                                    color: Colors.orange
                                                }

                                                MouseArea {
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor

                                                    onClicked:
                                                        root.scrollLocalResultIntoView(
                                                            Number(
                                                                parent.modelData
                                                                    .rowIndex || 0
                                                            )
                                                        )
                                                }
                                            }
                                        }

                                        Rectangle {
                                            id: localTargetScrollHandle

                                            width: parent.width
                                            height:
                                                Math.max(
                                                    20,
                                                    parent.height
                                                    * Math.min(
                                                        1,
                                                        localTargetFlick.height
                                                        / Math.max(
                                                            localTargetFlick.contentHeight,
                                                            1
                                                        )
                                                    )
                                                )
                                            y:
                                                parent.maxContentY > 0
                                                ? (
                                                    localTargetFlick.contentY
                                                    / parent.maxContentY
                                                  )
                                                  * (
                                                      parent.height
                                                      - height
                                                    )
                                                : 0
                                            color: Colors.magenta
                                            border.width: 1
                                            border.color: Colors.magenta
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor

                                            function scrollTo(mouseY) {
                                                const travel =
                                                    localTargetScrollRail.height
                                                    - localTargetScrollHandle.height;
                                                const target =
                                                    mouseY
                                                    - localTargetScrollHandle.height
                                                      / 2;
                                                const ratio =
                                                    travel > 0
                                                    ? Math.max(
                                                          0,
                                                          Math.min(
                                                              1,
                                                              target
                                                              / travel
                                                          )
                                                      )
                                                    : 0;

                                                localTargetFlick.contentY =
                                                    ratio
                                                    * localTargetScrollRail
                                                        .maxContentY;
                                            }

                                            onPressed: function(mouse) {
                                                scrollTo(mouse.y);
                                            }

                                            onPositionChanged: function(mouse) {
                                                if (pressed)
                                                    scrollTo(mouse.y);
                                            }

                                            onWheel: function(wheel) {
                                                const step =
                                                    wheel.angleDelta.y > 0
                                                    ? -30
                                                    : 30;

                                                localTargetFlick.contentY =
                                                    Math.max(
                                                        0,
                                                        Math.min(
                                                            localTargetScrollRail
                                                                .maxContentY,
                                                            localTargetFlick
                                                                .contentY
                                                            + step
                                                        )
                                                    );
                                                wheel.accepted = true;
                                            }
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                id: remoteTargetCard

                                width: (parent.width - 20) / 3
                                height: parent.height
                                z: root.remoteTargetMenuOpen ? 800 : 0
                                color: Colors.dark
                                border.width: 1
                                border.color: Colors.magenta

                                Column {
                                    anchors {
                                        fill: parent
                                        margins: 8
                                    }
                                    spacing: 5

                                    MetaLabel {
                                        text: "REMOTE TARGET"
                                        color: Colors.magenta

                                        layer.effect: DropShadow {
                                            radius: 6
                                            samples: 7
                                            opacity: 0.48
                                            color: Colors.magenta
                                            transparentBorder: true
                                        }
                                    }

                                    Row {
                                        width: parent.width
                                        height: 28
                                        spacing: 4

                                        GitActionButton {
                                            width: 28
                                            height: 28
                                            label: "<"
                                            enabledAction: gitService.remoteBranchCount > 0
                                            onTriggered: {
                                                root.remoteTargetMenuOpen = false;
                                                root.remoteTargetQuery = "";
                                                gitService.cycleRemote(-1);
                                                root.targetMatchSource = "remote";
                                            }
                                        }

                                        SelectorInput {
                                            id: remoteTargetInput

                                            width: parent.width - 64
                                            valueText: gitService.selectedRemoteBranch
                                            placeholderText: "TYPE REMOTE BRANCH"
                                            accentColor: Colors.magenta

                                            onEdited: function(value) {
                                                root.remoteTargetQuery = value;
                                                root.localTargetMenuOpen = false;
                                                root.remoteTargetMenuOpen =
                                                    String(value || "").trim().length > 0;
                                            }

                                            onSubmitted: function(value) {
                                                root.remoteTargetMenuOpen = false;

                                                if (gitService.selectRemoteText(value))
                                                    root.targetMatchSource = "remote";

                                                root.remoteTargetQuery = "";
                                            }
                                        }

                                        GitActionButton {
                                            width: 28
                                            height: 28
                                            label: ">"
                                            enabledAction: gitService.remoteBranchCount > 0
                                            onTriggered: {
                                                root.remoteTargetMenuOpen = false;
                                                root.remoteTargetQuery = "";
                                                gitService.cycleRemote(1);
                                                root.targetMatchSource = "remote";
                                            }
                                        }
                                    }

                                    GohuText {
                                        width: parent.width
                                        text:
                                            gitService.selectedRemoteExists
                                            ? "EXISTING REMOTE BRANCH"
                                            : gitService.selectedRemoteBranch
                                              ? "WILL CREATE THIS REMOTE BRANCH"
                                              : "NO REMOTE BRANCH AVAILABLE"
                                        font.pixelSize: 8
                                        color:
                                            gitService.selectedRemoteExists
                                            ? Colors.white
                                            : Colors.magenta
                                        elide: Text.ElideRight
                                    }
                                }

                                Rectangle {
                                    id: remoteTargetDropdown

                                    parent: gitLocalPage
                                    visible: root.controlPageDemand && root.remoteTargetMenuOpen
                                        && root.remoteTargetRows.length > 0
                                    z: 1600
                                    x:
                                        branchControlStrip.x
                                        + remoteTargetCard.x
                                        + 8
                                    y:
                                        branchControlStrip.y
                                        + remoteTargetCard.y
                                        + 63
                                    width: remoteTargetCard.width - 16
                                    height: root.remoteTargetRows.length > 0
                                        ? root.remoteTargetRows.length * 30 + 8 : 0
                                    color: Colors.black
                                    border.width: 1
                                    border.color: Colors.magenta
                                    clip: true

                                    RectangularShadow {
                                        anchors.fill: parent
                                        spread: 4
                                        z: -1
                                        opacity: 0.34
                                        color: Colors.magenta
                                    }

                                    Column {
                                        anchors {
                                            fill: parent
                                            margins: 4
                                        }

                                        Repeater {
                                            // Building suggestions while closed caused
                                            // every remote-branch append to scan
                                            // the growing model again.
                                            model: root.remoteTargetRows

                                            Rectangle {
                                                required property int index
                                                required property var modelData

                                                width: parent.width
                                                height: 30

                                                readonly property string branchName:
                                                    String(modelData.name || "")

                                                color:
                                                    remoteChoiceMouse.containsMouse
                                                    ? Colors.dark
                                                    : Colors.black

                                                Item {
                                                    width: 10
                                                    height: 8
                                                    anchors {
                                                        left: parent.left
                                                        leftMargin: 2
                                                        verticalCenter:
                                                            parent.verticalCenter
                                                    }
                                                    visible:
                                                        root.remoteRecentRank(
                                                            parent.branchName
                                                        ) >= 0

                                                    RectangularShadow {
                                                        anchors.centerIn: parent
                                                        width: 2
                                                        height: 2
                                                        radius: 1
                                                        spread: 2
                                                        opacity:
                                                            0.30
                                                            * root.recentGlowIntensity(
                                                                root.remoteRecentRank(
                                                                    parent.parent
                                                                        .branchName
                                                                )
                                                            )
                                                        color: Colors.orange
                                                    }

                                                    RectangularShadow {
                                                        anchors.centerIn: parent
                                                        width: 1
                                                        height: 1
                                                        radius: 1
                                                        spread: 1
                                                        opacity:
                                                            0.90
                                                            * root.recentGlowIntensity(
                                                                root.remoteRecentRank(
                                                                    parent.parent
                                                                        .branchName
                                                                )
                                                            )
                                                        color: Colors.orange
                                                    }
                                                }

                                                GohuText {
                                                    anchors {
                                                        left: parent.left
                                                        right: parent.right
                                                        verticalCenter: parent.verticalCenter
                                                        leftMargin: 9
                                                        rightMargin: 8
                                                    }
                                                    text: parent.branchName
                                                    font.pixelSize: 10
                                                    color:
                                                        root.remoteRecentRank(
                                                            parent.branchName
                                                        ) >= 0
                                                        ? Colors.white
                                                        : Colors.magenta
                                                    elide: Text.ElideRight
                                                }

                                                MouseArea {
                                                    id: remoteChoiceMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor

                                                    onClicked: {
                                                        gitService.selectRemote(
                                                            Number(
                                                                parent.modelData
                                                                    .originalIndex
                                                            )
                                                        );
                                                        root.targetMatchSource = "remote";
                                                        root.remoteTargetQuery = "";
                                                        root.remoteTargetMenuOpen = false;
                                                        remoteTargetInput.syncDisplay(
                                                            gitService.selectedRemoteBranch
                                                        );
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // ===== BRANCH MAP ==============================

                        Item {
                            id: controlMapSlot
                            width: parent.width
                            height: gitControlCamera.branchMapHeight

                            Loader {
                                id: controlMapLoader
                                objectName: "gitControlMapViewportLoader"
                                anchors.fill: parent
                                readonly property bool viewportExposed: gitControlCamera.visible
                                    && width > 0 && root.controlMapIntersectsViewport(controlMapSlot.y, height, gitControlCamera.height)
                                active: false
                                asynchronous: true
                                visible: (requested || warmPresentation) && status === Loader.Ready

                                readonly property bool warmPresentation: root.warmCachedMapPreview
                                    && root.menuOpen && root.activePage === "git" && root.gitView === "control"
                                    && viewportExposed && status === Loader.Ready
                                    && root.gitSnapshotFresh() && !!item && item.cachedViewportReady
                                readonly property bool requested: root.controlMapDemand
                                readonly property var topologyBackend: gitService
                                readonly property var custodyBackend:
                                    root.gitMapCustodyEnabled ? sharedMapCustody : null

                                // First demand starts incubation; retain the host
                                // afterward so map browsing/custody state survives.
                                function requestConstruction() {
                                    if (requested && !active)
                                        active = true;
                                }
                                onRequestedChanged: requestConstruction()
                                Component.onCompleted: requestConstruction()

                                sourceComponent: FullHistoryMap.GitMapControlHost {
                                    custodyController: controlMapLoader.custodyBackend
                                    repoRoot: controlMapLoader.topologyBackend.repoIsLocal
                                        ? controlMapLoader.topologyBackend.repoPath : ""
                                    operatorActive: controlMapLoader.requested
                                    retireInactivePages: true
                                    keepLoadedTopPage: root.warmCachedMapPreview
                                    cachedPresentationActive: controlMapLoader.warmPresentation

                                    topologyService: controlMapLoader.topologyBackend
                                    titleText: "REPOSITORY BRANCH MAP"
                                    selectedSha: root.selectedGitCommitSha

                                    onCommitSelected: function(sha) {
                                        const candidate = String(sha || "");
                                        root.selectedGitCommitSha =
                                            root.selectedGitCommitSha === candidate
                                            ? ""
                                            : candidate;
                                    }
                                }
                            }
                        }

                        // ===== SYNC CONTROLS ===========================

                        Rectangle {
                            id: gitSyncControlStrip
                            width: parent.width
                            height: 58
                            color: Colors.dark
                            border.width: 1
                            border.color: Colors.orange

                            Row {
                                anchors {
                                    fill: parent
                                    margins: 8
                                }
                                spacing: 8

                                Column {
                                    width: parent.width - 476
                                    height: parent.height
                                    spacing: 3

                                    SectionLabel {
                                        text: "SYNC // EXPLICIT DIRECTION"
                                    }

                                    GohuText {
                                        width: parent.width
                                        text:
                                            !gitService.repoIsLocal
                                            ? "CLONE "
                                              + (
                                                  gitService.repoRemoteSlug
                                                  || gitService.repoLabel
                                                )
                                              + " → ~/Projects/"
                                              + gitService.repoLabel
                                              + " // PUSH UNLOCKS AFTER CLONE"
                                            : gitService.localTrackCheckoutMode
                                              ? "PULL // TRACK "
                                                + (
                                                    gitService.selectedRemoteBranch
                                                    ? gitService.selectedRemoteBranch
                                                    : "NO REMOTE"
                                                  )
                                                + " → NEW LOCAL + LIVE CHECKOUT"
                                              : gitService.earlyPullTarget
                                                ? "PULL " + gitService.earlyPullTarget.upstream
                                                  + " → " + gitService.earlyPullTarget.branch
                                                : "PULL "
                                                + (
                                                    gitService.pullSourceMode === "upstream"
                                                    ? "UPSTREAM "
                                                    : "TARGET "
                                                  )
                                                + (
                                                    gitService.pullSourceTarget
                                                    ? gitService.pullSourceTarget
                                                    : "NONE"
                                                  )
                                                + " → "
                                                + (
                                                    gitService.selectedLocalBranch
                                                    ? gitService.selectedLocalBranch
                                                    : "NONE"
                                                  )
                                                + " // PUSH "
                                                + (
                                                    gitService.selectedLocalBranch
                                                    ? gitService.selectedLocalBranch
                                                    : "NONE"
                                                  )
                                                + " → "
                                                + (
                                                    gitService.selectedRemoteBranch
                                                    ? gitService.selectedRemoteBranch
                                                    : "REMOTE"
                                                  )
                                        font.pixelSize: 8
                                        color: Colors.white
                                        elide: Text.ElideRight
                                    }

                                    GohuText {
                                        width: parent.width
                                        text:
                                            !gitService.repoIsLocal
                                            ? "REMOTE ONLY // CLONE CREATES THE LOCAL BED"
                                            : gitService.localTrackCheckoutMode
                                              ? "TRACK MODE // PULL WILL CREATE + SWITCH LIVE CHECKOUT"
                                              : gitService.earlyPullTarget
                                                ? "CHECKED-OUT UPSTREAM // FULL REPOSITORY VIEW LOADING"
                                              : (
                                                  gitService.selectedLocalUpstream
                                                  || gitService.selectedLocalMatchingRemote
                                                )
                                              ? "TARGET TRACKING "
                                                + (
                                                    gitService.selectedLocalUpstream
                                                    || gitService.selectedLocalMatchingRemote
                                                  )
                                                + "  //  LIVE CHECKOUT "
                                                + gitService.branch
                                              : "TARGET HAS NO MATCHING REMOTE // LIVE CHECKOUT "
                                                + gitService.branch
                                        font.pixelSize: 8
                                        color:
                                            !gitService.repoIsLocal
                                            ? Colors.blue
                                            : (
                                                gitService.earlyPullTarget
                                                || gitService.selectedLocalUpstream
                                                || gitService.selectedLocalMatchingRemote
                                              )
                                              ? Colors.cyan
                                              : Colors.magenta
                                        elide: Text.ElideRight
                                    }
                                }

                                GitPrimaryAction {
                                    width: 94
                                    height: 36
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.verticalCenterOffset: 2
                                    objectName: "gitControlFetch"
                                    label: "FETCH"
                                    operationKey: "fetch"
                                    keyboardRow: 0
                                    enabledAction:
                                        gitService.repoIsLocal
                                        && !gitService.actionBusy
                                    selectedAction: gitService.actionTitle === "FETCH"
                                    onTriggered: gitService.runSyncAction("fetch")
                                }

                                GitPrimaryAction {
                                    width: 104
                                    height: 36
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.verticalCenterOffset: 2
                                    label:
                                        gitService.repoIsLocal
                                        ? "PULL"
                                        : "CLONE"
                                    objectName: "gitControlPull"
                                    operationKey: gitService.repoIsLocal ? "pull" : "clone"
                                    keyboardRow: 0
                                    leftIcon: "◂"
                                    iconPixelSize: 29
                                    actionAccentColor: Colors.magenta
                                    blueAccent: !gitService.repoIsLocal
                                    enabledAction:
                                        !gitService.actionBusy
                                        && (
                                            gitService.repoIsLocal
                                            ? gitService.pullSourceTargetValid
                                            : !!gitService.repoRemoteSlug
                                        )
                                    selectedAction:
                                        gitService.actionTitle
                                        === (
                                            gitService.repoIsLocal
                                            ? (
                                                gitService.localTrackCheckoutMode
                                                ? "TRACK // CHECKOUT"
                                                : "PULL"
                                              )
                                            : "CLONE"
                                        )
                                    onTriggered: {
                                        if (gitService.repoIsLocal)
                                            gitService.runSyncAction("pull");
                                        else
                                            gitService.runSyncAction("clone");
                                    }
                                }

                                GitActionButton {
                                    width: 58
                                    height: 36
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.verticalCenterOffset: 2
                                    label: gitService.pullSourceLabel
                                    keyboardNavigable: false
                                    orangeAccent:
                                        gitService.localTrackCheckoutMode
                                        || gitService.pullSourceMode === "target"
                                    enabledAction:
                                        gitService.repoIsLocal
                                        && !gitService.actionBusy
                                        && !gitService.localTrackCheckoutMode
                                    selectedAction:
                                        gitService.repoIsLocal
                                        && (
                                            gitService.localTrackCheckoutMode
                                            || gitService.pullSourceMode === "upstream"
                                        )
                                    onTriggered: gitService.cyclePullSource()
                                }

                                ModeActuator {
                                    width: 52
                                    height: 36
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.verticalCenterOffset: 2
                                    icon: gitService.pullModeIcon
                                    tag: gitService.pullModeLabel
                                    active: true
                                    modeColor:
                                        gitService.pullMode === "ff-only"
                                        ? Colors.magenta
                                        : Colors.orange
                                    enabledAction:
                                        gitService.repoIsLocal
                                        && !gitService.actionBusy
                                        && !gitService.localTrackCheckoutMode
                                    onTriggered: gitService.cyclePullMode()
                                }

                                GitPrimaryAction {
                                    width: 124
                                    height: 36
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.verticalCenterOffset: 2
                                    label:
                                        !gitService.repoIsLocal
                                        ? "PUSH"
                                        : gitService.selectedRemoteExists
                                          ? "PUSH"
                                          : "CREATE REMOTE"
                                    operationKey: "push"
                                    keyboardRow: 0
                                    rightIcon:
                                        gitService.repoIsLocal
                                        && gitService.selectedRemoteExists
                                        ? "▸"
                                        : ""
                                    iconPixelSize: 29
                                    actionAccentColor: Colors.magenta
                                    enabledAction:
                                        gitService.repoIsLocal
                                        && !gitService.actionBusy
                                        && !gitService.localTrackCheckoutMode
                                        && !!gitService.selectedRemoteBranch
                                    selectedAction: gitService.actionTitle === "PUSH"
                                    onTriggered: gitService.runSyncAction("push")
                                }
                            }
                        }

                        // ===== LOCAL TOOLS =============================

                        Row {
                            id: gitLocalToolStrip
                            width: parent.width
                            height: 36
                            spacing: 10

                            GitPrimaryAction {
                                width: 124
                                height: 36
                                label: "STATUS"
                                keyboardRow: 1
                                enabledAction: !gitService.actionBusy
                                selectedAction: gitService.actionTitle === "STATUS"
                                onTriggered: gitService.runReadAction("status")
                            }

                            GitPrimaryAction {
                                width: 124
                                height: 36
                                label: "DIFF"
                                actionAccentColor: Colors.blue
                                keyboardRow: 1
                                enabledAction: !gitService.actionBusy
                                selectedAction: gitService.actionTitle === "DIFF"
                                onTriggered: gitService.runReadAction("diff")
                            }

                            GitPrimaryAction {
                                width: 124
                                height: 36
                                label: "LOG"
                                actionAccentColor: Colors.green
                                keyboardRow: 1
                                enabledAction: !gitService.actionBusy
                                selectedAction: gitService.actionTitle === "LOG"
                                onTriggered: gitService.runReadAction("log")
                            }

                            GitPrimaryAction {
                                width: 124
                                height: 36
                                label: "LAZYGIT"
                                actionAccentColor: Colors.yellow
                                keyboardRow: 1
                                enabledAction: true
                                onTriggered: gitService.launchLazygit()
                            }

                            Rectangle {
                                width: parent.width - 536
                                height: parent.height

                                readonly property bool cleanIdle:
                                    !gitService.actionBusy
                                    && gitService.worktree === "CLEAN"

                                color: Colors.dark
                                border.width: 1
                                border.color:
                                    gitService.actionExitCode === 0
                                    ? Colors.cyan
                                    : Colors.red

                                GohuText {
                                    anchors.centerIn: parent
                                    text:
                                        gitService.actionBusy
                                        ? gitService.actionTitle + " // " + gitService.actionStage
                                        : gitService.worktree
                                    font.pixelSize: 11
                                    color:
                                        gitService.actionExitCode === 0
                                        ? Colors.cyan
                                        : Colors.red
                                    opacity:
                                        parent.cleanIdle
                                        ? 0.34
                                        : 1.0
                                }
                            }
                        }

                        Rectangle {
                            id: gitOutputPanel
                            width: parent.width
                            height: gitControlCamera.outputPanelHeight
                            color: Colors.dark
                            border.width: 1
                            border.color:
                                gitService.actionExitCode === 0
                                ? Colors.cyan
                                : Colors.red

                            // Presentation-only. Never edit the canonical
                            // actionOutput: Details always shows every byte.
                            property bool showDetails: false

                            // Presentation-only formatting of known timing
                            // shapes. Every named field and its numeric value is
                            // preserved, with [ms] applying to the entire row.
                            // Unrecognized lines, Git output, errors and warnings
                            // remain byte-for-byte unchanged.
                            function compactGitTimingLine(line) {
                                const value = String(line || "");
                                let m = /^JOURNAL PROFILE \/\/ (BEGIN|COMPLETE|FAIL) clone (\d+) ms \/\/ record (\d+) ms \/\/ entries (\d+) ms \/\/ persist (\d+) ms \/\/ notify (\d+) ms \/\/ mutation (\d+) ms$/.exec(value);
                                if (m) {
                                    return "JOURNAL PROFILE " + m[1] + " [ms] │ "
                                        + "clone " + m[2] + " · record " + m[3]
                                        + " · entries " + m[4] + " · persist " + m[5]
                                        + " · notify " + m[6] + " · mutation " + m[7];
                                }

                                m = /^(PREPARED|FINISHED) \/\/ (snapshot|after snapshot) (\d+) ms \/\/ journal (\d+) ms \(encode (\d+) ms \/ disk (\d+) ms\)$/.exec(value);
                                if (m) {
                                    return m[1] + " [ms] │ " + m[2] + " " + m[3]
                                        + " · journal " + m[4]
                                        + " (encode " + m[5] + " · disk " + m[6] + ")";
                                }

                                m = /^REFRESHED \/\/ repository view (\d+) ms$/.exec(value);
                                if (m)
                                    return "REFRESHED │ repository view " + m[1] + "ms";
                                return value;
                            }

                            function normalGitOutput(output, isSync, repoViewMs) {
                                const full = String(output || "");
                                if (!isSync)
                                    return full;

                                const lines = full.split("\n");
                                // A second REFRESHED line represents another
                                // event even when its number happens to match.
                                // Suppress only the single exact row already
                                // represented in the header.
                                const pinnedViewLine = repoViewMs >= 0
                                    ? "REFRESHED // repository view " + repoViewMs + " ms"
                                    : "";
                                const matches = pinnedViewLine
                                    ? lines.filter(function(line) {
                                        return String(line || "").trim() === pinnedViewLine;
                                    }).length : 0;
                                return lines.filter(function(line) {
                                    const value = String(line || "").trim();
                                    // DETAILS keeps every byte. NORMAL removes
                                    // only this sole exact header duplicate.
                                    if (matches === 1 && value === pinnedViewLine)
                                        return false;
                                    // These two status-only lines duplicate
                                    // the already visible operation stage.
                                    if (value === "RUNNING // Git subprocess started"
                                            || value === "FINALIZING // collecting repository evidence")
                                        return false;
                                    return true;
                                }).map(function(line) {
                                    return compactGitTimingLine(line);
                                }).join("\n");
                            }

                            SharedComponents.ActionButton {
                                id: gitOutputModeToggle
                                visible: syncTimingHeader.isSyncOutput
                                anchors {
                                    top: parent.top
                                    right: parent.right
                                    topMargin: 3
                                    rightMargin: 7
                                }
                                width: 65
                                height: 16
                                label: gitOutputPanel.showDetails ? "DETAILS" : "NORMAL"
                                labelPixelSize: 8
                                labelMinimumPixelSize: 8
                                contentPadding: 3
                                accentColor: Colors.cyan
                                selected: gitOutputPanel.showDetails
                                selectedFillColor: Colors.magenta
                                selectedForegroundColor: Colors.black
                                selectedBorderColor: Colors.magenta
                                softGlowEnabled: false
                                onClicked: gitOutputPanel.showDetails =
                                    !gitOutputPanel.showDetails
                            }

                            GohuText {
                                anchors {
                                    top: parent.top
                                    left: parent.left
                                    right: gitOutputModeToggle.visible
                                        ? gitOutputModeToggle.left : parent.right
                                }
                                anchors.topMargin: 7
                                anchors.leftMargin: 9
                                anchors.rightMargin: 9
                                elide: Text.ElideRight
                                text:
                                    gitService.actionBusy
                                    ? gitService.actionTitle + " // " + gitService.actionStage
                                    : gitService.actionTitle + " // OUTPUT"
                                font.pixelSize: 10
                                color:
                                    gitService.actionExitCode === 0
                                    ? Colors.orange
                                    : Colors.red

                                layer.enabled: Window.window !== null
                                layer.effect: DropShadow {
                                    radius: 8
                                    samples: 9
                                    opacity: 0.62
                                    color:
                                        gitService.actionExitCode === 0
                                        ? Colors.orange
                                        : Colors.red
                                    transparentBorder: true
                                }
                            }

                            // Compact Fetch/Pull phase timings share the existing
                            // output header. The separate journal detail stays
                            // below; these values replace the duplicate log row.
                            GohuText {
                                id: syncTimingHeader
                                readonly property bool isSyncOutput:
                                    (gitService.syncTimingAction === "fetch"
                                     || gitService.syncTimingAction === "pull")
                                    && gitService.actionTitle.toLowerCase()
                                        === gitService.syncTimingAction

                                function briefMs(value) {
                                    if (value < 0)
                                        return "…";
                                    if (value >= 1000)
                                        return (value / 1000).toFixed(2) + "s";
                                    return value + "ms";
                                }

                                visible: isSyncOutput
                                anchors {
                                    top: parent.top
                                    left: parent.left
                                    right: parent.right
                                }
                                anchors.topMargin: 19
                                anchors.leftMargin: 9
                                anchors.rightMargin: 9
                                font.pixelSize: 9
                                color: Colors.cyan
                                text:
                                    "PREPARE " + briefMs(gitService.syncTimingPrepareMs)
                                    + " · GIT " + briefMs(gitService.syncTimingGitMs)
                                    + " · FINALIZE " + briefMs(gitService.syncTimingFinalizeMs)
                                    + " · REFRESH " + briefMs(gitService.syncTimingRefreshMs)
                                    + " (VIEW " + briefMs(gitService.syncTimingRepoViewMs) + ")"
                                    + " · TOTAL " + briefMs(gitService.syncTimingTotalMs)
                                // One row, same header slot; fit rather than
                                // ellide a unique measurement on small menus.
                                fontSizeMode: Text.HorizontalFit
                                minimumPixelSize: 7
                                elide: Text.ElideNone
                            }

                            Flickable {
                                id: syntagmaPane2
                                anchors {
                                    top: parent.top
                                    bottom: parent.bottom
                                    left: parent.left
                                    right: parent.right
                                }
                                anchors.topMargin:
                                    syncTimingHeader.visible ? 33 : 24
                                anchors.bottomMargin: 7
                                anchors.leftMargin: 9
                                anchors.rightMargin: 9

                                clip: true
                                contentWidth: width
                                contentHeight: Math.max(height, localOutputText.implicitHeight)
                                boundsBehavior: Flickable.StopAtBounds

                                GohuText {
                                    id: localOutputText
                                    width: parent.width
                                    // Do not format or lay out retained output while Control is hidden.
                                    text: !root.controlPageDemand ? ""
                                        : gitOutputPanel.showDetails
                                        ? gitService.actionOutput
                                        : gitOutputPanel.normalGitOutput(
                                            gitService.actionOutput,
                                            syncTimingHeader.isSyncOutput,
                                            gitService.syncTimingRepoViewMs)
                                    font.pixelSize: 11
                                    color: Colors.white
                                    wrapMode: Text.WrapAnywhere

                                    // The text can span the entire Git output, not just
                                    // the clipped viewport. Never render it into a
                                    // content-sized offscreen shadow texture.
                                }
                            }
                            NeonScrollBar {
                                flickable: syntagmaPane2
                                handleStyle: "star"
                                visible: syntagmaPane2.visible && scrollable
                            }
                        }
                    }

                    Loader {
                        id: gitRepositoryViewLoader
                        anchors {
                            top: parent.top
                            left: parent.left
                            right: parent.right
                            bottom: gitModeButtonRow.top
                            topMargin: root.gitCanGoBack ? 34 : 0
                            bottomMargin: 8
                        }
                        active: false
                        asynchronous: false
                        readonly property bool progressive: root.gitRepositoryProgressiveCandidate === true
                        property var retainedState: null
                        // Explicit outer service references; the child also
                        // declares properties named repositoryService etc.
                        readonly property var repositoryBackend: repositoryService
                        readonly property var workspaceBackend: branchWorkspaceService
                        readonly property var gitBackend: gitService
                        property bool requested:
                            root.activePage === "git" && root.gitView === "repository"
                            && (!(root.gitRepositoryRetirementCandidate || progressive) || (root.menuOpen && root.openContentReady))
                        readonly property bool retirementPending:
                            root.gitRepositoryRetirementCandidate && !root.menuOpen
                            && active && status === Loader.Ready && !repositoryBackend.refreshing
                            && !repositoryBackend.actionBusy
                            && repositoryBackend.tagRemoteCheckState !== "CHECKING"
                            && !workspaceBackend.refreshing && !workspaceBackend.actionBusy
                            && !root.activeTextEditor

                        function ensureLoaded() {
                            asynchronous = false;
                            return startConstruction();
                        }
                        function requestConstruction() {
                            if (!requested || active)
                                return;
                            asynchronous = progressive;
                            startConstruction();
                        }
                        function startConstruction() {
                            if (!active) {
                                if (root.gitLifecycleTraceEnabled === true)
                                    root.traceGitLifecycle("repository", "construct-enter", "");
                                active = true;
                                if (root.gitLifecycleTraceEnabled === true)
                                    root.traceGitLifecycle("repository", "construct-return", "item=" + !!item);
                            }
                            return item;
                        }
                        onRequestedChanged: requestConstruction()
                        Component.onCompleted: requestConstruction()
                        onLoaded: {
                            if (root.gitLifecycleTraceEnabled === true)
                                root.traceGitLifecycle("repository", "loader-loaded", "");
                            if (!root.gitRepositoryRetirementCandidate || !retainedState)
                                return;
                            // The snapshot contains browsing state only. Never
                            // apply one repository's state to a different target.
                            item.restoreRetirementState(retainedState);
                            retainedState = null;
                            if (root.gitLifecycleTraceEnabled === true)
                                root.traceGitLifecycle("repository", "restore-return", "");
                        }
                        Timer {
                            interval: 0
                            repeat: false
                            running: gitRepositoryViewLoader.retirementPending
                            onTriggered: {
                                const loader = gitRepositoryViewLoader;
                                if (!loader.retirementPending || !loader.item)
                                    return;
                                const state = loader.item.captureRetirementState();
                                if (!state)
                                    return;
                                loader.retainedState = state;
                                if (root.gitLifecycleTraceEnabled === true)
                                    root.traceGitLifecycle("repository", "retire-enter", "");
                                loader.active = false;
                                if (root.gitLifecycleTraceEnabled === true)
                                    root.traceGitLifecycle("repository", "retire-return", "item=" + !!loader.item);
                            }
                        }
                        sourceComponent: GitRepositoryView {
                            visible: root.gitView === "repository"
                                && (!(root.gitRepositoryRetirementCandidate || gitRepositoryViewLoader.progressive) || (root.menuOpen && root.openContentReady))
                            repositoryService: gitRepositoryViewLoader.repositoryBackend
                            gitService: gitRepositoryViewLoader.gitBackend
                            branchWorkspaceService: gitRepositoryViewLoader.workspaceBackend
                            keyboardHost: root
                        }
                    }

                    Loader {
                        id: gitHistoryViewLoader
                        anchors {
                            top: parent.top
                            left: parent.left
                            right: parent.right
                            bottom: gitModeButtonRow.top
                            topMargin: root.gitCanGoBack ? 34 : 0
                            bottomMargin: 8
                        }
                        active: false
                        asynchronous: false
                        readonly property bool progressive: root.gitHistoryProgressiveCandidate === true
                        property var retainedState: null
                        property bool contextualRefreshOwned: false
                        readonly property var gitServiceBackend: gitService
                        readonly property var historyServiceBackend: historyService
                        readonly property var interactiveRebaseServiceBackend: interactiveRebaseService
                        readonly property var interactiveRebaseSessionServiceBackend: interactiveRebaseSessionService
                        readonly property var historyFoldServiceBackend: historyFoldService
                        readonly property var historySplitServiceBackend: historySplitService
                        readonly property var historySplitPatchServiceBackend: historySplitPatchService
                        readonly property var historySplitLineServiceBackend: historySplitLineService
                        readonly property var historyAbsorbServiceBackend: historyAbsorbService
                        readonly property var editingBackends: [
                            interactiveRebaseServiceBackend, historyFoldServiceBackend,
                            historySplitServiceBackend, historySplitPatchServiceBackend,
                            historySplitLineServiceBackend, historyAbsorbServiceBackend
                        ]
                        readonly property bool servicesIdle:
                            !historyServiceBackend.refreshing && !historyServiceBackend.detailBusy
                            && !historyServiceBackend.diffBusy && !historyServiceBackend.actionBusy
                            && !historyServiceBackend.queryBusy && !historyServiceBackend.reflogBusy
                            && !interactiveRebaseSessionServiceBackend.busy
                            && !interactiveRebaseSessionServiceBackend.refreshing
                            && !interactiveRebaseSessionServiceBackend.active
                            && editingBackends.every(service => service
                                && !service.previewBusy && !service.executionBusy)
                        property bool requested:
                            root.activePage === "git" && root.gitView === "history"
                            && (!(root.gitHistoryRetirementCandidate || progressive) || (root.menuOpen && root.openContentReady))
                        readonly property bool retirementPending:
                            root.gitHistoryRetirementCandidate && !root.menuOpen
                            && active && status === Loader.Ready && servicesIdle && !root.activeTextEditor
                        function ensureLoaded() {
                            asynchronous = false;
                            return startConstruction();
                        }
                        function requestConstruction() {
                            if (!requested || active)
                                return;
                            asynchronous = progressive;
                            startConstruction();
                        }
                        function startConstruction() {
                            if (!active) {
                                if (root.gitLifecycleTraceEnabled === true)
                                    root.traceGitLifecycle("history", "construct-enter", "");
                                active = true;
                                if (root.gitLifecycleTraceEnabled === true)
                                    root.traceGitLifecycle("history", "construct-return", "item=" + !!item);
                            }
                            return item;
                        }
                        onRequestedChanged: requestConstruction()
                        Component.onCompleted: requestConstruction()
                        onLoaded: {
                            if (root.gitLifecycleTraceEnabled === true)
                                root.traceGitLifecycle("history", "loader-loaded", "");
                            if (!root.gitHistoryRetirementCandidate || !retainedState)
                                return;
                            item.restoreRetirementState(retainedState);
                            retainedState = null;
                            if (root.gitLifecycleTraceEnabled === true)
                                root.traceGitLifecycle("history", "restore-return", "");
                        }
                        Timer {
                            interval: 0
                            repeat: false
                            running: gitHistoryViewLoader.retirementPending
                            onTriggered: {
                                const loader = gitHistoryViewLoader;
                                if (!loader.retirementPending || !loader.item)
                                    return;
                                const state = loader.item.captureRetirementState();
                                if (!state)
                                    return;
                                loader.retainedState = state;
                                if (root.gitLifecycleTraceEnabled === true)
                                    root.traceGitLifecycle("history", "retire-enter", "");
                                loader.active = false;
                                if (root.gitLifecycleTraceEnabled === true)
                                    root.traceGitLifecycle("history", "retire-return", "item=" + !!loader.item);
                            }
                        }
                        sourceComponent: GitHistoryView {
    
    
    
                            visible: root.gitView === "history"
                                && (!(root.gitHistoryRetirementCandidate || gitHistoryViewLoader.progressive) || (root.menuOpen && root.openContentReady))
                            initialRefreshExternallyOwned: gitHistoryViewLoader.contextualRefreshOwned
                            retirementReconstruction: gitHistoryViewLoader.retainedState !== null
                                && gitHistoryViewLoader.retainedState.repositoryPath
                                    === gitHistoryViewLoader.historyServiceBackend.repositoryPath
                                && gitHistoryViewLoader.retainedState.scopeRef
                                    === gitHistoryViewLoader.historyServiceBackend.selectedRef
                                && gitHistoryViewLoader.retainedState.historyMode
                                    === gitHistoryViewLoader.historyServiceBackend.selectedMode
    
                            gitService: gitHistoryViewLoader.gitServiceBackend
                            historyService: gitHistoryViewLoader.historyServiceBackend
                            interactiveRebaseService: gitHistoryViewLoader.interactiveRebaseServiceBackend
                            interactiveRebaseSessionService: gitHistoryViewLoader.interactiveRebaseSessionServiceBackend
                            historyFoldService: gitHistoryViewLoader.historyFoldServiceBackend
                            historySplitService: gitHistoryViewLoader.historySplitServiceBackend
                            historySplitPatchService: gitHistoryViewLoader.historySplitPatchServiceBackend
                            historySplitLineService: gitHistoryViewLoader.historySplitLineServiceBackend
                            historyAbsorbService: gitHistoryViewLoader.historyAbsorbServiceBackend
                            keyboardHost: root
    
                            onChangesRequested: function(path) {
                                root.openChangesForPath(path);
                            }
    
                            onBranchesRequested: function(branch, sha) {
                                root.openBranchesForContext(
                                    branch,
                                    sha
                                );
                            }
    
                            onBlameRequested: function(path, revision) {
                                root.openBlameForPath(
                                    path,
                                    revision,
                                    0
                                );
                            }
                        }
                    }

                    Loader {
                        id: gitBlameViewLoader
                        anchors {
                            top: parent.top
                            left: parent.left
                            right: parent.right
                            bottom: gitModeButtonRow.top
                            topMargin: root.gitCanGoBack ? 34 : 0
                            bottomMargin: 8
                        }
                        z: 80
                        active: false
                        asynchronous: false
                        property var retainedState: null
                        readonly property var blameBackend: blameService
                        readonly property bool retirementPending:
                            root.gitBlameRetirementCandidate && active
                            && (!root.menuOpen || !root.blameOpen)
                            && !blameBackend.busy && !root.activeTextEditor
                        function ensureLoaded() {
                            if (!active) {
                                if (root.gitLifecycleTraceEnabled === true)
                                    root.traceGitLifecycle("blame", "construct-enter", "");
                                active = true;
                                if (root.gitLifecycleTraceEnabled === true)
                                    root.traceGitLifecycle("blame", "construct-return", "item=" + !!item);
                            }
                            return item;
                        }
                        property bool requested: root.activePage === "git" && root.gitView === "history" && root.blameOpen
                            && (!root.gitBlameRetirementCandidate || (root.menuOpen && root.openContentReady))
                        onRequestedChanged: if (requested) ensureLoaded()
                        Component.onCompleted: if (requested) ensureLoaded()
                        onLoaded: {
                            if (root.gitLifecycleTraceEnabled === true)
                                root.traceGitLifecycle("blame", "loader-loaded", "");
                            if (!root.gitBlameRetirementCandidate || !retainedState)
                                return;
                            item.restoreRetirementState(retainedState);
                            retainedState = null;
                            if (root.gitLifecycleTraceEnabled === true)
                                root.traceGitLifecycle("blame", "restore-return", "");
                        }
                        Timer {
                            interval: 0
                            repeat: false
                            running: gitBlameViewLoader.retirementPending
                            onTriggered: {
                                const loader = gitBlameViewLoader;
                                if (!loader.retirementPending || !loader.item)
                                    return;
                                const state = loader.item.captureRetirementState();
                                if (!state)
                                    return;
                                loader.retainedState = state;
                                if (root.gitLifecycleTraceEnabled === true)
                                    root.traceGitLifecycle("blame", "retire-enter", "");
                                loader.active = false;
                                if (root.gitLifecycleTraceEnabled === true)
                                    root.traceGitLifecycle("blame", "retire-return", "item=" + !!loader.item);
                            }
                        }
                        sourceComponent: GitBlameView {
    
    
    
                            visible:
                                root.gitView === "history"
                                && root.blameOpen
                                && (!root.gitBlameRetirementCandidate || (root.menuOpen && root.openContentReady))
    
                            blameService: gitBlameViewLoader.blameBackend
    
                            onCloseRequested:
                                root.closeBlame()
                        }
                    }

                    Loader {
                        id: gitChangesViewLoader
                        anchors {
                            top: parent.top
                            left: parent.left
                            right: parent.right
                            bottom: gitModeButtonRow.top
                            topMargin: root.gitCanGoBack ? 34 : 0
                            bottomMargin: 8
                        }
                        active: false
                        asynchronous: false
                        readonly property bool progressive: root.gitChangesProgressiveCandidate === true
                        property var retainedState: null
                        readonly property var changesBackend: changesService
                        readonly property var gitBackend: gitService
                        readonly property var transferBackend: changeTransferService
                        readonly property var workspaceBackend: branchWorkspaceService
                        readonly property var conflictBackend: conflictEditorService
                        readonly property bool servicesIdle:
                            !changesBackend.refreshing && !changesBackend.actionBusy
                            && !changesBackend.previewBusy && !changesBackend.hunkBusy
                            && !transferBackend.previewBusy && !transferBackend.transferBusy
                            && !workspaceBackend.refreshing && !workspaceBackend.actionBusy
                            && !conflictBackend.loading && !conflictBackend.busy
                        readonly property bool retirementPending:
                            root.gitChangesRetirementCandidate && !root.menuOpen
                            && active && status === Loader.Ready && servicesIdle && !root.activeTextEditor
                        function ensureLoaded() {
                            asynchronous = false;
                            return startConstruction();
                        }
                        function requestConstruction() {
                            if (!requested || active)
                                return;
                            asynchronous = progressive;
                            startConstruction();
                        }
                        function startConstruction() {
                            if (!active) {
                                if (root.gitLifecycleTraceEnabled === true)
                                    root.traceGitLifecycle("changes", "construct-enter", "");
                                active = true;
                                if (root.gitLifecycleTraceEnabled === true)
                                    root.traceGitLifecycle("changes", "construct-return", "item=" + !!item);
                            }
                            return item;
                        }
                        property bool requested: root.activePage === "git" && root.gitView === "changes"
                            && (!(root.gitChangesRetirementCandidate || progressive) || (root.menuOpen && root.openContentReady))
                        onRequestedChanged: requestConstruction()
                        Component.onCompleted: requestConstruction()
                        onLoaded: {
                            if (root.gitLifecycleTraceEnabled === true)
                                root.traceGitLifecycle("changes", "loader-loaded", "");
                            if (!root.gitChangesRetirementCandidate || !retainedState)
                                return;
                            item.restoreRetirementState(retainedState);
                            retainedState = null;
                            if (root.gitLifecycleTraceEnabled === true)
                                root.traceGitLifecycle("changes", "restore-return", "");
                        }
                        Timer {
                            interval: 0
                            repeat: false
                            running: gitChangesViewLoader.retirementPending
                            onTriggered: {
                                const loader = gitChangesViewLoader;
                                if (!loader.retirementPending || !loader.item)
                                    return;
                                const state = loader.item.captureRetirementState();
                                if (!state)
                                    return;
                                loader.retainedState = state;
                                if (root.gitLifecycleTraceEnabled === true)
                                    root.traceGitLifecycle("changes", "retire-enter", "");
                                loader.active = false;
                                if (root.gitLifecycleTraceEnabled === true)
                                    root.traceGitLifecycle("changes", "retire-return", "item=" + !!loader.item);
                            }
                        }
                        sourceComponent: GitChangesView {
    
    
    
                            visible: root.gitView === "changes"
                                && (!(root.gitChangesRetirementCandidate || gitChangesViewLoader.progressive) || (root.menuOpen && root.openContentReady))
    
                            changesService: gitChangesViewLoader.changesBackend
                            gitService: gitChangesViewLoader.gitBackend
                            transferService: gitChangesViewLoader.transferBackend
                            branchWorkspaceService: gitChangesViewLoader.workspaceBackend
                            conflictEditorService: gitChangesViewLoader.conflictBackend
                            keyboardHost: root
    
                            onHistoryRequested: function(path) {
                                root.openHistoryForPath(path);
                            }
                        }
                    }

                    Loader {
                        id: gitOperationsViewLoader
                        anchors {
                            top: parent.top
                            left: parent.left
                            right: parent.right
                            bottom: gitModeButtonRow.top
                            topMargin: root.gitCanGoBack ? 34 : 0
                            bottomMargin: 8
                        }
                        active: false
                        asynchronous: false
                        readonly property bool progressive: root.gitOperationsProgressiveCandidate === true
                        property string retainedStatus: ""
                        property bool requested:
                            root.activePage === "git" && root.gitView === "operations"
                            && (!(root.gitOperationsRetirementCandidate || progressive) || (root.menuOpen && root.openContentReady))
                        readonly property bool retirementPending:
                            root.gitOperationsRetirementCandidate && !root.menuOpen
                            && active && status === Loader.Ready && !operationRecoveryService.busy

                        function ensureLoaded() {
                            // Setting asynchronous false also completes in-flight incubation.
                            asynchronous = false;
                            return startConstruction();
                        }
                        function requestConstruction() {
                            if (!requested || active)
                                return;
                            asynchronous = progressive;
                            startConstruction();
                        }
                        function startConstruction() {
                            if (!active) {
                                if (root.gitLifecycleTraceEnabled === true)
                                    root.traceGitLifecycle("operations", "construct-enter", "");
                                active = true;
                                if (root.gitLifecycleTraceEnabled === true)
                                    root.traceGitLifecycle("operations", "construct-return", "item=" + !!item);
                            }
                            return item;
                        }
                        onRequestedChanged: requestConstruction()
                        Component.onCompleted: requestConstruction()
                        onLoaded: {
                            if (root.gitLifecycleTraceEnabled === true)
                                root.traceGitLifecycle("operations", "loader-loaded", "");
                            if (root.gitOperationsRetirementCandidate)
                                item.statusText = retainedStatus;
                            if (root.gitLifecycleTraceEnabled === true && root.gitOperationsRetirementCandidate)
                                root.traceGitLifecycle("operations", "restore-return", "");
                        }

                        // Defer destruction until close handlers have released
                        // keyboard ownership. Reopening cancels this timer.
                        // Do not destroy the surface during recovery execution.
                        Timer {
                            interval: 0
                            repeat: false
                            running: gitOperationsViewLoader.retirementPending
                            onTriggered: {
                                if (!gitOperationsViewLoader.retirementPending
                                        || !gitOperationsViewLoader.item)
                                    return;
                                gitOperationsViewLoader.retainedStatus =
                                    gitOperationsViewLoader.item.statusText;
                                if (root.gitLifecycleTraceEnabled === true)
                                    root.traceGitLifecycle("operations", "retire-enter", "");
                                gitOperationsViewLoader.active = false;
                                if (root.gitLifecycleTraceEnabled === true)
                                    root.traceGitLifecycle("operations", "retire-return", "item=" + !!gitOperationsViewLoader.item);
                            }
                        }

                        // A recovery initiated outside this page must remain
                        // observable even if the page has already retired.
                        Connections {
                            target: operationRecoveryService
                            enabled: root.gitOperationsRetirementCandidate
                                && !gitOperationsViewLoader.item
                            function onRecoveryStarted(operationId) {
                                gitOperationsViewLoader.retainedStatus = "UNDO // RUNNING";
                            }
                            function onRecoveryFinished(operationId, success, detail) {
                                gitOperationsViewLoader.retainedStatus =
                                    (success ? "UNDO // COMPLETE // " : "UNDO // REFUSED // ")
                                    + String(detail || "");
                            }
                        }

                        sourceComponent: GitOperationsView {
                            // Inactive views must not materialize journal rows.
                            visible: root.activePage === "git"
                                && root.gitView === "operations"
                                && (!(root.gitOperationsRetirementCandidate || gitOperationsViewLoader.progressive) || (root.menuOpen && root.openContentReady))
                            operationJournal: operationJournalService
                            recoveryService: operationRecoveryService
                            keyboardHost: root
                        }
                    }

                    Loader {
                        id: gitBranchesViewLoader
                        anchors {
                            top: parent.top
                            left: parent.left
                            right: parent.right
                            bottom: gitModeButtonRow.top
                            topMargin: root.gitCanGoBack ? 34 : 0
                            bottomMargin: 8
                        }
                        active: false
                        asynchronous: false
                        readonly property bool progressive: root.gitBranchesProgressiveCandidate === true
                        property var retainedState: null
                        readonly property var gitBackend: gitService
                        readonly property var workspaceBackend: branchWorkspaceService
                        readonly property var stackStoreBackend: branchStackStore
                        readonly property var plannerBackend: stackPlanner
                        readonly property var executorBackend: stackExecutor
                        readonly property var submitBackend: stackSubmitService
                        readonly property bool retirementPending:
                            root.gitBranchesRetirementCandidate && !root.menuOpen
                            && active && status === Loader.Ready && item && item.retirementReady && !root.activeTextEditor
                        function ensureLoaded() {
                            asynchronous = false;
                            return startConstruction();
                        }
                        function requestConstruction() {
                            if (!requested || active)
                                return;
                            asynchronous = progressive;
                            startConstruction();
                        }
                        function startConstruction() {
                            if (!active) {
                                if (root.gitLifecycleTraceEnabled === true)
                                    root.traceGitLifecycle("branches", "construct-enter", "");
                                active = true;
                                if (root.gitLifecycleTraceEnabled === true)
                                    root.traceGitLifecycle("branches", "construct-return", "item=" + !!item);
                            }
                            return item;
                        }
                        property bool requested: root.activePage === "git" && root.gitView === "branches"
                            && (!(root.gitBranchesRetirementCandidate || progressive) || (root.menuOpen && root.openContentReady))
                        onRequestedChanged: requestConstruction()
                        Component.onCompleted: requestConstruction()
                        onLoaded: {
                            if (root.gitLifecycleTraceEnabled === true)
                                root.traceGitLifecycle("branches", "loader-loaded", "");
                            if (!root.gitBranchesRetirementCandidate || !retainedState)
                                return;
                            item.restoreRetirementState(retainedState);
                            retainedState = null;
                            if (root.gitLifecycleTraceEnabled === true)
                                root.traceGitLifecycle("branches", "restore-return", "");
                        }
                        Timer {
                            interval: 0
                            repeat: false
                            running: gitBranchesViewLoader.retirementPending
                            onTriggered: {
                                const loader = gitBranchesViewLoader;
                                if (!loader.retirementPending || !loader.item)
                                    return;
                                const state = loader.item.captureRetirementState();
                                if (!state)
                                    return;
                                loader.retainedState = state;
                                if (root.gitLifecycleTraceEnabled === true)
                                    root.traceGitLifecycle("branches", "retire-enter", "");
                                loader.active = false;
                                if (root.gitLifecycleTraceEnabled === true)
                                    root.traceGitLifecycle("branches", "retire-return", "item=" + !!loader.item);
                            }
                        }
                        sourceComponent: GitBranchesView {
                            mapCustodyController: root.gitMapCustodyEnabled ? sharedMapCustody : null
    
    
    
                            visible: root.gitView === "branches"
                                && (!(root.gitBranchesRetirementCandidate || gitBranchesViewLoader.progressive) || (root.menuOpen && root.openContentReady))
                            mapOperatorActive: root.menuOpen && root.activePage === "git" && root.gitView === "branches"
    
                            gitService: gitBranchesViewLoader.gitBackend
                            branchWorkspaceService: gitBranchesViewLoader.workspaceBackend
                            branchStackStore: gitBranchesViewLoader.stackStoreBackend
                            stackPlanner: gitBranchesViewLoader.plannerBackend
                            stackExecutor: gitBranchesViewLoader.executorBackend
                            stackSubmitService: gitBranchesViewLoader.submitBackend
                            keyboardHost: root
    
                            onHistoryRequested: function(branch) {
                                root.openHistoryForBranch(branch);
                            }
                        }
                    }

                    Row {
                        id: gitModeButtonRow
                        objectName: "gitLocalModeRail"

                        anchors {
                            left: parent.left
                            right: parent.right
                            bottom: parent.bottom
                            leftMargin:
                                root.gitView === "control"
                                ? 46
                                : 0
                            rightMargin:
                                root.gitView === "control"
                                ? 46
                                : 0
                        }

                        height: 56
                        spacing: 8

                        Repeater {
                            model: [
                                {
                                    name: "CONTROL",
                                    key: "control",
                                    symbol: "🛠",
                                    available: true
                                },
                                {
                                    name: "BRANCHES",
                                    key: "branches",
                                    symbol: "",
                                    available: true
                                },
                                {
                                    name: "CHANGES",
                                    key: "changes",
                                    symbol: "⚖",
                                    available: true
                                },
                                {
                                    name: "HISTORY",
                                    key: "history",
                                    symbol: "࣪⋅˚🕮‧₊˚",
                                    available: true
                                },
                                {
                                    name: "REPOSITORY",
                                    key: "repository",
                                    symbol: "ﮩ٨✮ﮩ٨ـ",
                                    available: true
                                },
                                {
                                    name: "OPERATIONS",
                                    key: "operations",
                                    symbol: "🏗",
                                    available: true
                                }
                            ]

                            Rectangle {
                                id: gitModeButton
                                objectName: "gitMode_" + modelData.key

                                required property int index
                                required property var modelData

                                readonly property bool isSelected:
                                    root.gitView === modelData.key
                                readonly property bool isHovered:
                                    gitModeMouse.containsMouse
                                readonly property bool isPressed:
                                    gitModeMouse.pressed
                                readonly property bool enabledMode:
                                    Boolean(modelData.available)

                                width:
                                    (
                                        gitModeButtonRow.width
                                        - gitModeButtonRow.spacing * 5
                                    )
                                    / 6
                                height: parent.height

                                color:
                                    isPressed
                                    ? Colors.magenta
                                    : isHovered || isSelected
                                    ? Colors.yellow
                                    : Colors.black
                                border.width: 1
                                border.color:
                                    isHovered || isPressed || isSelected
                                    ? Colors.orange
                                    : Colors.cyan
                                opacity: enabledMode ? 1.0 : 0.30

                                Column {
                                    anchors.centerIn: parent
                                    spacing: 2

                                    NotoText {
                                        anchors.horizontalCenter:
                                            parent.horizontalCenter
                                        text: gitModeButton.modelData.symbol
                                        width: gitModeButton.width - 10
                                        horizontalAlignment: Text.AlignHCenter
                                        font.pixelSize: 16
                                        fontSizeMode: Text.HorizontalFit
                                        minimumPixelSize: 8
                                        color:
                                            gitModeButton.isPressed
                                            ? Colors.black
                                            : gitModeButton.isSelected
                                            ? Colors.magenta
                                            : gitModeButton.isHovered
                                            ? Colors.orange
                                            : Colors.cyan
                                    }

                                    GohuText {
                                        anchors.horizontalCenter:
                                            parent.horizontalCenter
                                        text: gitModeButton.modelData.name
                                        font.pixelSize: 8
                                        color:
                                            gitModeButton.isPressed
                                            ? Colors.black
                                            : gitModeButton.isSelected
                                            ? Colors.magenta
                                            : gitModeButton.isHovered
                                            ? Colors.orange
                                            : Colors.cyan
                                    }
                                }

                                MouseArea {
                                    id: gitModeMouse

                                    anchors.fill: parent
                                    enabled: gitModeButton.enabledMode
                                    hoverEnabled: true
                                    cursorShape:
                                        enabled
                                        ? Qt.PointingHandCursor
                                        : Qt.ArrowCursor

                                    onClicked: {
                                        if (gitModeButton.modelData.key
                                                === "control")
                                            root.showGitControl();
                                        else if (
                                            gitModeButton.modelData.key
                                            === "branches"
                                        )
                                            root.showGitBranches();
                                        else if (
                                            gitModeButton.modelData.key
                                            === "changes"
                                        )
                                            root.showGitChanges();
                                        else if (
                                            gitModeButton.modelData.key
                                            === "history"
                                        )
                                            root.showGitHistory();
                                        else if (
                                            gitModeButton.modelData.key
                                            === "repository"
                                        )
                                            root.showGitRepository();
                                        else if (
                                            gitModeButton.modelData.key
                                            === "operations"
                                        )
                                            root.showGitOperations();
                                    }
                                }
                            }
                        }
                    }

                }

                Item {
                    id: githubPage

                    anchors.fill: parent
                    visible: root.activePage === "github"

                    Column {
                        anchors.fill: parent
                        spacing: 10

                        // ===== REMOTE IDENTITY + PX TELEMETRY =========

                        Rectangle {
                            visible:
                                !(
                                    root.githubView === "projects"
                                    && root.projectsExpanded
                                )
                            width: parent.width
                            height: visible ? 100 : 0

                            color: Colors.dark
                            border.width: 1
                            border.color: Colors.cyan

                            RectangularShadow {
                                anchors.fill: parent
                                spread: 4
                                z: -1
                                opacity: 0.25
                                color: Colors.cyan
                            }

                            Column {
                                anchors {
                                    fill: parent
                                    margins: 9
                                }

                                spacing: 4

                                Row {
                                    width: parent.width
                                    height: 18

                                    SectionLabel {
                                        width: parent.width - 120
                                        text: "REMOTE // GITHUB"
                                    }

                                    GohuText {
                                        width: 120
                                        text:
                                            githubService.refreshing
                                            ? "READING"
                                            : githubService.available
                                            ? "LIVE // PX"
                                            : "OFFLINE"
                                        horizontalAlignment: Text.AlignRight
                                        font.pixelSize: 9
                                        color:
                                            githubService.available
                                            ? Colors.orange
                                            : Colors.red
                                    }
                                }

                                Row {
                                    width: parent.width
                                    height: 15
                                    spacing: 10

                                    OrangeLabel {
                                        width: 92
                                        text: "REPOSITORY"
                                    }

                                    CyanValue {
                                        width: parent.width - 102
                                        text: githubService.repoSlug || "NOT CONNECTED"
                                    }
                                }

                                Row {
                                    width: parent.width
                                    height: 15
                                    spacing: 10

                                    MetaLabel {
                                        width: 92
                                        text: "BRIDGE"
                                    }

                                    ScrollingStatusValue {
                                        width: parent.width - 102
                                        height: parent.height
                                        value:
                                            githubService.lastError
                                            ? "ERROR // " + githubService.lastError
                                            : githubService.available
                                            ? "PX CONTROL READY"
                                            : "WAITING"
                                        valueColor:
                                            githubService.lastError
                                            ? Colors.red
                                            : Colors.white
                                        valuePixelSize: 9
                                    }
                                }

                                Row {
                                    width: parent.width
                                    height: 18
                                    spacing: 10

                                    BlueLabel {
                                        width: 92
                                        text: "PX / STATE"
                                    }

                                    ScrollingStatusValue {
                                        width: parent.width - 102
                                        height: parent.height
                                        value: root.githubStateText()
                                        valueColor: root.githubStateColor()
                                        valuePixelSize: 9
                                    }
                                }
                            }
                        }

                        // ===== ACTIVE GITHUB CAMERA ====================

                        Item {
                            id: githubCameraBody

                            width: parent.width
                            height:
                                root.githubView === "projects"
                                && root.projectsExpanded
                                ? parent.height - 68
                                : parent.height - 178
                            z:
                                root.githubView === "projects"
                                && root.projectsExpanded
                                ? 850
                                : root.workflowMenuOpen
                                ? 700
                                : 0

                            Loader {
                                id: githubControlCamera
                                objectName: "gitGithubFactoryLoader"
                                anchors.fill: parent
                                active: !root.githubFactoryProgressive
                                asynchronous: root.githubFactoryProgressive
                                readonly property bool requested: root.menuOpen
                                    && root.activePage === "github" && root.githubView === "control"
                                onRequestedChanged: if (requested && !active) active = true
                                Component.onCompleted: if (requested && !active) active = true
                                visible: root.githubView === "control" && status === Loader.Ready
                                // Retain the instantiated factory's unsaved inputs.
                                sourceComponent: Item {
                                readonly property alias ignitionControl: ignitionDial

                                Column {
                                    anchors.fill: parent
                                    spacing: 10

                                    Rectangle {
                                                                width: parent.width
                                                                height: 242

                                                                color: Colors.dark
                                                                border.width: 1
                                                                border.color: Colors.orange

                                                                RectangularShadow {
                                                                    anchors.fill: parent
                                                                    spread: 4
                                                                    z: -1
                                                                    opacity: 0.22
                                                                    color: Colors.orange
                                                                }

                                                                SectionLabel {
                                                                    anchors {
                                                                        left: parent.left
                                                                        top: parent.top
                                                                        leftMargin: 10
                                                                        topMargin: 8
                                                                    }

                                                                    text: "WORKFLOW FACTORY // MIXER"
                                                                }

                                                                // Explicit visual test: never sends a Git/GitHub command.
                                                                GohuText {
                                                                    id: dialVariantsPreviewToggle
                                                                    anchors {
                                                                        right: parent.right
                                                                        top: parent.top
                                                                        rightMargin: 10
                                                                        topMargin: 9
                                                                    }

                                                                    text: root.dialVariantsPreviewOpen
                                                                        ? "VARIANTS // CLOSE" : "VARIANTS // VIEW"
                                                                    font.pixelSize: 9
                                                                    color: root.dialVariantsPreviewOpen
                                                                        ? Colors.orange : Colors.cyan

                                                                    MouseArea {
                                                                        anchors.fill: parent
                                                                        cursorShape: Qt.PointingHandCursor
                                                                        onClicked: {
                                                                            if (!root.dialVariantsPreviewOpen && root.dialFxDemoRunning)
                                                                                root.stopDialFxDemo();
                                                                            root.dialVariantsPreviewOpen =
                                                                                !root.dialVariantsPreviewOpen;
                                                                        }
                                                                    }
                                                                }

                                                                // Visible in the actual GitHub Workflow Factory,
                                                                // using its real IGNITION dial as a safe FX preview.
                                                                Rectangle {
                                                                    id: dialFxDemoButton
                                                                    anchors {
                                                                        horizontalCenter: parent.horizontalCenter
                                                                        top: parent.top
                                                                        topMargin: 4
                                                                    }
                                                                    width: 156
                                                                    height: 22
                                                                    radius: 3
                                                                    color: dialFxDemoMouse.containsMouse
                                                                           ? Colors.dark : Colors.black
                                                                    border.width: 1
                                                                    border.color: root.dialFxDemoRunning
                                                                                  ? Colors.orange : Colors.cyan

                                                                    GohuText {
                                                                        anchors.centerIn: parent
                                                                        text: root.dialFxDemoLabel
                                                                        font.pixelSize: 9
                                                                        color: root.dialFxDemoRunning
                                                                               ? Colors.orange : Colors.cyan
                                                                    }

                                                                    MouseArea {
                                                                        id: dialFxDemoMouse
                                                                        anchors.fill: parent
                                                                        hoverEnabled: true
                                                                        cursorShape: Qt.PointingHandCursor
                                                                        onClicked: {
                                                                            if (root.dialVariantsPreviewOpen)
                                                                                root.dialVariantsPreviewOpen = false;
                                                                            if (root.dialFxDemoRunning)
                                                                                root.stopDialFxDemo();
                                                                            else
                                                                                root.startDialFxDemo();
                                                                        }
                                                                    }
                                                                }

                                                                Row {
                                                                    id: factoryBody

                                                                    anchors {
                                                                        left: parent.left
                                                                        right: parent.right
                                                                        top: parent.top
                                                                        leftMargin: 10
                                                                        rightMargin: 10
                                                                        topMargin: 31
                                                                    }

                                                                    height: 160
                                                                    spacing: 10

                                                                    // Keep existing live factory dials untouched.
                                                                    // The isolated numerical/zoned fixture is mounted
                                                                    // only while the operator opens VARIANTS // VIEW.
                                                                    Item {
                                                                        id: dialBayArea
                                                                        width: 444
                                                                        height: parent.height

                                                                        Row {
                                                                            id: dialBayRow
                                                                            width: parent.width
                                                                            height: parent.height
                                                                            spacing: 8
                                                                            visible: !root.dialVariantsPreviewOpen

                                                                        Rectangle {
                                                                            width: (dialBayRow.width - 16) / 3
                                                                            height: parent.height

                                                                            color: Colors.black
                                                                            border.width: 1
                                                                            border.color: Colors.cyan

                                                                            SelectorDial {
                                                                                id: ignitionDial

                                                                                anchors {
                                                                                    fill: parent
                                                                                    margins: 3
                                                                                }

                                                                                keyboardSelected:
                                                                                    root.gitKeyboardControl === ignitionDial
                                                                                keyboardHost: root
                                                                                Component.onCompleted:
                                                                                    root.registerGitKeyboardControl(ignitionDial)
                                                                                Component.onDestruction:
                                                                                    root.unregisterGitKeyboardControl(ignitionDial)

                                                                                labelText: "IGNITION"
                                                                                options: ["manual", "push", "manual+push"]
                                                                                displayOptions: ["MAN", "PUSH", "M+P"]
                                                                                currentIndex: root.factoryTrigger === "push"
                                                                                              ? 1
                                                                                              : root.factoryTrigger === "manual+push"
                                                                                              ? 2
                                                                                              : 0
                                                                                readoutText: root.factoryTrigger.toUpperCase()

                                                                                onSelectionRequested: function(index, value) {
                                                                                    const next = String(value);

                                                                                    if (root.factoryTrigger === next)
                                                                                        return;

                                                                                    root.factoryTrigger = next;
                                                                                    githubService.clearFactoryResult();
                                                                                }
                                                                            }
                                                                        }

                                                                        Rectangle {
                                                                            width: (dialBayRow.width - 16) / 3
                                                                            height: parent.height

                                                                            color: Colors.black
                                                                            border.width: 1
                                                                            border.color: Colors.cyan

                                                                            SelectorDial {
                                                                                id: operationDial

                                                                                anchors {
                                                                                    fill: parent
                                                                                    margins: 3
                                                                                }

                                                                                keyboardSelected:
                                                                                    root.gitKeyboardControl === operationDial
                                                                                keyboardHost: root
                                                                                Component.onCompleted:
                                                                                    root.registerGitKeyboardControl(operationDial)
                                                                                Component.onDestruction:
                                                                                    root.unregisterGitKeyboardControl(operationDial)

                                                                                labelText: "OPERATION"
                                                                                options: ["smoke", "shell-check", "script-test"]
                                                                                displayOptions: ["SMOKE", "SHELL", "SCRIPT"]
                                                                                currentIndex: root.factoryTemplate === "shell-check"
                                                                                              ? 1
                                                                                              : root.factoryTemplate === "script-test"
                                                                                                ? 2
                                                                                                : 0
                                                                                readoutText: root.factoryTemplate.toUpperCase()

                                                                                onSelectionRequested: function(index, value) {
                                                                                    const next = String(value);

                                                                                    if (root.factoryTemplate === next)
                                                                                        return;

                                                                                    root.factoryTemplate = next;
                                                                                    githubService.clearFactoryResult();
                                                                                }
                                                                            }
                                                                        }

                                                                        Rectangle {
                                                                            width: (dialBayRow.width - 16) / 3
                                                                            height: parent.height

                                                                            color: Colors.black
                                                                            border.width: 1
                                                                            border.color: Colors.cyan

                                                                            SelectorDial {
                                                                                id: targetDial

                                                                                anchors {
                                                                                    fill: parent
                                                                                    margins: 3
                                                                                }

                                                                                keyboardSelected:
                                                                                    root.gitKeyboardControl === targetDial
                                                                                keyboardHost: root
                                                                                Component.onCompleted:
                                                                                    root.registerGitKeyboardControl(targetDial)
                                                                                Component.onDestruction:
                                                                                    root.unregisterGitKeyboardControl(targetDial)

                                                                                labelText: "TARGET"
                                                                                options: ["current-repo"]
                                                                                displayOptions: ["REPO"]
                                                                                currentIndex: 0
                                                                                interactive: false
                                                                                readoutText: "CURRENT REPO"
                                                                            }
                                                                        }
                                                                        }

                                                                        Loader {
                                                                            id: dialVariantsPreviewLoader
                                                                            anchors.centerIn: parent
                                                                            width: 288
                                                                            height: 160
                                                                            active: root.dialVariantsPreviewOpen
                                                                            visible: root.dialVariantsPreviewOpen
                                                                            source: "../tests/fixtures/SelectorDialVariants.qml"
                                                                        }
                                                                    }

                                                                    Rectangle {
                                                                        width: factoryBody.width - dialBayRow.width - 10
                                                                        height: parent.height

                                                                        color: Colors.black
                                                                        border.width: 1
                                                                        border.color: Colors.magenta

                                                                        Column {
                                                                            anchors {
                                                                                fill: parent
                                                                                margins: 8
                                                                            }

                                                                            spacing: 5

                                                                            Row {
                                                                                width: parent.width

                                                                                GohuText {
                                                                                    width: parent.width - 76
                                                                                    text: "CODE // UNDER THE HOOD"
                                                                                    font.pixelSize: 10
                                                                                    color: Colors.magenta
                                                                                }

                                                                                GohuText {
                                                                                    width: 76
                                                                                    text: githubService.factoryValidationStatus
                                                                                    horizontalAlignment: Text.AlignRight
                                                                                    font.pixelSize: 7
                                                                                    color: githubService.factoryValidationStatus === "PASS"
                                                                                           ? Colors.orange
                                                                                           : githubService.factoryValidationStatus === "FAIL"
                                                                                             || githubService.factoryValidationStatus === "ERROR"
                                                                                           ? Colors.red
                                                                                           : Colors.white
                                                                                }
                                                                            }

                                                                            Rectangle {
                                                                                width: parent.width
                                                                                height: 123
                                                                                color: Colors.dark
                                                                                border.width: 1
                                                                                border.color: Colors.blue
                                                                                clip: true

                                                                                GohuText {
                                                                                    anchors {
                                                                                        fill: parent
                                                                                        margins: 7
                                                                                    }

                                                                                    text: githubService.factoryYaml
                                                                                          ? githubService.factoryYaml
                                                                                          : "PREVIEW WILL RENDER THE REAL GITHUB WORKFLOW YAML HERE.\n\nTHE DIALS CHANGE THE CODE; THEY DO NOT HIDE IT."
                                                                                    textFormat: Text.PlainText
                                                                                    wrapMode: Text.WrapAnywhere
                                                                                    font.pixelSize: 8
                                                                                    color: githubService.factoryYaml ? Colors.white : Colors.cyan
                                                                                }
                                                                            }
                                                                        }
                                                                    }
                                                                }

                                                                Row {
                                                                    anchors {
                                                                        left: parent.left
                                                                        right: parent.right
                                                                        bottom: parent.bottom
                                                                        leftMargin: 10
                                                                        rightMargin: 10
                                                                        bottomMargin: 9
                                                                    }

                                                                    height: 38
                                                                    spacing: 8

                                                                    Rectangle {
                                                                        width: root.factoryTemplate === "script-test"
                                                                               ? (parent.width - 356) / 2
                                                                               : parent.width - 348
                                                                        height: 34
                                                                        color: Colors.black
                                                                        border.width: 1
                                                                        border.color: factoryNameInput.activeFocus ? Colors.magenta : Colors.orange

                                                                        GohuText {
                                                                            anchors {
                                                                                left: parent.left
                                                                                verticalCenter: parent.verticalCenter
                                                                                leftMargin: 8
                                                                            }

                                                                            visible: factoryNameInput.text.length === 0 && !factoryNameInput.activeFocus
                                                                            text: "WORKFLOW NAME"
                                                                            font.pixelSize: 9
                                                                            color: Colors.white
                                                                            opacity: 0.45
                                                                        }

                                                                        TextInput {
                                                                            id: factoryNameInput

                                                                            anchors {
                                                                                fill: parent
                                                                                margins: 6
                                                                            }

                                                                            activeFocusOnPress: true
                                                                            selectByMouse: true
                                                                            verticalAlignment: TextInput.AlignVCenter
                                                                            clip: true
                                                                            font.family: "GohuFont 11 Nerd Font Mono"
                                                                            font.pixelSize: 10
                                                                            color: Colors.white
                                                                            selectionColor: Colors.magenta
                                                                            selectedTextColor: Colors.black

                                                                            onTextChanged: githubService.clearFactoryResult()

                                                                            onAccepted: {
                                                                                focus = false;
                                                                                root.activeTextEditor = null;
                                                                                root.restoreGitKeyboardFocus(false);
                                                                            }

                                                                            Keys.onEscapePressed: function(event) {
                                                                                focus = false;
                                                                                root.activeTextEditor = null;
                                                                                root.restoreGitKeyboardFocus(false);
                                                                                event.accepted = true;
                                                                            }

                                                                            onActiveFocusChanged: {
                                                                                if (activeFocus)
                                                                                    root.activeTextEditor = factoryNameInput;
                                                                                else if (root.activeTextEditor === factoryNameInput)
                                                                                    root.activeTextEditor = null;
                                                                            }
                                                                        }
                                                                    }

                                                                    Rectangle {
                                                                        visible: root.factoryTemplate === "script-test"
                                                                        width: (parent.width - 356) / 2
                                                                        height: 34
                                                                        color: Colors.black
                                                                        border.width: 1
                                                                        border.color: factoryScriptInput.activeFocus ? Colors.magenta : Colors.cyan

                                                                        GohuText {
                                                                            anchors {
                                                                                left: parent.left
                                                                                verticalCenter: parent.verticalCenter
                                                                                leftMargin: 8
                                                                            }

                                                                            visible: factoryScriptInput.text.length === 0
                                                                                     && !factoryScriptInput.activeFocus
                                                                            text: "SCRIPT PATH // tests/test-*.sh"
                                                                            font.pixelSize: 9
                                                                            color: Colors.white
                                                                            opacity: 0.45
                                                                        }

                                                                        TextInput {
                                                                            id: factoryScriptInput

                                                                            anchors {
                                                                                fill: parent
                                                                                margins: 6
                                                                            }

                                                                            activeFocusOnPress: true
                                                                            selectByMouse: true
                                                                            verticalAlignment: TextInput.AlignVCenter
                                                                            clip: true
                                                                            font.family: "GohuFont 11 Nerd Font Mono"
                                                                            font.pixelSize: 10
                                                                            color: Colors.white
                                                                            selectionColor: Colors.magenta
                                                                            selectedTextColor: Colors.black

                                                                            onTextChanged: githubService.clearFactoryResult()

                                                                            onAccepted: {
                                                                                focus = false;
                                                                                root.activeTextEditor = null;
                                                                                root.restoreGitKeyboardFocus(false);
                                                                            }

                                                                            Keys.onEscapePressed: function(event) {
                                                                                focus = false;
                                                                                root.activeTextEditor = null;
                                                                                root.restoreGitKeyboardFocus(false);
                                                                                event.accepted = true;
                                                                            }

                                                                            onActiveFocusChanged: {
                                                                                if (activeFocus)
                                                                                    root.activeTextEditor = factoryScriptInput;
                                                                                else if (root.activeTextEditor === factoryScriptInput)
                                                                                    root.activeTextEditor = null;
                                                                            }
                                                                        }
                                                                    }

                                                                    GitActionButton {
                                                                        width: 148
                                                                        height: 34
                                                                        label: githubService.factoryBusy && githubService.factoryMode === "preview"
                                                                               ? "PREVIEWING"
                                                                               : "PREVIEW CODE"
                                                                        enabledAction: githubService.available
                                                                                       && !githubService.factoryBusy
                                                                                       && factoryNameInput.text.trim().length > 0
                                                                                       && (
                                                                                           root.factoryTemplate !== "script-test"
                                                                                           || factoryScriptInput.text.trim().length > 0
                                                                                       )
                                                                        onTriggered: githubService.previewWorkflow(
                                                                            root.factoryTemplate,
                                                                            factoryNameInput.text.trim(),
                                                                            root.factoryTrigger,
                                                                            root.factoryTemplate === "script-test"
                                                                            ? factoryScriptInput.text.trim()
                                                                            : ""
                                                                        )
                                                                    }

                                                                    GitActionButton {
                                                                        id: saveWorkflowButton

                                                                        width: 184
                                                                        height: 38
                                                                        primaryBlue: true
                                                                        loadingEnergyVariant: "omnitrix"
                                                                        loading:
                                                                            githubService.factoryBusy
                                                                            && githubService.factoryMode === "install"
                                                                        loadingSucceeded:
                                                                            githubService.factoryValidationStatus === "PASS"
                                                                            && (
                                                                                !!githubService.factoryInstallCommit
                                                                                || !!githubService.factoryPullRequest
                                                                            )
                                                                        label:
                                                                            saveWorkflowButton.loadingComplete
                                                                            ? "COMPLETE"
                                                                            : githubService.factoryBusy
                                                                              && githubService.factoryMode === "install"
                                                                            ? "SAVING // INSTALLING"
                                                                            : "SAVE WORKFLOW"
                                                                        enabledAction: githubService.available
                                                                                       && !githubService.factoryBusy
                                                                                       && githubService.factoryMode === "preview"
                                                                                       && githubService.factoryValidationStatus === "PASS"
                                                                                       && githubService.factoryLastTemplate === root.factoryTemplate
                                                                                       && githubService.factoryLastTrigger === root.factoryTrigger
                                                                                       && githubService.factoryLastSlug === factoryNameInput.text.trim()
                                                                                       && githubService.factoryLastScriptPath === (
                                                                                           root.factoryTemplate === "script-test"
                                                                                           ? factoryScriptInput.text.trim()
                                                                                           : ""
                                                                                       )
                                                                        onTriggered: githubService.installWorkflow(
                                                                            root.factoryTemplate,
                                                                            factoryNameInput.text.trim(),
                                                                            root.factoryTrigger,
                                                                            root.factoryTemplate === "script-test"
                                                                            ? factoryScriptInput.text.trim()
                                                                            : ""
                                                                        )
                                                                    }
                                                                }
                                                            }

                                    Rectangle {
                                                                id: workflowLibrary

                                                                width: parent.width
                                                                height: 92
                                                                z: root.workflowMenuOpen ? 300 : 0

                                                                color: Colors.dark
                                                                border.width: 1
                                                                border.color: Colors.cyan

                                                                RectangularShadow {
                                                                    anchors.fill: parent
                                                                    spread: 3
                                                                    z: -1
                                                                    opacity: 0.20
                                                                    color: Colors.cyan
                                                                }

                                                                Column {
                                                                    anchors {
                                                                        fill: parent
                                                                        margins: 9
                                                                    }

                                                                    spacing: 6

                                                                    Row {
                                                                        width: parent.width

                                                                        SectionLabel {
                                                                            width: parent.width - 90
                                                                            text: "WORKFLOW LIBRARY // SAVED MACHINES"
                                                                        }

                                                                        GohuText {
                                                                            width: 90
                                                                            text: String(githubService.workflowCount) + " INSTALLED"
                                                                            horizontalAlignment: Text.AlignRight
                                                                            font.pixelSize: 8
                                                                            color: Colors.orange
                                                                        }
                                                                    }

                                                                    Row {
                                                                        width: parent.width
                                                                        height: 32
                                                                        spacing: 8

                                                                        GitActionButton {
                                                                            width: parent.width - 258
                                                                            height: 30
                                                                            orangeTextOnly: true
                                                                            enabledAction: githubService.available
                                                                                           && githubService.workflowCount > 0
                                                                                           && !githubService.refreshing
                                                                                           && !githubService.actionBusy
                                                                            label: root.selectedWorkflow
                                                                                   ? String(root.selectedWorkflowIndex + 1)
                                                                                     + "/" + String(githubService.workflowCount)
                                                                                     + " // "
                                                                                     + String(root.selectedWorkflow.name || root.selectedWorkflow.path || "UNKNOWN")
                                                                                   : "0 // NO WORKFLOWS"
                                                                            onTriggered: root.cycleWorkflow()
                                                                        }

                                                                        GitActionButton {
                                                                            width: 34
                                                                            height: 30
                                                                            orangeAccent: true
                                                                            label: root.workflowMenuOpen ? "▲" : "▼"
                                                                            enabledAction: githubService.available
                                                                                           && githubService.workflowCount > 0
                                                                                           && !githubService.refreshing
                                                                                           && !githubService.actionBusy
                                                                            selectedAction: root.workflowMenuOpen
                                                                            onTriggered: root.workflowMenuOpen = !root.workflowMenuOpen
                                                                        }

                                                                        GitActionButton {
                                                                            width: 100
                                                                            height: 30
                                                                            repeatArtwork: true; label: "REFRESH"
                                                                            repeatLifecycle: githubService.refreshScope === githubService.repoSlug ? githubService.refreshLifecycle : ({phase:"idle",progress:-1})
                                                                            enabledAction: githubService.refreshAvailable
                                                                                           && !githubService.actionBusy
                                                                                           && !githubService.factoryBusy
                                                                            onTriggered: githubService.refresh()
                                                                        }

                                                                        GitActionButton {
                                                                            width: 100
                                                                            height: 30
                                                                            label: githubService.actionBusy && githubService.actionKind === "run"
                                                                                   ? "RUNNING"
                                                                                   : "RUN"
                                                                            enabledAction: root.selectedWorkflow
                                                                                           && !githubService.refreshing
                                                                                           && !githubService.actionBusy
                                                                                           && !githubService.factoryBusy
                                                                            onTriggered: githubService.runWorkflow(
                                                                                String(root.selectedWorkflow.path || root.selectedWorkflow.name || "")
                                                                            )
                                                                        }
                                                                    }
                                                                }
                                                            }

                                    Rectangle {
                                                                width: parent.width
                                                                height: 92

                                                                color: Colors.dark
                                                                border.width: 1
                                                                border.color: Colors.blue

                                                                RectangularShadow {
                                                                    anchors.fill: parent
                                                                    spread: 3
                                                                    z: -1
                                                                    opacity: 0.20
                                                                    color: Colors.blue
                                                                }

                                                                Column {
                                                                    anchors {
                                                                        fill: parent
                                                                        margins: 9
                                                                    }

                                                                    spacing: 6

                                                                    Row {
                                                                        width: parent.width

                                                                        SectionLabel {
                                                                            width: parent.width - 90
                                                                            text: "RUNS // RESULT STATE"
                                                                        }

                                                                        GohuText {
                                                                            width: 90
                                                                            text: String(githubService.runCount) + " RECENT"
                                                                            horizontalAlignment: Text.AlignRight
                                                                            font.pixelSize: 8
                                                                            color: Colors.orange
                                                                        }
                                                                    }

                                                                    Row {
                                                                        width: parent.width
                                                                        height: 32
                                                                        spacing: 8

                                                                        GitActionButton {
                                                                            width: parent.width - 304
                                                                            height: 30
                                                                            orangeTextOnly: true
                                                                            enabledAction: githubService.available
                                                                                           && githubService.runCount > 0
                                                                                           && !githubService.refreshing
                                                                                           && !githubService.actionBusy
                                                                            label: root.selectedRun
                                                                                   ? String(root.selectedRunIndex + 1)
                                                                                     + "/" + String(githubService.runCount)
                                                                                     + " // #"
                                                                                     + String(root.selectedRun.databaseId || "?")
                                                                                     + " // "
                                                                                     + String(root.selectedRun.status || "UNKNOWN").toUpperCase()
                                                                                     + " // "
                                                                                     + String(root.selectedRun.conclusion || "")
                                                                                   : "0 // NO RUNS"
                                                                            onTriggered: root.cycleRun()
                                                                        }

                                                                        GitActionButton {
                                                                            width: 76
                                                                            height: 30
                                                                            label: root.runInspectorOpen ? "HIDE" : "DETAILS"
                                                                            orangeAccent: true
                                                                            enabledAction: !!root.selectedRun
                                                                                           && !githubService.refreshing
                                                                            selectedAction: root.runInspectorOpen
                                                                            onTriggered: root.toggleRunInspector()
                                                                        }

                                                                        GitActionButton {
                                                                            width: 102
                                                                            height: 30
                                                                            label: githubService.actionBusy && githubService.actionKind === "rerun"
                                                                                   ? "RERUNNING"
                                                                                   : "RERUN"
                                                                            enabledAction: root.selectedRun
                                                                                           && root.selectedRunStatus === "completed"
                                                                                           && !githubService.refreshing
                                                                                           && !githubService.actionBusy
                                                                                           && !githubService.factoryBusy
                                                                            onTriggered: githubService.rerunRun(root.selectedRun.databaseId)
                                                                        }

                                                                        GitActionButton {
                                                                            width: 102
                                                                            height: 30
                                                                            redAccent: true
                                                                            label: githubService.actionBusy && githubService.actionKind === "cancel"
                                                                                   ? "CANCELLING"
                                                                                   : "CANCEL"
                                                                            enabledAction: root.selectedRun
                                                                                           && root.selectedRunStatus !== "completed"
                                                                                           && !githubService.refreshing
                                                                                           && !githubService.actionBusy
                                                                                           && !githubService.factoryBusy
                                                                            onTriggered: githubService.cancelRun(root.selectedRun.databaseId)
                                                                        }
                                                                    }
                                                                }
                                                            }
                                }

                                Rectangle {
                                                            id: workflowDropdown

                                                            visible: root.workflowMenuOpen
                                                                     && githubService.workflowCount > 0
                                                            z: 1200

                                                            x: 9
                                                            y: 316
                                                            width: parent.width - 18

                                                            height: Math.min(githubService.workflowCount, 5) * 30 + 8
                                                            color: Colors.black
                                                            border.width: 1
                                                            border.color: Colors.orange
                                                            clip: true

                                                            RectangularShadow {
                                                                anchors.fill: parent
                                                                spread: 4
                                                                z: -1
                                                                opacity: 0.28
                                                                color: Colors.orange
                                                            }

                                                            Flickable {
                                                                id: syntagmaPane3
                                                                anchors {
                                                                    fill: parent
                                                                    margins: 4
                                                                }

                                                                clip: true
                                                                contentWidth: width
                                                                contentHeight: workflowMenuColumn.height
                                                                boundsBehavior: Flickable.StopAtBounds

                                                                Column {
                                                                    id: workflowMenuColumn
                                                                    width: parent.width
                                                                    spacing: 0

                                                                    Repeater {
                                                                        model: githubService.workflows

                                                                        Rectangle {
                                                                            required property int index
                                                                            required property var modelData

                                                                            width: workflowMenuColumn.width
                                                                            height: 30

                                                                            readonly property bool selected:
                                                                                index === root.selectedWorkflowIndex

                                                                            color:
                                                                                selected
                                                                                ? Colors.yellow
                                                                                : workflowChoiceMouse.containsMouse
                                                                                ? Colors.dark
                                                                                : Colors.black

                                                                            border.width: 0

                                                                            GohuText {
                                                                                anchors {
                                                                                    left: parent.left
                                                                                    right: parent.right
                                                                                    verticalCenter: parent.verticalCenter
                                                                                    leftMargin: 8
                                                                                    rightMargin: 8
                                                                                }

                                                                                text:
                                                                                    String(index + 1)
                                                                                    + " // "
                                                                                    + String(
                                                                                        modelData.name
                                                                                        || modelData.path
                                                                                        || "UNKNOWN"
                                                                                    )
                                                                                font.pixelSize: 9
                                                                                color:
                                                                                    parent.selected
                                                                                    ? Colors.magenta
                                                                                    : Colors.orange
                                                                                elide: Text.ElideRight
                                                                            }

                                                                            Rectangle {
                                                                                anchors {
                                                                                    left: parent.left
                                                                                    right: parent.right
                                                                                    bottom: parent.bottom
                                                                                }
                                                                                height: 1
                                                                                color: Colors.orange
                                                                                opacity: 0.24
                                                                            }

                                                                            MouseArea {
                                                                                id: workflowChoiceMouse
                                                                                anchors.fill: parent
                                                                                hoverEnabled: true
                                                                                cursorShape: Qt.PointingHandCursor
                                                                                onClicked: root.selectWorkflow(index)
                                                                            }
                                                                        }
                                                                    }
                                                                }
                                                            }
                                                            NeonScrollBar {
                                                                flickable: syntagmaPane3
                                                                handleStyle: "star"
                                                                visible: syntagmaPane3.visible && scrollable
                                                            }
                                                        }
                                }
                            }

                            GohuText {
                                anchors.centerIn: parent
                                visible: githubControlCamera.requested
                                    && githubControlCamera.status === Loader.Loading
                                text: "OPENING WORKFLOW FACTORY..."
                                color: Colors.cyan
                            }

                            RunInspectorDrawer {
                                id: runInspectorDrawer

                                visible:
                                    root.githubView === "control"
                                    && root.runInspectorOpen

                                z: 900

                                anchors {
                                    left: parent.left
                                    right: parent.right
                                    bottom: parent.bottom
                                    leftMargin: 6
                                    rightMargin: 6
                                    bottomMargin: 4
                                }

                                height: root.runInspectorHeight

                                githubService: githubService
                                runSummary: root.selectedRun

                                onHeightRequested: function(nextHeight) {
                                    const bottomInFrame =
                                        githubCameraBody.mapToItem(
                                            frame,
                                            0,
                                            githubCameraBody.height - 4
                                        ).y;

                                    const maxHeight = Math.max(
                                        300,
                                        bottomInFrame - 18
                                    );

                                    root.runInspectorHeight = Math.round(
                                        Math.max(
                                            300,
                                            Math.min(maxHeight, nextHeight)
                                        )
                                    );
                                }

                                onCloseRequested:
                                    root.runInspectorOpen = false
                            }

                            Loader {
                                id: githubLibraryLoader
                                anchors.fill: parent
                                readonly property var githubBackend: githubService
                                active: false
                                asynchronous: false
                                readonly property bool requested:
                                    root.menuOpen && root.openContentReady && root.activePage === "github"
                                    && (root.githubView === "library")
                                function ensureLoaded() {
                                    asynchronous = false;
                                    if (!active)
                                        active = true;
                                    return item;
                                }
                                function requestConstruction() {
                                    if (!requested || active)
                                        return;
                                    asynchronous = root.githubProgressiveCandidate === true;
                                    active = true;
                                }
                                onRequestedChanged: requestConstruction()
                                Component.onCompleted: requestConstruction()
                                sourceComponent: WorkflowLibraryView {
                                    visible: root.githubView === "library"

                                    githubService: githubLibraryLoader.githubBackend
                                    libraryStore: workflowLibraryStore
                                    keyboardHost: root

                                    onWorkflowSelected: function(index) {
                                        root.selectedWorkflowIndex = index;
                                        root.showGithubControl();
                                    }
                                }
                            }

                            Loader {
                                id: repositoryProfileViewLoader
                                anchors.fill: parent
                                readonly property var gitBackend: gitService
                                active: false
                                asynchronous: false
                                readonly property bool requested:
                                    root.menuOpen && root.openContentReady && root.activePage === "github"
                                    && (root.githubView === "profile")
                                function ensureLoaded() {
                                    asynchronous = false;
                                    if (!active)
                                        active = true;
                                    return item;
                                }
                                function requestConstruction() {
                                    if (!requested || active)
                                        return;
                                    asynchronous = root.githubProgressiveCandidate === true;
                                    active = true;
                                }
                                onRequestedChanged: requestConstruction()
                                Component.onCompleted: requestConstruction()
                                sourceComponent: RepositoryProfileView {
                                    visible: root.githubView === "profile"

                                    gitService: repositoryProfileViewLoader.gitBackend
                                    profileService: repositoryProfileService
                                    profileStore: repositoryProfileStore
                                    accountService: githubAccountProfileService
                                    keyboardHost: root
                                }
                            }

                            Loader {
                                id: githubProjectsLoader
                                anchors.fill: parent
                                readonly property var gitBackend: gitService
                                active: false
                                asynchronous: false
                                readonly property bool requested:
                                    root.menuOpen && root.openContentReady && root.activePage === "github"
                                    && (root.githubView === "projects")
                                function ensureLoaded() {
                                    asynchronous = false;
                                    if (!active)
                                        active = true;
                                    return item;
                                }
                                function requestConstruction() {
                                    if (!requested || active)
                                        return;
                                    asynchronous = root.githubProgressiveCandidate === true;
                                    active = true;
                                }
                                onRequestedChanged: requestConstruction()
                                Component.onCompleted: requestConstruction()
                                sourceComponent: GitHubProjectsView {
                                    visible: root.githubView === "projects"

                                    gitService: githubProjectsLoader.gitBackend
                                    projectService: githubProjectsService
                                    keyboardHost: root
                                    projectExpanded: root.projectsExpanded

                                    onProjectExpandedRequested: function(expanded) {
                                        root.projectsExpanded = expanded;
                                    }
                                }
                            }

                            Loader {
                                id: githubIssuesListViewLoader
                                anchors.fill: parent
                                readonly property var gitBackend: gitService
                                active: false
                                asynchronous: false
                                readonly property bool requested:
                                    root.menuOpen && root.openContentReady && root.activePage === "github"
                                    && (root.githubView === "issues" && !root.issueControlOpen)
                                function ensureLoaded() {
                                    asynchronous = false;
                                    if (!active)
                                        active = true;
                                    return item;
                                }
                                function requestConstruction() {
                                    if (!requested || active)
                                        return;
                                    asynchronous = root.githubProgressiveCandidate === true;
                                    active = true;
                                }
                                onRequestedChanged: requestConstruction()
                                Component.onCompleted: requestConstruction()
                                sourceComponent: GitHubWorkItemsView {
                                    visible:
                                        root.githubView === "issues"
                                        && !root.issueControlOpen

                                    kind: "issues"
                                    workService: githubWorkItemsService
                                    projectService: githubProjectsService
                                    gitService: githubIssuesListViewLoader.gitBackend
                                    keyboardHost: root

                                    onIssueControlRequested: function(row) {
                                        root.openIssueControl(row);
                                    }

                                    onIssueCreateRequested:
                                        root.openIssueCreate()
                                }
                            }

                            Loader {
                                id: issueControlViewLoader
                                anchors.fill: parent
                                active: false
                                asynchronous: false
                                readonly property bool requested:
                                    root.menuOpen && root.openContentReady && root.activePage === "github"
                                    && (root.githubView === "issues" && root.issueControlOpen)
                                function ensureLoaded() {
                                    asynchronous = false;
                                    if (!active)
                                        active = true;
                                    return item;
                                }
                                function requestConstruction() {
                                    if (!requested || active)
                                        return;
                                    asynchronous = root.githubProgressiveCandidate === true;
                                    active = true;
                                }
                                onRequestedChanged: requestConstruction()
                                Component.onCompleted: requestConstruction()
                                sourceComponent: GitHubIssueControlView {
                                    visible:
                                        root.githubView === "issues"
                                        && root.issueControlOpen

                                    lifecycleService:
                                        githubIssueLifecycleService
                                    externallyManagedTarget: true
                                    repositorySlug: gitService.repoRemoteSlug
                                    createMode: root.issueCreateMode
                                    issueNumber:
                                        root.issueCreateMode
                                        ? 0
                                        : githubWorkItemsService.rowNumber(
                                            root.selectedIssue
                                          )
                                    issueTitle:
                                        root.issueCreateMode
                                        ? ""
                                        : githubWorkItemsService.rowTitle(
                                            root.selectedIssue
                                          )
                                    issueState:
                                        root.issueCreateMode
                                        ? "OPEN"
                                        : githubWorkItemsService.rowState(
                                            root.selectedIssue
                                          )

                                    onCloseRequested:
                                        root.closeIssueControl()

                                    onTargetRefreshRequested: {
                                        if (!githubWorkItemsService.issuesBusy) {
                                            githubWorkItemsService.refreshIssues(
                                                gitService.repoRemoteSlug
                                            );
                                        }
                                    }
                                }
                            }

                            Loader {
                                id: githubPullsListViewLoader
                                anchors.fill: parent
                                readonly property var gitBackend: gitService
                                active: false
                                asynchronous: false
                                readonly property bool requested:
                                    root.menuOpen && root.openContentReady && root.activePage === "github"
                                    && (root.githubView === "pulls" && !root.pullRequestControlOpen)
                                function ensureLoaded() {
                                    asynchronous = false;
                                    if (!active)
                                        active = true;
                                    return item;
                                }
                                function requestConstruction() {
                                    if (!requested || active)
                                        return;
                                    asynchronous = root.githubProgressiveCandidate === true;
                                    active = true;
                                }
                                onRequestedChanged: requestConstruction()
                                Component.onCompleted: requestConstruction()
                                sourceComponent: GitHubWorkItemsView {
                                    visible:
                                        root.githubView === "pulls"
                                        && !root.pullRequestControlOpen

                                    kind: "pulls"
                                    workService: githubWorkItemsService
                                    projectService: githubProjectsService
                                    gitService: githubPullsListViewLoader.gitBackend
                                    keyboardHost: root

                                    onPullRequestControlRequested: function(row) {
                                        root.openPullRequestControl(row);
                                    }
                                }
                            }

                            Loader {
                                id: pullRequestControlViewLoader
                                anchors.fill: parent
                                active: false
                                asynchronous: false
                                readonly property bool requested:
                                    root.menuOpen && root.openContentReady && root.activePage === "github"
                                    && (root.githubView === "pulls" && root.pullRequestControlOpen && !!root.selectedPullRequest)
                                function ensureLoaded() {
                                    asynchronous = false;
                                    if (!active)
                                        active = true;
                                    return item;
                                }
                                function requestConstruction() {
                                    if (!requested || active)
                                        return;
                                    asynchronous = root.githubProgressiveCandidate === true;
                                    active = true;
                                }
                                onRequestedChanged: requestConstruction()
                                Component.onCompleted: requestConstruction()
                                sourceComponent: GitHubPullRequestControlView {
                                    visible:
                                        root.githubView === "pulls"
                                        && root.pullRequestControlOpen
                                        && !!root.selectedPullRequest

                                    lifecycleService:
                                        githubPullRequestLifecycleService
                                    queueProvider:
                                        githubMergeQueueProvider
                                    queueLifecycleService:
                                        githubMergeQueueLifecycleService
                                    threadProvider:
                                        githubPullRequestReviewThreadProvider
                                    threadLifecycleService:
                                        githubPullRequestReviewThreadLifecycleService
                                    externallyManagedTarget: true

                                    repositorySlug: gitService.repoRemoteSlug
                                    pullRequestNumber:
                                        githubWorkItemsService.rowNumber(
                                            root.selectedPullRequest
                                        )
                                    pullRequestTitle:
                                        githubWorkItemsService.rowTitle(
                                            root.selectedPullRequest
                                        )
                                    pullRequestState:
                                        githubWorkItemsService.rowState(
                                            root.selectedPullRequest
                                        )
                                    pullRequestDraft:
                                        githubWorkItemsService.pullIsDraft(
                                            root.selectedPullRequest
                                        )
                                    pullRequestHeadSha:
                                        String(
                                            (root.selectedPullRequest || {}).headRefOid
                                            || ""
                                        )
                                    pullRequestBaseRef:
                                        String(
                                            (root.selectedPullRequest || {}).baseRefName
                                            || ""
                                        )
                                    pullRequestHeadRef:
                                        String(
                                            (root.selectedPullRequest || {}).headRefName
                                            || ""
                                        )

                                    pullRequestBody:
                                        String((root.selectedPullRequest || {}).body || "")
                                    pullRequestBodyAvailable:
                                        typeof (root.selectedPullRequest || {}).body === "string"
                                    pullRequestCheckSummary:
                                        githubWorkItemsService.pullCheckSummary(root.selectedPullRequest)
                                    pullRequestReviewSummary:
                                        githubWorkItemsService.pullReviewSummary(root.selectedPullRequest)
                                    pullRequestMergeSummary:
                                        githubWorkItemsService.pullMergeSummary(root.selectedPullRequest)
                                    factsBusy: githubWorkItemsService.pullsBusy
                                    factsError: githubWorkItemsService.pullsError

                                    onCloseRequested:
                                        root.closePullRequestControl()

                                    onTargetRefreshRequested: {
                                        githubWorkItemsService.refreshPulls(
                                            gitService.repoRemoteSlug,
                                            githubWorkItemsService.rowNumber(root.selectedPullRequest)
                                        );
                                    }
                                }
                            }
                        }

                        // ===== APPCONTROL-STYLE GITHUB MODE RAIL ======

                        Row {
                            id: githubModeButtonRow

                            width: parent.width
                            height: 58
                            spacing: 8

                            Repeater {
                                model: [
                                    {
                                        name: "CONTROL",
                                        key: "control",
                                        symbol: "🖨"
                                    },
                                    {
                                        name: "LIBRARY",
                                        key: "library",
                                        symbol: "🗄"
                                    },
                                    {
                                        name: "PROFILE",
                                        key: "profile",
                                        symbol: "✮˙๋࣭⭑"
                                    },
                                    {
                                        name: "PROJECTS",
                                        key: "projects",
                                        symbol: "🗠"
                                    },
                                    {
                                        name: "ISSUES",
                                        key: "issues",
                                        symbol: "⭒˗ˏˋ๋࣭⚠︎๋࣭⭑ˊ˗"
                                    },
                                    {
                                        name: "PULLS",
                                        key: "pulls",
                                        symbol: "◀~~~~~~~~▶"
                                    }
                                ]

                                Rectangle {
                                    id: githubModeButton

                                    required property int index
                                    required property var modelData

                                    readonly property bool isSelected:
                                        root.githubView === modelData.key

                                    readonly property bool isHovered:
                                        githubModeMouse.containsMouse

                                    readonly property bool isPressed:
                                        githubModeMouse.pressed

                                    readonly property color contentColor:
                                        isPressed
                                        ? Colors.black
                                        : isSelected
                                        ? Colors.magenta
                                        : isHovered
                                        ? Colors.orange
                                        : Colors.cyan

                                    width:
                                        (
                                            githubModeButtonRow.width
                                            - githubModeButtonRow.spacing * 5
                                        )
                                        / 6

                                    height: parent.height

                                    scale:
                                        isPressed
                                        ? 0.99
                                        : isHovered
                                        ? 1.025
                                        : isSelected
                                        ? 1.01
                                        : 1.0

                                    color:
                                        isPressed
                                        ? Colors.magenta
                                        : isHovered || isSelected
                                        ? Colors.yellow
                                        : Colors.black

                                    border.width: 1
                                    border.color:
                                        isHovered || isPressed || isSelected
                                        ? Colors.orange
                                        : Colors.cyan

                                    Behavior on scale {
                                        NumberAnimation {
                                            duration: 90
                                            easing.type: Easing.OutQuad
                                        }
                                    }

                                    Column {
                                        width: parent.width
                                        anchors.centerIn: parent
                                        spacing: 1

                                        NotoText {
                                            width: parent.width
                                            text: modelData.symbol
                                            horizontalAlignment: Text.AlignHCenter
                                            font.pixelSize: 19
                                            fontSizeMode: Text.HorizontalFit
                                            minimumPixelSize: 7
                                            color: githubModeButton.contentColor
                                        }

                                        GohuText {
                                            width: parent.width
                                            text: modelData.name
                                            horizontalAlignment: Text.AlignHCenter
                                            font.pixelSize: 10
                                            color: githubModeButton.contentColor
                                        }
                                    }

                                    MouseArea {
                                        id: githubModeMouse

                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor

                                        onClicked: {
                                            if (modelData.key === "library")
                                                root.showGithubLibrary();
                                            else if (modelData.key === "profile")
                                                root.showGithubProfile();
                                            else if (modelData.key === "projects")
                                                root.showGithubProjects();
                                            else if (modelData.key === "issues")
                                                root.showGithubIssues();
                                            else if (modelData.key === "pulls")
                                                root.showGithubPulls();
                                            else
                                                root.showGithubControl();
                                        }
                                    }

                                    RectangularShadow {
                                        anchors.fill: parent

                                        spread:
                                            githubModeButton.isHovered
                                            ? 6
                                            : githubModeButton.isSelected
                                            ? 4
                                            : 2

                                        z: -1

                                        opacity:
                                            githubModeButton.isPressed
                                            ? 0.62
                                            : githubModeButton.isHovered
                                            ? 0.56
                                            : githubModeButton.isSelected
                                            ? 0.46
                                            : 0.10

                                        color: Colors.orange
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
