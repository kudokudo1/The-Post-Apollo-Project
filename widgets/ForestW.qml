import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"
import "forest/ui2" as PublicPreview
import "forest/ui2/InteractionTargetLatch.js" as GestureLatch
import "ForestChassisPolicy.js" as ForestSizing
import "ForestLocalRequestOwner.js" as LocalRequest
import "forest/ui2/LocalConversationPresentation.js" as LocalPresentation
import "../services/forest"
import "../services/forest/ForestResidencyPolicy.js" as ResidencyPolicy
import "../services/forest/ForestInventoryPolicy.js" as InventoryPolicy
import "../services/forest/ForestModelFormPolicy.js" as ModelFormPolicy
import "../services/forest/ForestPreferencePolicy.js" as Preferences

// FOREST V0: self-contained visual workspace. No model, PX or Hospital calls.
PanelWindow {
    id: root

    property bool menuOpen: false
    // DW7f.1 construction-only candidate; production shell does not opt in.
    // Not a runtime switch, admission grant, or conversation authority.
    property bool managedHeaderCandidate: false
    // Explicit separate fixture host construction only; never a trust grant.
    // The normal shell leaves this false. No operator runtime toggle.
    property bool fixtureOnly: false
    // Current mounted public fixture only. The typed draft is never forwarded.
    readonly property var fixtureDemoView: fixtureOnly && menuOpen && visible
        && publicPreviewGate.active && publicPreviewLoader.status === Loader.Ready
        ? publicPreviewLoader.item : null
    readonly property bool fixtureDemoStreaming: !!fixtureDemoView
        && fixtureDemoView.demoState === "STREAMING"
    readonly property bool fixtureDemoActionAvailable: !!fixtureDemoView
        && (fixtureDemoView.demoAvailable || fixtureDemoStreaming)
    function requestFixtureDemoAction() {
        const view = fixtureDemoView;
        if (!fixtureOnly || !view || !fixtureDemoActionAvailable)
            return false;
        if (view.demoState === "STREAMING")
            return view.stopDemo();
        if (view.demoAvailable)
            return view.beginDemo();
        return false;
    }
    onFixtureOnlyChanged: {
        if (publicPreviewGate)
            publicPreviewGate.dismissPreview();
    }
    // Independently owned, nonblocking GUI adapter. Normal shell supplies
    // none until Runtime's actual admitted IPC adapter is available.
    // Its ready flag is transport availability, NOT inference authority.
    property var localRequestHost: null
    property var localRequestOwner: LocalRequest.createLocalRequestOwner()
    property var localRequestState: ({status:"HELD",canSubmit:false,canStop:false})
    property double localViewEpoch: 0
    property bool localMountCompleted: false
    readonly property bool localViewWanted: !fixtureOnly && menuOpen && visible
        && !!localRequestHost && localRequestHost.ready === true
        && !!selectedLocalModel && !!sessionPreview
        && sessionPreview.width >= 300 && sessionPreview.height >= 160
    function publishLocalRequestState() {
        localRequestState = localRequestOwner.state();
    }
    function retireLocalRequestView() {
        if (!localRequestOwner)
            return;
        localRequestOwner.withdraw();
        publishLocalRequestState();
    }
    function synchronizeLocalRequestView() {
        if (localRequestState.epoch === localViewEpoch && localRequestState.epoch !== null)
            return;
        retireLocalRequestView();
        if (!localMountCompleted || !localViewWanted || !publicPreviewLoader
                || publicPreviewLoader.status !== Loader.Ready)
            return;
        const item = publicPreviewLoader.item;
        if (!item || !item.localConversationFeed)
            return;
        if (!Number.isSafeInteger(localViewEpoch + 1))
            return;
        localViewEpoch += 1;
        const presentation = LocalPresentation.createPresentation(item.localConversationFeed);
        localRequestOwner.observe(localRequestHost, localViewEpoch, selectedLocalModel, presentation);
        publishLocalRequestState();
    }
    function requestComposerAction() {
        if (fixtureOnly)
            return requestFixtureDemoAction();
        if (!localViewWanted)
            return false;
        let accepted = false;
        if (localRequestState.canStop)
            accepted = localRequestOwner.stop();
        else if (localRequestState.canSubmit && forestPromptInput) {
            const exactDraft = forestPromptInput.text;
            accepted = localRequestOwner.submit(selectedLocalModel, exactDraft, localViewEpoch);
            if (accepted && forestPromptInput.text === exactDraft)
                forestPromptInput.clear();
        }
        publishLocalRequestState();
        return accepted;
    }
    // Adapter supplies original epoch and canonical correlation object.
    // No packet establishes the current view or native admission.
    function receiveLocalSnapshot(epoch, correlation, snapshot) {
        if (!localViewWanted)
            return false;
        const accepted = localRequestOwner.receive(epoch, correlation, snapshot);
        publishLocalRequestState();
        return accepted;
    }
    onLocalViewWantedChanged: {
        retireLocalRequestView();
        if (localViewWanted && publicPreviewGate)
            publicPreviewGate.dismissPreview();
        if (localMountCompleted)
            Qt.callLater(synchronizeLocalRequestView);
    }
    onLocalRequestHostChanged: {
        retireLocalRequestView();
        if (localMountCompleted)
            Qt.callLater(synchronizeLocalRequestView);
    }
    onSelectedLocalModelChanged: {
        retireLocalRequestView();
        if (localMountCompleted)
            Qt.callLater(synchronizeLocalRequestView);
    }
    Connections {
        target: root
        function onSelectedTreeIndexChanged() {
            root.retireLocalRequestView();
            if (root.localMountCompleted)
                Qt.callLater(root.synchronizeLocalRequestView);
        }
    }
    Component.onDestruction: {
        localMountCompleted = false;
        retireLocalRequestView();
    }

    // Forest B0 inventory only proves model discovery. It is not permission
    // to record audio, submit a prompt, or attach a provider session.
    // Until protected Forest host adapters exist both controls fail closed.
    readonly property bool voiceHostTrusted: false
    readonly property bool chatHostTrusted: false
    // No session provider is authorized yet. Do not synthesize active chats
    // from Tree names, model inventory, or the LIVE workspace indicator.
    readonly property var activeChatSessions: []
    property real dockCenterX: 0
    // Read-only reference solely for Git's fullscreen size cap.
    property var gitFullscreenReference: null
    property int chassisLevel: 0
    property int selectedTreeIndex: 0
    // Two independent local equipment slots per Tree. Assignment is not
    // residency or runtime authorization; AUTO has no resolved model yet.
    property var selectedTreeEquipment: ModelFormPolicy.emptyEquipment(5)
    readonly property var selectedEquipment: selectedTreeEquipment[selectedTreeIndex]
    readonly property string selectedModelForm: selectedEquipment ? selectedEquipment.form : "AUTO"
    // Per-Tree local visual preference only. No Ollama/Hermes transport
    // consumes this setting while the trusted Forest host is disconnected.
    property var selectedTreeReasoningSteps: [0, 0, 0, 0, 0]
    readonly property var preferenceKeys: treeSlots.map(function(tree) { return tree.sessionKey; })
    readonly property var currentPreferences: Preferences.pack(
        preferenceKeys, selectedTreeEquipment, selectedTreeReasoningSteps)
    readonly property bool preferenceDirty: preferenceStore.committed
        ? !Preferences.same(currentPreferences, preferenceStore.committed.trees) : false
    ForestPreferenceStore {
        id: preferenceStore
        onLoaded: function(trees) {
            const projected = Preferences.unpack(root.preferenceKeys, trees);
            if (projected) {
                root.selectedTreeEquipment = projected.equipment;
                root.selectedTreeReasoningSteps = projected.reasoning;
            }
        }
    }
    Component.onCompleted: {
        if (!fixtureOnly) preferenceStore.load();
        localMountCompleted = true;
        if (localViewWanted)
            Qt.callLater(synchronizeLocalRequestView);
    }
    function saveModelPreferences() {
        if (fixtureOnly)
            return false;
        if (!menuOpen || !modelPopupOpen || preferenceStore.busy)
            return false;
        if (preferenceStore.status !== "READY")
            return preferenceStore.load(); // explicit retry/reload, never overwrite unknown data
        if (!preferenceDirty)
            return false;
        return preferenceStore.save(currentPreferences);
    }
    // One visual toggle for both opening and closing the reasoning rail.
    // Reasoning choices remain per-Tree even when the rail is compact.
    property bool reasoningRailExpanded: false
    readonly property int selectedReasoningStep:
        selectedTreeReasoningSteps[selectedTreeIndex] || 0
    function chooseTreeReasoningStep(step) {
        if (preferenceStore.busy || !Number.isInteger(step) || step < 0 || step > 3)
            return;
        const steps = selectedTreeReasoningSteps.slice();
        steps[selectedTreeIndex] = step;
        selectedTreeReasoningSteps = steps;
    }
    property bool modelPopupOpen: false
    property bool autoPreviewOpen: false
    property bool benchmarkReportsOpen: false
    onAutoPreviewOpenChanged: if (autoPreviewOpen) benchmarkReportsOpen = false
    onBenchmarkReportsOpenChanged: if (benchmarkReportsOpen) autoPreviewOpen = false
    // Independent in-widget diagnostic menu; opening it does not scan.
    property bool diagnosticsOpen: false
    property bool workshopOpen: false
    onDiagnosticsOpenChanged: if (diagnosticsOpen) workshopOpen = false
    onWorkshopOpenChanged: if (workshopOpen) diagnosticsOpen = false
    property string pendingModelScan: ""
    property string lastScannedModel: ""
    property string lastModelScanResult: ""
    // Only an explicitly chosen, discovered slot resolves to a model.
    // AUTO stays unresolved until the protected runtime router is integrated.
    readonly property string selectedLocalModel: ModelFormPolicy.selectedModel(
        selectedEquipment, localInventory.status, localInventory.models)

    // All relative disk bars use the same published B0 inventory.
    readonly property var modelDiskComparison:
        InventoryPolicy.diskComparison(localInventory.status, localInventory.models)

    // Last explicit P0 snapshot drives BOTH badge and popup rows.
    readonly property string selectedModelLoadState: ResidencyPolicy.modelState(
        modelResidency.status, modelResidency.models, selectedLocalModel)
    // P0-only resident details; same scan and provider as selectedModelLoadState.
    readonly property var selectedModelProfile: ResidencyPolicy.modelProfile(
        modelResidency.status, modelResidency.records, selectedLocalModel)
    function refreshLocalModelEvidence() {
        if (fixtureOnly)
            return false;
        // One user gesture. Both fixed GET helpers target local Ollama.
        if (localInventory.scanning || modelResidency.scanning)
            return false;
        if (!localInventory.scanModels())
            return false;
        if (!modelResidency.scanResidency())
            modelResidency.invalidate();
        return true;
    }

    function equipLocalModel(slot, name) {
        if (!menuOpen || !modelPopupOpen || preferenceStore.busy || localInventory.scanning)
            return false;
        const next = ModelFormPolicy.equip(selectedTreeEquipment, selectedTreeIndex,
            slot, name, localInventory.status, localInventory.models);
        if (!next)
            return false;
        selectedTreeEquipment = next;
        return true;
    }
    function clearLocalModel(slot) {
        if (!menuOpen || !modelPopupOpen || preferenceStore.busy)
            return false;
        const next = ModelFormPolicy.clearSlot(selectedTreeEquipment, selectedTreeIndex, slot);
        if (!next)
            return false;
        selectedTreeEquipment = next;
        return true;
    }
    function chooseModelForm(form) {
        if (!menuOpen || !modelPopupOpen || preferenceStore.busy)
            return false;
        const next = ModelFormPolicy.chooseForm(selectedTreeEquipment, selectedTreeIndex, form);
        if (!next)
            return false;
        selectedTreeEquipment = next;
        return true;
    }
    function scanModel(name) {
        if (!menuOpen || !modelPopupOpen || !name || localInventory.scanning)
            return false;
        if (!refreshLocalModelEvidence())
            return false;
        pendingModelScan = name;
        lastScannedModel = "";
        lastModelScanResult = "";
        return true;
    }
    onSelectedTreeIndexChanged: modelPopupOpen = false
    // An actual operator popup-open gesture explicitly authorizes one B0
    // read-only inventory refresh. Reopening refreshes, but merely opening
    // Forest or loading this QML component never scans automatically.
    onModelPopupOpenChanged: {
        autoPreviewOpen = false;
        benchmarkReportsOpen = false;
        if (modelPopupOpen) {
            pendingModelScan = "";
            lastScannedModel = "";
            lastModelScanResult = "";
            if (!fixtureOnly && !localInventory.scanning && !modelResidency.scanning)
                refreshLocalModelEvidence();
        }
    }
    onMenuOpenChanged: {
        if (!menuOpen) {
            modelPopupOpen = false;
            diagnosticsOpen = false;
            workshopOpen = false;
            reasoningRailExpanded = false;
            // Local-only drafts never outlive the displayed Forest session.
            if (forestPromptInput)
                forestPromptInput.clear();
        }
    }
    ForestResidencyAdapter {
        id: modelResidency
    }
    ForestInventoryAdapter {
        id: localInventory
        // A row SCAN is a B0 inventory refresh, NOT a probe of inference,
        // running status, resource readiness or permissions.
        onScanningChanged: {
            if (scanning || !root.pendingModelScan)
                return;
            const requested = root.pendingModelScan;
            let found = false;
            if (status === "REACHABLE") {
                for (let i = 0; i < models.length; i++) {
                    if (models[i].name === requested) {
                        found = true;
                        break;
                    }
                }
            }
            root.lastScannedModel = requested;
            root.lastModelScanResult = status === "REACHABLE"
                ? (found ? "DISCOVERED" : "NOT FOUND")
                : "NOT CONNECTED";
            root.pendingModelScan = "";
        }
    }
    // Tree names are presentation identities independent of trusted models.
    // Preserve the approved 48px artwork: Cherry/Maple vectors; Cedar and
    // Macintosh vectors; Bristlecone's operator-edited 48px pixel artwork.
    // Tree roles are operator-assigned presentation labels, not new host permissions.
    readonly property var treeSlots: [
        {
            name: "CHERRY", role: "GENERAL // ASSISTANT",
            sessionKey: "CHERRY",
            iconPath: "../assets/forest/cherry-outline.svg",
            hoverIconPath: "../assets/forest/cherry-hover-orange.svg",
            openIconPath: "../assets/forest/cherry-open-magenta.svg",
            identityColor: Colors.white,
            iconIdleGlowColor: Colors.magenta, spiritualIdleGlowColor: Colors.magenta,
            gradientAccentColor: "#EE76B2", gradientTopRight: false
        },
        {
            name: "MAPLE", role: "FILES // ORGANIZATION",
            sessionKey: "MAPLE",
            iconPath: "../assets/forest/maple-outline.svg",
            hoverIconPath: "../assets/forest/maple-hover-orange.svg",
            openIconPath: "../assets/forest/maple-open-magenta.svg",
            identityColor: Colors.orange,
            iconIdleGlowColor: Colors.red, spiritualIdleGlowColor: Colors.red,
            // Red in the upper-left, fading toward orange on the right.
            gradientAccentColor: "#C7482F", gradientTopRight: false
        },
        {
            name: "BRISTLECONE PINE", role: "TREEWRITE // CODER",
            sessionKey: "BRISTLECONE_PINE",
            iconPath: "../assets/forest/bristlecone-pine.png",
            hoverIconPath: "../assets/forest/bristlecone-hover-orange.png",
            openIconPath: "../assets/forest/bristlecone-open-magenta.png",
            identityColor: Colors.white,
            iconIdleGlowColor: Colors.orange, spiritualIdleGlowColor: Colors.green,
            gradientAccentColor: Colors.green, gradientTopRight: false
        },
        {
            name: "CEDAR", role: "SECURITY // PROTECTION",
            sessionKey: "CEDAR",
            iconPath: "../assets/forest/cedar-outline.svg",
            hoverIconPath: "../assets/forest/cedar-hover-orange.svg",
            openIconPath: "../assets/forest/cedar-open-magenta.svg",
            identityColor: Colors.green,
            iconIdleGlowColor: Colors.orange, spiritualIdleGlowColor: Colors.orange,
            gradientAccentColor: Colors.orange, gradientTopRight: false
        },
        {
            name: "MACINTOSH", role: "TECH // SUPPORT",
            sessionKey: "MACINTOSH",
            iconPath: "../assets/forest/macintosh-outline.svg",
            hoverIconPath: "../assets/forest/macintosh-hover-orange.svg",
            openIconPath: "../assets/forest/macintosh-open-magenta.svg",
            identityColor: Colors.green,
            iconIdleGlowColor: Colors.red, spiritualIdleGlowColor: Colors.red,
            gradientAccentColor: Colors.red, gradientTopRight: false
        }
    ]
    readonly property var activeTree: treeSlots[selectedTreeIndex]
    // Resolve the actually selected DockButton once so the chat heading
    // follows the Tree name's real foreground/content-glow state.
    // Repeater.count makes delegate creation reactive at initial startup.
    readonly property var selectedTreeButton:
        treeSelectorRepeater.count > selectedTreeIndex
        ? treeSelectorRepeater.itemAt(selectedTreeIndex) : null
    readonly property int glowGutter: 12
    readonly property int frameTopInset: 9
    readonly property int bottomScreenGap: 8
    // Git fullscreen is bounded to screen width minus its two 14px
    // gutters and its measured notification boundary minus 9px.
    // The reference stays read-only; Forest never changes Git sizing.
    readonly property int gitFullscreenWidthCap: gitFullscreenReference
        ? Math.max(1, (gitFullscreenReference.screen
                        ? gitFullscreenReference.screen.width : 1366)
                      - 2 * gitFullscreenReference.glowGutter)
        : Math.max(1, (root.screen ? root.screen.width : 1366) - 28)
    readonly property int gitFullscreenHeightCap: gitFullscreenReference
        ? Math.max(1, gitFullscreenReference.visualBottomY
                      - gitFullscreenReference.panelTopMargin
                      - gitFullscreenReference.topGlowGutter)
        : Math.max(1, (root.screen ? root.screen.height : 768) - 22)
    readonly property var chassisFrame: ForestSizing.frame(
        chassisLevel, root.screen ? root.screen.width : 1366,
        root.screen ? root.screen.height : 768,
        glowGutter, frameTopInset, bottomScreenGap,
        gitFullscreenWidthCap, gitFullscreenHeightCap)
    readonly property int frameWidth: chassisFrame.width
    readonly property int frameHeight: chassisFrame.height
    readonly property int sideWidth:
        Math.min(204, Math.max(144, Math.round(frameWidth * 0.31)))
    // Social-style chat list rail sits between Trees and live chat. On
    // narrow screens leave the locked chat/composer a usable minimum width.
    readonly property int chatListWidth:
        frameWidth >= 800 ? 184 : frameWidth >= 680 ? 148 : 0

    function toggle() { menuOpen = !menuOpen; }
    function requestHeaderRescan() {
        if (!menuOpen || fixtureOnly || localInventory.scanning || modelResidency.scanning)
            return false;
        pendingModelScan = "";
        lastScannedModel = "";
        lastModelScanResult = "";
        refreshLocalModelEvidence();
        return true;
    }
    function requestHeaderSize(level) {
        if (!menuOpen || !managedHeaderCandidate || typeof level !== "string"
                || !/^[0-3]$/.test(level)) return false;
        const index = Number(level);
        if (index >= ForestSizing.stages.length) return false;
        chassisLevel = index;
        return true;
    }
    function expandChassis() { chassisLevel = ForestSizing.step(chassisLevel, 1); }
    function collapseChassis() { chassisLevel = ForestSizing.step(chassisLevel, -1); }

    implicitWidth: frameWidth + glowGutter * 2
    implicitHeight: frameHeight + frameTopInset + bottomScreenGap
    anchors {
        top: true
        bottom: false
        left: true
        right: false
    }
    margins {
        top: ForestSizing.topMargin(
            root.screen ? root.screen.height : 768, root.implicitHeight)
        left: ForestSizing.leftMargin(
            root.screen ? root.screen.width : 1366,
            root.implicitWidth, root.dockCenterX)
    }

    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus:
        root.menuOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    focusable: root.menuOpen
    color: "transparent"
    surfaceFormat.opaque: false
    // Remain mapped: a zero-size input mask makes the closed panel inert.
    visible: true
    mask: Region {
        x: root.glowGutter
        y: root.frameTopInset
        width: root.menuOpen ? root.frameWidth : 0
        height: root.menuOpen ? root.frameHeight : 0
    }

    WindowPanelFrame {
        id: forestFrame
        objectName: "forestWorkspaceFrame"
        anchors.fill: parent
        anchors.leftMargin: root.glowGutter
        anchors.rightMargin: root.glowGutter
        anchors.topMargin: root.frameTopInset
        anchors.bottomMargin: root.bottomScreenGap
        visible: root.menuOpen
        focus: root.menuOpen
        fillColor: Colors.black
        fillOpacity: 0.97
        borderColor: Colors.green
        borderWidth: 1
        radius: 0
        glowColor: Colors.green
        glowVisible: root.menuOpen
        // Existing body siblings and anchors remain intact. Only header
        // presentation is opted in; no second SurfaceFrame or reparented body.
        managed: root.managedHeaderCandidate
        managedChrome.z: 10
        widgetName: "FOREST"
        widgetHeading: root.fixtureOnly ? "FOREST // DEV FIXTURE" : "FOREST // AI WORKSPACE"
        managedHeadingColor: Colors.magenta
        managedDividerColor: Colors.green
        managedHeaderTop: 11
        managedDividerTopGap: 10
        managedBodyGap: 0
        managedPopupCompactTop: 56
        managedHeaderTitleReserve: 64
        managedHeaderExtras: root.managedHeaderCandidate ? forestCandidateExtras : null
        managedCloseAccessibleName: "Close Forest workspace"
        managedReloadAccessibleName: localInventory.scanning
            ? "Forest model inventory scan in progress"
            : "Rescan local Ollama model inventory (read-only)"
        reloadSupported: true
        reloadAvailable: root.menuOpen && !root.fixtureOnly && !localInventory.scanning && !modelResidency.scanning
        currentSize: String(root.chassisLevel)
        sizeOptions: [
            { id: "0", label: "COMPACT" },
            { id: "1", label: "TALL" },
            { id: "2", label: "FULL HEIGHT" },
            { id: "3", label: "FULL WIDTH" }
        ]
        soulExplanation: "Forest owns the AI workspace, Tree selection and local conversation presentation."
        prismExplanation: "Forest uses green structural framing and magenta heading text. Model residency is an observation, not generation or access authority."
        onManagedCloseRequested: if (root.managedHeaderCandidate) root.menuOpen = false
        onManagedReloadRequested: if (root.managedHeaderCandidate) root.requestHeaderRescan()
        onManagedSizeRequested: level => root.requestHeaderSize(level)
        Keys.onEscapePressed: function(event) {
            if (root.managedHeaderCandidate && forestFrame.dismissMenus()) {
                event.accepted = true;
                return;
            }
            if (root.modelPopupOpen)
                root.modelPopupOpen = false;
            else if (root.diagnosticsOpen)
                root.diagnosticsOpen = false;
            else if (root.workshopOpen)
                root.workshopOpen = false;
            else
                root.menuOpen = false;
            event.accepted = true;
        }

        Rectangle {
            id: header
            objectName: "forestLegacyHeader"
            visible: !root.managedHeaderCandidate
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            height: 56
            color: "transparent"

            GohuText {
                anchors.left: parent.left
                anchors.leftMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                anchors.right: workshopButton.left
                anchors.rightMargin: 8
                text: root.fixtureOnly ? "FOREST // DEV FIXTURE" : "FOREST // AI WORKSPACE"
                font.pixelSize: 16
                font.bold: true
                color: Colors.magenta
                elide: Text.ElideRight
            }
            Rectangle {
                id: workshopButton
                enabled: !root.fixtureOnly
                anchors.right: forestDiagnosticsButton.left
                anchors.rightMargin: 7
                anchors.verticalCenter: parent.verticalCenter
                width: 54
                height: 32
                color: root.workshopOpen ? Colors.yellow : Colors.black
                border.width: 1
                border.color: root.workshopOpen ? Colors.magenta : Colors.cyan
                Accessible.name: "Open Forest Workshop capability reference"
                GohuText {
                    anchors.centerIn: parent
                    text: "WORK"
                    font.pixelSize: 10
                    color: root.workshopOpen ? Colors.magenta : Colors.cyan
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.workshopOpen = !root.workshopOpen
                }
            }
            DiagnosticsDockButton {
                id: forestDiagnosticsButton
                enabled: !root.fixtureOnly
                anchors.right: forestResizeCube.left
                anchors.rightMargin: 7
                anchors.verticalCenter: parent.verticalCenter
                diagnosticsOpen: root.diagnosticsOpen
                onToggleRequested: root.diagnosticsOpen = !root.diagnosticsOpen
            }
            // Tesseract replaces the former down/up (or narrow/widen) pair:
            // left click / wheel up = grow (+1), right click / wheel down =
            // shrink (-1), each gated by that direction's former limit.
            ResizeCubeButton {
                id: forestResizeCube
                anchors.right: headerStatusControls.left
                anchors.rightMargin: 7
                anchors.verticalCenter: parent.verticalCenter
                managementEnabled: true
                readonly property bool canShrink: root.chassisLevel > 0
                readonly property bool canGrow: root.chassisLevel < ForestSizing.stages.length - 1
                available: canShrink || canGrow
                onResizeStepRequested: (delta) => {
                    if (delta > 0 && canGrow) {
                        root.expandChassis();
                    } else if (delta < 0 && canShrink) {
                        root.collapseChassis();
                    }
                }
            }

            // Keep Rescan and LIVE in one anchored status cluster. Unlike
            // two independent header anchors, this makes their left-to-right
            // order and fixed 7px separation explicit across all sizes.
            Item {
                id: headerStatusControls
                anchors.right: closeButton.left
                anchors.rightMargin: 7
                anchors.verticalCenter: parent.verticalCenter
                width: headerRescanButton.width + 7 + liveIndicator.width
                height: 32

                // Shared ordinary reload control. One deliberate click makes
                // a read-only B0 local model inventory refresh. No chat/audio
                // host, session creation or recurring timer is activated.
                ReloadButton {
                    id: headerRescanButton
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    interactive: root.menuOpen && !localInventory.scanning && !modelResidency.scanning
                        && !root.fixtureOnly
                    Accessible.name: localInventory.scanning
                        ? "Forest model inventory scan in progress"
                        : "Rescan local Ollama model inventory (read-only)"
                    onReloadRequested: root.requestHeaderRescan()
                }

                // One last P0 /api/ps observation for selected Tree model.
                // Residency is not proof of active token generation or C5 access.
                Rectangle {
                    id: liveIndicator
                    anchors.left: headerRescanButton.right
                    anchors.leftMargin: 7
                    anchors.verticalCenter: parent.verticalCenter
                    width: 60
                    height: 25
                    color: Colors.black
                    border.width: 1
                    readonly property color modelStatusColor:
                        root.selectedModelLoadState === "LOADED" ? Colors.green
                        : root.selectedModelLoadState === "NOT_LOADED"
                            ? Colors.orange : Colors.cyan
                    border.color: modelStatusColor
                    Accessible.name: root.selectedLocalModel
                        ? ("Selected model " + root.selectedLocalModel
                            + " // " + root.selectedModelLoadState
                            + " // P0 "
                            + (modelResidency.status === "STALE" ? "STALE" :
                               modelResidency.status === "OBSERVED"
                                   ? "observed locally at " + modelResidency.lastObservedLocalTime
                                   : "UNVERIFIED")
                            + " // last Ollama residency scan, not active inference")
                        : "No selected local model // model residency unknown"

                    Rectangle {
                        anchors.left: parent.left
                        anchors.leftMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        width: 6
                        height: 6
                        radius: 3
                        color: liveIndicator.modelStatusColor
                    }
                    GohuText {
                        anchors.right: parent.right
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.selectedModelLoadState === "LOADED" ? "LOAD"
                            : root.selectedModelLoadState === "NOT_LOADED" ? "IDLE" : "?"
                        font.pixelSize: 11
                        color: liveIndicator.modelStatusColor
                    }
                }
            }

            CrossCloseButton {
                id: closeButton
                anchors.right: parent.right
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                Accessible.name: "Close Forest workspace"
                onCloseRequested: root.menuOpen = false
            }
            Rectangle {
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                height: 1
                color: Colors.green
            }
        }

        Component {
            id: forestCandidateExtras
            Row {
                objectName: "forestCandidateExtras"
                spacing: 7
                Rectangle {
                    id: candidateWorkshopButton
                    objectName: "forestCandidateWorkshop"
                    enabled: !root.fixtureOnly
                    anchors.verticalCenter: parent.verticalCenter
                    width: 54
                    height: 32
                    color: root.workshopOpen ? Colors.yellow : Colors.black
                    border.width: 1
                    border.color: root.workshopOpen ? Colors.magenta : Colors.cyan
                    Accessible.name: "Open Forest Workshop capability reference"
                    GohuText {
                        anchors.centerIn: parent
                        text: "WORK"
                        font.pixelSize: 10
                        color: root.workshopOpen ? Colors.magenta : Colors.cyan
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.workshopOpen = !root.workshopOpen
                    }
                }
                DiagnosticsDockButton {
                    id: candidateDiagnosticsButton
                    objectName: "forestCandidateDiagnostics"
                    enabled: !root.fixtureOnly
                    anchors.verticalCenter: parent.verticalCenter
                    diagnosticsOpen: root.diagnosticsOpen
                    onToggleRequested: root.diagnosticsOpen = !root.diagnosticsOpen
                }
                    Rectangle {
                    id: candidateLiveIndicator
                    objectName: "forestCandidateResidency"
                    anchors.verticalCenter: parent.verticalCenter
                    width: 60
                    height: 25
                    color: Colors.black
                    border.width: 1
                    readonly property color modelStatusColor:
                        root.selectedModelLoadState === "LOADED" ? Colors.green
                        : root.selectedModelLoadState === "NOT_LOADED"
                            ? Colors.orange : Colors.cyan
                    border.color: modelStatusColor
                    Accessible.name: root.selectedLocalModel
                        ? ("Selected model " + root.selectedLocalModel
                            + " // " + root.selectedModelLoadState
                            + " // P0 "
                            + (modelResidency.status === "STALE" ? "STALE" :
                               modelResidency.status === "OBSERVED"
                                   ? "observed locally at " + modelResidency.lastObservedLocalTime
                                   : "UNVERIFIED")
                            + " // last Ollama residency scan, not active inference")
                        : "No selected local model // model residency unknown"

                    Rectangle {
                        anchors.left: parent.left
                        anchors.leftMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        width: 6
                        height: 6
                        radius: 3
                        color: candidateLiveIndicator.modelStatusColor
                    }
                    GohuText {
                        anchors.right: parent.right
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.selectedModelLoadState === "LOADED" ? "LOAD"
                            : root.selectedModelLoadState === "NOT_LOADED" ? "IDLE" : "?"
                        font.pixelSize: 11
                        color: candidateLiveIndicator.modelStatusColor
                    }
                }
            }
        }

        Rectangle {
            id: treePane
            anchors.top: header.bottom
            anchors.bottom: footer.top
            anchors.left: parent.left
            width: root.sideWidth
            color: "transparent"

            GohuText {
                id: treeHeading
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.margins: 13
                text: "TREES // " + String(root.treeSlots.length).padStart(2, "0")
                font.pixelSize: 12
                color: Colors.cyan
            }
            Column {
                id: treeColumn
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: treeHeading.bottom
                anchors.topMargin: 14
                anchors.leftMargin: 9
                anchors.rightMargin: 9
                spacing: 7
                Repeater {
                    id: treeSelectorRepeater
                    model: root.treeSlots
                    DockButton {
                        id: treeRow
                        width: treeColumn.width
                        height: 59
                        open: index === root.selectedTreeIndex
                        // Three independent idle channels: identity sets the
                        // outline/name/border ink; icon glow illuminates only
                        // the image; spiritual glow illuminates name and button
                        // border/perimeter. Shared hover/open states still win.
                        readonly property color iconIdentityColor: modelData.identityColor
                        readonly property color iconIdleGlowColor: modelData.iconIdleGlowColor
                        readonly property color spiritualIdleGlowColor: modelData.spiritualIdleGlowColor
                        readonly property color resolvedIconGlowColor:
                            treeRow.open || treeRow.pressed || treeRow.hovered
                                ? treeRow.contentGlowColor : treeRow.iconIdleGlowColor
                        normalForegroundColor: iconIdentityColor
                        hoverForegroundColor: Colors.orange
                        pressedForegroundColor: Colors.magenta
                        normalDockGlowColor: spiritualIdleGlowColor
                        normalContentGlowColor: spiritualIdleGlowColor
                        // DockButton owns the two perimeter halos; separate
                        // text and icon samples avoid duplicate full-row glow.
                        contentGlowEnabled: false
                        // The original DockButton supplies fill, pointer,
                        // sampled glows and semantic state transitions. The
                        // local 1px ring is the only visible border ink.
                        // The corner accent is idle-only; energized states
                        // become solid orange or magenta like DockButton.
                        border.width: 0
                        Accessible.name: modelData.name + " Tree"
                        ForestCornerGradientBorder {
                            id: treeGradientBorder
                            anchors.fill: parent
                            baseColor: treeRow.foregroundColor
                            accentColor: treeRow.energized
                                ? treeRow.foregroundColor : modelData.gradientAccentColor
                            accentTopRight: modelData.gradientTopRight
                            z: 4
                        }
                        onLeftClicked: root.selectedTreeIndex = index

                        Item {
                            id: treeTitleRow
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.topMargin: 6
                            anchors.leftMargin: 9
                            anchors.rightMargin: 9
                            height: 26

                            Image {
                                id: treeGlyph
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                width: 26
                                height: 26
                                // Same vector silhouette in identity, hover,
                                // and open palettes: no overlay tint or font fallback.
                                source: Qt.resolvedUrl(
                                    treeRow.open || treeRow.pressed
                                    ? modelData.openIconPath
                                    : treeRow.hovered
                                      ? modelData.hoverIconPath : modelData.iconPath)
                                sourceSize: Qt.size(64, 64)
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                            }

                            TextHashGlow {
                                id: treeGlyphGlow
                                safeSource: treeGlyph
                                requestedVisible: root.menuOpen
                                foregroundColor: treeRow.foregroundColor
                                preferredGlowColor: treeRow.resolvedIconGlowColor
                                radius: 8
                                samples: 17
                                opacity: treeRow.contentGlowOpacity
                                z: -1
                            }

                            ForestGradientName {
                                id: treeName
                                anchors.left: treeGlyph.right
                                anchors.leftMargin: 6
                                anchors.right: parent.right
                                anchors.rightMargin: 20
                                anchors.verticalCenter: parent.verticalCenter
                                height: 26
                                text: modelData.name
                                pixelSize: 12
                                bold: true
                                baseColor: treeRow.foregroundColor
                                accentColor: treeRow.energized
                                    ? treeRow.foregroundColor : modelData.gradientAccentColor
                                accentTopRight: modelData.gradientTopRight
                            }
                            // Neutral until a separately approved lifecycle source exists.
                            PublicPreview.PublicSeasonIndicator {
                                objectName: "forestTreeSeasonIndicator"
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                width: 16
                                height: 16
                            }
                            TextHashGlow {
                                id: treeNameGlow
                                safeSource: treeName
                                requestedVisible: root.menuOpen
                                foregroundColor: treeRow.foregroundColor
                                preferredGlowColor: treeRow.contentGlowColor
                                radius: 7
                                samples: 13
                                opacity: treeRow.contentGlowOpacity
                                z: -1
                            }
                        }
                        // Role labels use the same measured, tree-specific
                        // idle gradient as the Tree name. Normal DockButton
                        // hover/open foreground replaces both colors, so
                        // selected roles stay solid magenta on yellow.
                        ForestGradientName {
                            id: treeRole
                            anchors.left: parent.left
                            anchors.leftMargin: 9
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 9
                            width: parent.width - 18
                            height: 12
                            text: modelData.role
                            pixelSize: 9
                            bold: false
                            baseColor: treeRow.foregroundColor
                            accentColor: treeRow.energized
                                ? treeRow.foregroundColor : modelData.gradientAccentColor
                            accentTopRight: modelData.gradientTopRight
                        }
                    }
                }
            }
            GohuText {
                anchors.left: parent.left
                anchors.leftMargin: 13
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 13
                text: "LEAVES // NOT CONNECTED"
                font.pixelSize: 9
                color: Colors.orange
                width: parent.width - 20
                wrapMode: Text.WordWrap
            }
            Rectangle {
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: 1
                color: Colors.green
            }
        }

        // Social ContactList's visual recipe, not its account/provider
        // implementation. This Forest-owned rail uses the same ListView +
        // NeonScrollBar family and stays empty until a trusted session host.
        ForestChatList {
            id: activeChatRail
            anchors.left: treePane.right
            anchors.top: header.bottom
            anchors.bottom: footer.top
            width: root.chatListWidth
            visible: width > 0
            hostConnected: root.chatHostTrusted
            sessions: root.activeChatSessions
            // Presentation key only; Forest Core must approve canonical Tree
            // scope before ever supplying protected session metadata.
            treeKey: root.activeTree.sessionKey
            treeName: root.activeTree.name
            inventoryStatus: localInventory.status
            discoveredModels: localInventory.modelCount
            selectedModel: root.selectedLocalModel
        }

        Item {
            id: chatPane
            objectName: "forestChatPane"
            anchors.left: activeChatRail.right
            anchors.right: parent.right
            anchors.top: header.bottom
            anchors.bottom: footer.top

            Item {
                id: chatHeadingRow
                objectName: "forestChatHeading"
                anchors.top: parent.top
                anchors.topMargin: 9
                anchors.left: parent.left
                anchors.leftMargin: 14
                anchors.right: parent.right
                anchors.rightMargin: 85
                height: 27

                Item {
                    id: chatTreeIconHost
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    width: 25
                    height: 25

                    Image {
                        id: activeChatTreeIcon
                        anchors.fill: parent
                        source: Qt.resolvedUrl(root.activeTree.iconPath)
                        sourceSize: Qt.size(64, 64)
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                    }
                    TextHashGlow {
                        safeSource: activeChatTreeIcon
                        requestedVisible: root.menuOpen
                        foregroundColor: root.activeTree.identityColor
                        preferredGlowColor: root.activeTree.iconIdleGlowColor
                        radius: 8
                        samples: 17
                        opacity: 0.82
                        z: -1
                    }
                }

                // The chat title is informational, not a selected button:
                // retain the Tree's idle identity/gradient while its button
                // can be open-magenta. The accent now spans the full
                // NAME // CHAT label, including the suffix, for every Tree.
                ForestGradientName {
                    id: chatHeading
                    anchors.left: chatTreeIconHost.right
                    anchors.leftMargin: 8
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    height: 27
                    text: root.activeTree.name + " // CHAT"
                    gradientText: root.activeTree.name + " // CHAT"
                    pixelSize: 15
                    bold: true
                    baseColor: root.activeTree.identityColor
                    accentColor: root.activeTree.gradientAccentColor
                    accentTopRight: root.activeTree.gradientTopRight
                }
                // The title keeps its independent Tree Spiritual Glow; it
                // does not inherit the active selector's magenta open state.
                TextHashGlow {
                    id: chatHeadingGlow
                    safeSource: chatHeading
                    requestedVisible: root.menuOpen
                    foregroundColor: chatHeading.baseColor
                    preferredGlowColor: root.activeTree.spiritualIdleGlowColor
                    radius: 7
                    samples: 13
                    opacity: 0.82
                    z: -1
                }
            }
            // Explicit local public preview, never a host/session request.
            ActionButton {
                id: publicPreviewButton
                objectName: "forestPublicPreviewButton"
                anchors.right: parent.right
                anchors.rightMargin: 13
                anchors.top: parent.top
                anchors.topMargin: 10
                width: 66
                height: 24
                radius: 0
                label: root.fixtureOnly ? "SAMPLE" : "PREVIEW"
                labelPixelSize: 10
                accentColor: Colors.orange
                selected: publicPreviewGate.active
                available: publicPreviewGate.eligible && !root.localViewWanted
                interactive: publicPreviewGate.eligible && !root.localViewWanted
                acceptedButtons: Qt.LeftButton
                Accessible.name: publicPreviewGate.active
                    ? "Close public conversation preview"
                    : "Open public conversation preview"
                Accessible.description: "Fixed public CHERRY example; no model or session execution."
                onLeftClicked: publicPreviewGate.togglePreview()
            }
            Rectangle {
                id: chatDivider
                anchors.top: chatHeadingRow.bottom
                anchors.topMargin: 8
                anchors.left: parent.left
                anchors.right: parent.right
                height: 1
                color: Colors.green
            }

            // The prompt-adjacent flower button owns this selector. The popup
            // stays inside Forest's input mask and never opens another window.
            MouseArea {
                id: dismissModelPopup
                anchors.fill: parent
                visible: root.modelPopupOpen
                z: 20
                onClicked: root.modelPopupOpen = false
            }

            Rectangle {
                id: modelPopup
                objectName: "forestModelPopup"
                visible: root.modelPopupOpen
                z: 30
                anchors.right: promptRow.right
                anchors.bottom: promptRow.top
                anchors.bottomMargin: 6
                width: Math.min(390, chatPane.width - 24)
                // Compact stages retain a scrollable list without covering
                // the Forest header or escaping the 340px viewport.
                height: Math.max(120, Math.min(360, promptRow.y - 42))
                color: Colors.black
                border.width: 1
                border.color: Colors.magenta
                // The ListView clips its own content. Keep this outer popup
                // unclipped so the shared red CloseButton halos remain intact.
                clip: false

                Item {
                    id: popupHeader
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    height: 33

                    GohuText {
                        anchors.left: parent.left
                        anchors.leftMargin: 9
                        anchors.right: preferenceSaveButton.left
                        anchors.rightMargin: 4
                        anchors.verticalCenter: parent.verticalCenter
                        text: "FOREST // MODELS"
                        color: Colors.magenta
                        font.pixelSize: 12
                        elide: Text.ElideRight
                    }

                    Rectangle {
                        id: preferenceSaveButton
                        anchors.right: scanAllButton.left
                        anchors.rightMargin: 4
                        anchors.verticalCenter: parent.verticalCenter
                        width: 49
                        height: 23
                        color: Colors.dark
                        border.width: 1
                        border.color: preferenceStore.status === "FAILED" ? Colors.red
                            : root.preferenceDirty ? Colors.yellow : Colors.cyan
                        Accessible.name: preferenceStore.status === "READY"
                            ? "Save all five Trees' local equipment and reasoning preferences"
                            : "Load saved preferences, replacing current local choices"
                        GohuText {
                            anchors.centerIn: parent
                            text: root.fixtureOnly ? "OFF"
                                : preferenceStore.busy ? "..."
                                : preferenceStore.status !== "READY" ? "LOAD"
                                : root.preferenceDirty ? "SAVE"
                                : preferenceStore.committed.revision > 0 ? "SAVED" : "DEFAULT"
                            font.pixelSize: 8
                            color: preferenceSaveButton.border.color
                        }
                        MouseArea {
                            anchors.fill: parent
                            enabled: !root.fixtureOnly && !preferenceStore.busy
                                && (preferenceStore.status !== "READY" || root.preferenceDirty)
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: root.saveModelPreferences()
                        }
                    }
                    Rectangle {
                        id: scanAllButton
                        anchors.right: closeModelPopupButton.left
                        anchors.rightMargin: 5
                        anchors.verticalCenter: parent.verticalCenter
                        width: 66
                        height: 23
                        color: Colors.dark
                        border.width: 1
                        border.color: Colors.cyan
                        Accessible.name: "Scan local Ollama models, read-only"
                        GohuText {
                            anchors.centerIn: parent
                            text: root.fixtureOnly ? "SCAN OFF"
                                : localInventory.scanning || modelResidency.scanning ? "..." : "SCAN ALL"
                            color: Colors.cyan
                            font.pixelSize: 9
                        }
                        MouseArea {
                            anchors.fill: parent
                            enabled: !localInventory.scanning && !modelResidency.scanning && !root.fixtureOnly
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: {
                                root.lastScannedModel = "";
                                root.lastModelScanResult = "";
                                root.refreshLocalModelEvidence();
                            }
                        }
                    }
                    // Reuse the ordinary red CloseButton contract:
                    // U+00D7, red border/foreground/glow, yellow hover,
                    // 17:16 ratio, and guarded ActionButton illumination.
                    CrossCloseButton {
                        id: closeModelPopupButton
                        anchors.right: parent.right
                        anchors.rightMargin: 6
                        anchors.verticalCenter: parent.verticalCenter
                        width: 24
                        Accessible.name: "Close Forest model selector"
                        onCloseRequested: root.modelPopupOpen = false
                    }
                }

                GohuText {
                    id: popupProviderStatus
                    anchors.top: popupHeader.bottom
                    anchors.left: parent.left
                    anchors.leftMargin: 9
                    anchors.right: parent.right
                    anchors.rightMargin: 9
                    height: 19
                    font.pixelSize: 9
                    elide: Text.ElideRight
                    color: modelResidency.status === "STALE" ? Colors.orange
                        : localInventory.status === "REACHABLE" ? Colors.green : Colors.orange
                    text: modelResidency.status === "STALE"
                            ? "P0 STALE // SCAN AGAIN (LAST " + modelResidency.lastObservedLocalTime + ")"
                        : modelResidency.status === "OBSERVED"
                            ? "P0 CHECKED " + modelResidency.lastObservedLocalTime
                                + " // OLLAMA " + localInventory.modelCount + " DISCOVERED"
                        : localInventory.scanning || modelResidency.scanning
                            ? "OLLAMA // SCANNING"
                        : localInventory.status === "REACHABLE"
                            ? "OLLAMA // " + localInventory.modelCount + " DISCOVERED"
                        : localInventory.status === "NOT_CHECKED"
                            ? "OLLAMA // NOT CHECKED"
                        : "OLLAMA // NOT CONNECTED"
                }

                // Local equipment and Model Form, deliberately independent
                // of the Coffee Bar, P0 residency and actual model execution.
                Rectangle {
                    id: modelEquipmentPanel
                    anchors.top: popupProviderStatus.bottom
                    anchors.topMargin: 2
                    anchors.left: parent.left
                    anchors.leftMargin: 7
                    anchors.right: parent.right
                    anchors.rightMargin: 7
                    height: modelPopup.height >= 190 ? 62 : 24
                    color: Colors.dark
                    border.width: 1
                    border.color: Colors.magenta

                    Row {
                        id: modelFormRow
                        anchors.top: parent.top
                        anchors.topMargin: 2
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: 3
                        anchors.rightMargin: 3
                        height: 20
                        spacing: 3
                        Repeater {
                            model: ["SMALL", "AUTO", "BIG"]
                            delegate: Rectangle {
                                required property string modelData
                                width: (modelFormRow.width - 6) / 3
                                height: modelFormRow.height
                                color: root.selectedModelForm === modelData ? Colors.yellow : Colors.black
                                border.width: 1
                                border.color: root.selectedModelForm === modelData ? Colors.magenta : Colors.cyan
                                Accessible.name: "Model form " + modelData
                                    + (modelData === "AUTO" ? ", routing not connected" : ", local selection")
                                GohuText {
                                    anchors.centerIn: parent
                                    text: parent.modelData
                                    color: root.selectedModelForm === parent.modelData ? Colors.magenta : Colors.cyan
                                    font.pixelSize: 9
                                }
                                MouseArea {
                                    id: formPointer
                                    objectName: "forestModelForm-" + parent.modelData
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    property var gestureLatch: GestureLatch.createTargetLatch()
                                    property var gestureTicket: null

                                    function formTarget() {
                                        return root.menuOpen && root.visible && root.modelPopupOpen
                                            && visible && enabled && !preferenceStore.busy
                                            && root.selectedTreeIndex >= 0
                                            && root.selectedTreeIndex < root.selectedTreeEquipment.length
                                            ? "tree-" + root.selectedTreeIndex : "";
                                    }
                                    function invalidateFormGesture() {
                                        if (gestureLatch)
                                            gestureLatch.clear();
                                        gestureTicket = null;
                                    }
                                    function beginFormGesture() {
                                        const target = formTarget();
                                        gestureLatch.observe(target);
                                        gestureTicket = gestureLatch.begin(target);
                                    }
                                    function commitFormGesture() {
                                        const ticket = gestureTicket;
                                        gestureTicket = null;
                                        if (gestureLatch.finish(ticket, formTarget()))
                                            return root.chooseModelForm(parent.modelData);
                                        return false;
                                    }
                                    function cancelFormGesture(ticket) {
                                        if (gestureLatch.cancel(ticket) && gestureTicket === ticket)
                                            gestureTicket = null;
                                    }
                                    // Observe every owner transition, not just a changed form
                                    // or final index. A -> B -> A must not revive a click.
                                    onVisibleChanged: invalidateFormGesture()
                                    onEnabledChanged: invalidateFormGesture()
                                    Connections {
                                        target: root
                                        function onSelectedTreeIndexChanged() { formPointer.invalidateFormGesture(); }
                                        function onSelectedTreeEquipmentChanged() { formPointer.invalidateFormGesture(); }
                                        function onSelectedTreeReasoningStepsChanged() { formPointer.invalidateFormGesture(); }
                                        function onMenuOpenChanged() { formPointer.invalidateFormGesture(); }
                                        function onModelPopupOpenChanged() { formPointer.invalidateFormGesture(); }
                                        function onVisibleChanged() { formPointer.invalidateFormGesture(); }
                                    }
                                    Connections {
                                        target: preferenceStore
                                        function onBusyChanged() { formPointer.invalidateFormGesture(); }
                                        function onCommittedChanged() { formPointer.invalidateFormGesture(); }
                                    }
                                    onPressed: beginFormGesture()
                                    onCanceled: invalidateFormGesture()
                                    onClicked: commitFormGesture()
                                    onReleased: {
                                        // clicked follows released for a valid click.
                                        // Retire a release without click after delivery;
                                        // the captured ticket cannot cancel a newer press.
                                        const released = gestureTicket;
                                        Qt.callLater(function() {
                                            formPointer.cancelFormGesture(released);
                                        });
                                    }
                                }
                            }
                        }
                    }
                    Column {
                        anchors.top: modelFormRow.bottom
                        anchors.topMargin: 1
                        anchors.left: modelFormRow.left
                        anchors.right: modelFormRow.right
                        visible: modelEquipmentPanel.height >= 62
                        spacing: 1
                        Repeater {
                            model: ["small", "big"]
                            delegate: Item {
                                required property string modelData
                                width: modelFormRow.width
                                height: 18
                                readonly property string assignedName: root.selectedEquipment
                                    ? String(root.selectedEquipment[modelData] || "") : ""
                                GohuText {
                                    anchors.left: parent.left
                                    anchors.right: clearEquipmentButton.left
                                    anchors.rightMargin: 4
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: parent.modelData.toUpperCase() + " // " +
                                        ModelFormPolicy.slotLabel(root.selectedEquipment, parent.modelData,
                                            localInventory.status, localInventory.models)
                                    textFormat: Text.PlainText
                                    elide: Text.ElideRight
                                    font.pixelSize: 9
                                    color: parent.assignedName ? Colors.cyan : Colors.orange
                                }
                                Rectangle {
                                    id: clearEquipmentButton
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 19
                                    height: 16
                                    color: Colors.black
                                    border.width: 1
                                    border.color: parent.assignedName ? Colors.red : Colors.dark
                                    Accessible.name: "Clear " + parent.modelData + " model slot"
                                    GohuText {
                                        anchors.centerIn: parent
                                        text: "×"
                                        color: parent.parent.assignedName ? Colors.red : Colors.dark
                                        font.pixelSize: 10
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        enabled: clearEquipmentButton.parent.assignedName !== ""
                                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                        onClicked: root.clearLocalModel(clearEquipmentButton.parent.modelData)
                                    }
                                }
                            }
                        }
                    }
                }

                // Read-only profile from the SAME P0 observation as the
                // header LOAD/IDLE badge; never perform a second model probe.
                // Compact popup stages reserve list height over decoration.
                Rectangle {
                    id: selectedModelProfilePanel
                    anchors.top: modelEquipmentPanel.bottom
                    anchors.topMargin: 2
                    anchors.left: parent.left
                    anchors.leftMargin: 7
                    anchors.right: parent.right
                    anchors.rightMargin: modelFormSlider.visible ? 53 : 7
                    height: modelPopup.height >= 340 ? 48 : 0
                    visible: height > 0
                    color: Colors.dark
                    border.width: 1
                    border.color: Colors.cyan
                    Accessible.name: "Last observed Ollama P0 model profile, not verified GPU execution or permission"
                    GohuText {
                        anchors.top: parent.top
                        anchors.topMargin: 7
                        anchors.left: parent.left
                        anchors.leftMargin: 7
                        anchors.right: parent.right
                        anchors.rightMargin: 7
                        text: root.selectedLocalModel
                            ? "PROFILE // " + root.selectedLocalModel
                            : root.selectedModelForm === "AUTO"
                                ? "PROFILE // AUTO ROUTER NOT CONNECTED"
                                : "PROFILE // NO DISCOVERED " + root.selectedModelForm + " MODEL"
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        color: Colors.magenta
                        font.pixelSize: 10
                    }
                    GohuText {
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 7
                        anchors.left: parent.left
                        anchors.leftMargin: 7
                        anchors.right: parent.right
                        anchors.rightMargin: 7
                        text: root.selectedModelProfile.state === "LOADED"
                            ? ("SIZE " + root.selectedModelProfile.sizeMiB
                                + " MiB / VRAM REP " + root.selectedModelProfile.vramMiB
                                + " MiB / CTX REP " + root.selectedModelProfile.context)
                            : root.selectedModelProfile.state === "NOT_LOADED"
                                ? "NOT LOADED // NO RESIDENT METRICS"
                                : "P0 STATUS UNKNOWN // SCAN TO UPDATE"
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        font.pixelSize: 9
                        color: Colors.cyan
                    }
                }

                ListView {
                    id: modelList
                    visible: !root.autoPreviewOpen && !root.benchmarkReportsOpen
                    anchors.top: selectedModelProfilePanel.bottom
                    anchors.topMargin: selectedModelProfilePanel.visible ? 3 : 2
                    anchors.bottom: popupFoot.top
                    anchors.bottomMargin: 3
                    anchors.left: parent.left
                    anchors.leftMargin: 7
                    anchors.right: parent.right
                    anchors.rightMargin: modelFormSlider.visible ? 53 : 7
                    clip: true
                    spacing: 5
                    boundsBehavior: Flickable.StopAtBounds
                    model: localInventory.status === "REACHABLE"
                        ? localInventory.models : []
                    delegate: Rectangle {
                        id: modelEntry
                        property string modelName: String(modelData.name || "")
                        readonly property var diskProfile:
                            InventoryPolicy.diskProfile(root.modelDiskComparison, modelName)
                        readonly property var contextProfile: ResidencyPolicy.modelProfile(
                            modelResidency.status, modelResidency.records, modelName)
                        width: modelList.width
                        height: 82
                        color: root.selectedLocalModel === modelName ? Colors.dark : Colors.black
                        border.width: 1
                        border.color: root.selectedLocalModel === modelName ? Colors.magenta : Colors.cyan

                        GohuText {
                            anchors.left: parent.left
                            anchors.leftMargin: 7
                            anchors.top: parent.top
                            anchors.topMargin: 7
                            anchors.right: equipSmallButton.left
                            anchors.rightMargin: 5
                            font.pixelSize: 11
                            font.bold: root.selectedLocalModel === modelEntry.modelName
                            color: root.selectedLocalModel === modelEntry.modelName ? Colors.magenta : Colors.white
                            text: modelEntry.modelName
                            elide: Text.ElideRight
                        }

                        Rectangle {
                            id: equipSmallButton
                            anchors.right: equipBigButton.left
                            anchors.rightMargin: 4
                            anchors.top: parent.top
                            anchors.topMargin: 4
                            width: 43
                            height: 23
                            readonly property bool equipped: root.selectedEquipment
                                && root.selectedEquipment.small === modelEntry.modelName
                            color: equipped ? Colors.yellow : Colors.black
                            border.width: 1
                            border.color: Colors.magenta
                            Accessible.name: "Equip " + modelEntry.modelName + " in Small slot"
                            GohuText {
                                anchors.centerIn: parent
                                text: "SMALL"
                                font.pixelSize: 9
                                color: Colors.magenta
                            }
                            MouseArea {
                                anchors.fill: parent
                                enabled: !localInventory.scanning
                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: root.equipLocalModel("small", modelEntry.modelName)
                            }
                        }
                        Rectangle {
                            id: equipBigButton
                            anchors.right: scanModelButton.left
                            anchors.rightMargin: 4
                            anchors.top: parent.top
                            anchors.topMargin: 4
                            width: 32
                            height: 23
                            readonly property bool equipped: root.selectedEquipment
                                && root.selectedEquipment.big === modelEntry.modelName
                            color: equipped ? Colors.yellow : Colors.black
                            border.width: 1
                            border.color: Colors.magenta
                            Accessible.name: "Equip " + modelEntry.modelName + " in Big slot"
                            GohuText {
                                anchors.centerIn: parent
                                text: "BIG"
                                font.pixelSize: 9
                                color: Colors.magenta
                            }
                            MouseArea {
                                anchors.fill: parent
                                enabled: !localInventory.scanning
                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: root.equipLocalModel("big", modelEntry.modelName)
                            }
                        }
                        Rectangle {
                            id: scanModelButton
                            anchors.right: parent.right
                            anchors.rightMargin: 5
                            anchors.top: parent.top
                            anchors.topMargin: 4
                            width: 45
                            height: 23
                            color: Colors.black
                            border.width: 1
                            border.color: Colors.cyan
                            Accessible.name: "Recheck Ollama inventory for " + modelEntry.modelName
                            GohuText {
                                anchors.centerIn: parent
                                text: "SCAN"
                                font.pixelSize: 9
                                color: Colors.cyan
                            }
                            MouseArea {
                                anchors.fill: parent
                                enabled: !localInventory.scanning && !modelResidency.scanning
                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: root.scanModel(modelEntry.modelName)
                            }
                        }

                        // Reported artifact size, normalized to the largest listed model.
                        // This is not intelligence, unique disk consumption, or VRAM.
                        GohuText {
                            id: diskSizeLabel
                            anchors.left: parent.left
                            anchors.leftMargin: 7
                            anchors.right: parent.right
                            anchors.rightMargin: 7
                            anchors.top: parent.top
                            anchors.topMargin: 29
                            height: 12
                            text: "DISK REP // " + modelEntry.diskProfile.label
                                + (modelEntry.diskProfile.comparable ? " / REL MAX" : "")
                                + " / CTX REP " + modelEntry.contextProfile.context
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            font.pixelSize: 9
                            color: Colors.cyan
                        }
                        Rectangle {
                            id: diskSizeTrack
                            anchors.left: diskSizeLabel.left
                            anchors.right: diskSizeLabel.right
                            anchors.top: diskSizeLabel.bottom
                            anchors.topMargin: 2
                            height: 5
                            color: Colors.dark
                            border.width: 1
                            border.color: Colors.cyan
                            Accessible.name: "Provider-reported artifact size relative to largest listed model, not intelligence"
                            Rectangle {
                                anchors.left: parent.left
                                anchors.leftMargin: 1
                                anchors.top: parent.top
                                anchors.topMargin: 1
                                height: Math.max(0, parent.height - 2)
                                width: Math.max(0, parent.width - 2) * modelEntry.diskProfile.ratio
                                visible: modelEntry.diskProfile.comparable
                                color: Colors.cyan
                            }
                        }

                        // Three distinct evidence classes. B0 only establishes
                        // discovery. Live execution and B4 permission cannot
                        // be inferred from the installed model list.
                        Row {
                            id: modelStatusBar
                            anchors.left: parent.left
                            anchors.leftMargin: 7
                            anchors.right: parent.right
                            anchors.rightMargin: 7
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 8
                            height: 22
                            spacing: 3
                            Rectangle {
                                width: (modelStatusBar.width - 6) / 3
                                height: parent.height
                                color: Colors.dark
                                border.width: 1
                                border.color: Colors.green
                                GohuText {
                                    anchors.centerIn: parent
                                    text: "FOUND"
                                    font.pixelSize: 9
                                    color: Colors.green
                                }
                            }
                            Rectangle {
                                width: (modelStatusBar.width - 6) / 3
                                height: parent.height
                                readonly property string observedState:
                                    ResidencyPolicy.modelState(
                                        modelResidency.status,
                                        modelResidency.models, modelEntry.modelName)
                                readonly property color observedColor:
                                    observedState === "LOADED" ? Colors.green
                                    : observedState === "NOT_LOADED"
                                        ? Colors.orange : Colors.cyan
                                color: Colors.dark
                                border.width: 1
                                border.color: observedColor
                                GohuText {
                                    anchors.centerIn: parent
                                    text: parent.observedState === "LOADED" ? "LOADED"
                                        : parent.observedState === "NOT_LOADED" ? "IDLE"
                                        : "LIVE ?"
                                    font.pixelSize: 9
                                    color: parent.observedColor
                                }
                            }
                            Rectangle {
                                width: (modelStatusBar.width - 6) / 3
                                height: parent.height
                                color: Colors.dark
                                border.width: 1
                                border.color: Colors.cyan
                                GohuText {
                                    anchors.centerIn: parent
                                    text: "ACCESS ?"
                                    font.pixelSize: 9
                                    color: Colors.cyan
                                }
                            }
                        }
                    }
                }

                // The standard vertical SelectorSlider shares the existing
                // Model Form preference with the direct buttons above. Keep
                // those buttons available when the compact panel hides the rail.
                SelectorSlider {
                    id: modelFormSlider
                    objectName: "forestModelFormSlider"
                    anchors.right: parent.right
                    anchors.rightMargin: 7
                    anchors.top: modelEquipmentPanel.bottom
                    anchors.topMargin: 2
                    anchors.bottom: popupFoot.top
                    anchors.bottomMargin: 3
                    width: 40
                    // The shared 52px thumb needs genuine travel after its
                    // fixed 38px top and 26px bottom ruler insets.
                    visible: root.modelPopupOpen && modelPopup.width >= 320
                        && modelPopup.height >= 320
                    selectorProfile: "index"
                    indexInteraction: "preview-release"
                    count: 3
                    optionLabels: ["BIG", "AUTO", "SMALL"]
                    currentIndex: root.selectedModelForm === "BIG" ? 0
                        : root.selectedModelForm === "SMALL" ? 2 : 1
                    showIndexReadout: false
                    accentColor: root.activeTree.identityColor
                    handleColor: root.activeTree.identityColor
                    handleGradientEnabled: true
                    handleGradientBaseColor: root.activeTree.identityColor
                    handleGradientAccentColor: root.activeTree.gradientAccentColor
                    handleGradientTopRight: root.activeTree.gradientTopRight
                    handleGlowColor: root.activeTree.spiritualIdleGlowColor
                    activityGlowColor: root.activeTree.iconIdleGlowColor
                    enabledSlider: root.menuOpen && root.modelPopupOpen && visible
                        && root.visible && !preferenceStore.busy
                    Accessible.name: "Forest model form, Big, Auto or Small"
                    Accessible.description: "Local model selection only. Auto routing is not connected."
                    onVisibleChanged: {
                        if (!visible)
                            cancelIndexPreview();
                    }
                    // Existing preview-release cancellation seam. Observe
                    // withdrawal immediately even if the same index returns.
                    // Do not cancel on our own synchronous equipment echo;
                    // same-index external equipment replacement still needs
                    // the coordinated gesture-origin / owner revision seam.
                    onEnabledSliderChanged: {
                        if (!enabledSlider)
                            cancelIndexPreview();
                    }
                    Connections {
                        target: root
                        function onSelectedTreeIndexChanged() { modelFormSlider.cancelIndexPreview(); }
                        function onMenuOpenChanged() { modelFormSlider.cancelIndexPreview(); }
                        function onModelPopupOpenChanged() { modelFormSlider.cancelIndexPreview(); }
                        function onVisibleChanged() { modelFormSlider.cancelIndexPreview(); }
                    }
                    Connections {
                        target: preferenceStore
                        function onBusyChanged() { modelFormSlider.cancelIndexPreview(); }
                        function onCommittedChanged() { modelFormSlider.cancelIndexPreview(); }
                    }
                    onIndexRequested: function(index) {
                        if (enabledSlider && Number.isInteger(index) && index >= 0 && index < 3)
                            root.chooseModelForm(optionLabels[index]);
                    }
                    GohuText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top
                        anchors.topMargin: 8
                        text: "FORM"
                        font.pixelSize: 8
                        color: modelFormSlider.accentColor
                    }
                    GohuText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 8
                        text: root.selectedModelForm
                        font.pixelSize: 9
                        color: modelFormSlider.accentColor
                    }
                }

                GohuText {
                    visible: !root.autoPreviewOpen && !root.benchmarkReportsOpen && localInventory.modelCount === 0
                    anchors.centerIn: modelList
                    width: modelList.width - 12
                    text: root.fixtureOnly ? "FIXTURE // NO MODEL SCAN"
                        : localInventory.scanning ? "SCANNING INVENTORY"
                        : localInventory.status === "NOT_CHECKED" ? "PRESS SCAN ALL"
                        : localInventory.status === "REACHABLE" ? "NO MODELS FOUND"
                        : "OLLAMA NOT CONNECTED"
                    color: Colors.orange
                    font.pixelSize: 10
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                }

                ForestAutoPolicyPreview {
                    id: autoPreview
                    visible: root.modelPopupOpen && root.autoPreviewOpen && !root.fixtureOnly
                    anchors.fill: modelList
                    equipment: root.selectedEquipment
                    inventoryStatus: localInventory.status
                    inventoryModels: localInventory.models
                }
                Rectangle {
                    id: autoPreviewButton
                    enabled: !root.fixtureOnly
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 4
                    width: 88
                    height: 17
                    color: root.autoPreviewOpen ? Colors.yellow : Colors.dark
                    border.width: 1
                    border.color: Colors.magenta
                    Accessible.name: "Toggle offline AUTO policy example preview"
                    GohuText {
                        anchors.centerIn: parent
                        text: root.autoPreviewOpen ? "MODELS" : "AUTO PREVIEW"
                        color: Colors.magenta
                        font.pixelSize: 8
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.autoPreviewOpen = !root.autoPreviewOpen
                    }
                }
                ForestBenchmarkReportView {
                    id: benchmarkReportView
                    visible: root.modelPopupOpen && root.benchmarkReportsOpen && !root.fixtureOnly
                    anchors.fill: modelList
                }
                Rectangle {
                    id: benchmarkReportsButton
                    enabled: !root.fixtureOnly
                    anchors.right: autoPreviewButton.left
                    anchors.rightMargin: 4
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 4
                    width: 55
                    height: 17
                    color: root.benchmarkReportsOpen ? Colors.yellow : Colors.dark
                    border.width: 1
                    border.color: Colors.cyan
                    Accessible.name: "Toggle imported benchmark report comparison"
                    GohuText {
                        anchors.centerIn: parent
                        text: root.benchmarkReportsOpen ? "MODELS" : "BENCH"
                        color: root.benchmarkReportsOpen ? Colors.magenta : Colors.cyan
                        font.pixelSize: 8
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.benchmarkReportsOpen = !root.benchmarkReportsOpen
                    }
                }
                GohuText {
                    id: popupFoot
                    anchors.left: parent.left
                    anchors.leftMargin: 8
                    anchors.right: benchmarkReportsButton.left
                    anchors.rightMargin: 4
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 4
                    height: 17
                    color: root.lastScannedModel ? Colors.cyan : Colors.orange
                    font.pixelSize: 9
                    elide: Text.ElideRight
                    text: root.benchmarkReportsOpen ? "IMPORTED REPORTS // UNVERIFIED"
                        : root.autoPreviewOpen ? "EXAMPLE ONLY // NOT ROUTED"
                        : root.lastScannedModel
                            ? "SCAN // " + root.lastScannedModel + " // " + root.lastModelScanResult
                            : "SCAN = OLLAMA INVENTORY + P0 RESIDENCY // ACCESS UNVERIFIED"
                }
            }
            // Compact empty-session state remains below the chat heading.
            // The selector lives in its own overlay and cannot cover the prompt.
            Item {
                id: sessionPreview
                objectName: "forestSessionPreview"
                anchors.top: chatDivider.bottom
                anchors.topMargin: 12
                anchors.bottom: promptRow.top
                anchors.bottomMargin: 8
                anchors.left: parent.left
                // Labels now live in the slider's bottom readout.
                // The compact coffee button reserves only the rail column.
                anchors.right: reasoningRailHost.left
                anchors.rightMargin: 8
                clip: true

                // Measured viewport, not chassis size or a claimed host grant.
                PublicPreview.PublicPreviewGate {
                    id: publicPreviewGate
                    menuOpen: root.menuOpen && root.visible
                    treeKey: root.activeTree ? root.activeTree.sessionKey : ""
                    chatHostTrusted: root.chatHostTrusted
                    activeSessionCount: Array.isArray(root.activeChatSessions)
                        ? root.activeChatSessions.length : -1
                    viewportUsable: sessionPreview.width >= 300
                        && sessionPreview.height >= 160
                }

                Loader {
                    id: publicPreviewLoader
                    objectName: "forestPublicPreviewLoader"
                    anchors.fill: parent
                    active: publicPreviewGate.active || root.localViewWanted
                    visible: active && status === Loader.Ready
                    enabled: visible
                    sourceComponent: root.localViewWanted ? localConversationComponent : publicPreviewComponent
                    onLoaded: if (root.localViewWanted) Qt.callLater(root.synchronizeLocalRequestView)
                    onStatusChanged: {
                        if (status === Loader.Error) {
                            root.retireLocalRequestView();
                            publicPreviewGate.dismissPreview();
                        }
                    }
                }

                Component {
                    id: publicPreviewComponent
                    PublicPreview.PublicConversationFixture {
                        developmentDemoMode: root.fixtureOnly
                    }
                }

                // Mutually exclusive with the existing public preview, in
                // the SAME Loader and conversation footprint. No composer.
                Component {
                    id: localConversationComponent
                    Item {
                        property alias localConversationFeed: localFeed
                        GohuText {
                            id: localStatus
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: 20
                            text: "LOCAL // " + root.localRequestState.status
                            textFormat: Text.PlainText
                            font.pixelSize: 10
                            color: Colors.orange
                            elide: Text.ElideRight
                        }
                        ConversationFeed {
                            id: localFeed
                            objectName: "forestRealLocalFeed"
                            anchors.top: localStatus.bottom
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            conversation: ({id:"forest-local-"+root.localViewEpoch,
                                displayNameInProfile:root.activeTree.name})
                            scopeId: "forest-local-" + root.localViewEpoch
                            showHeader: false
                            showComposer: false
                            sendEnabled: false
                            richMessageActions: false
                            messageTextFormat: Text.PlainText
                            streamingTailEnabled: true
                            emptyConversationLabel: "LOCAL // NO RESPONSE YET"
                        }
                    }
                }

                Column {
                    objectName: "forestEmptySessionPlaceholder"
                    visible: !publicPreviewLoader.visible
                    anchors.centerIn: parent
                    width: Math.max(120, parent.width - 30)
                    spacing: root.frameHeight >= 540 ? 8 : 4
                    GohuText {
                        width: parent.width
                        text: root.chatHostTrusted ? "CHAT COVERAGE UNKNOWN" : "CHAT HOST OFFLINE"
                        textFormat: Text.PlainText
                        color: Colors.white
                        font.pixelSize: 15
                        wrapMode: Text.WordWrap
                        horizontalAlignment: Text.AlignHCenter
                    }
                    GohuText {
                        width: parent.width
                        // B0 inventory is independent of a qualified chat host.
                        text: localInventory.status === "REACHABLE"
                            ? "OLLAMA INVENTORY // READY"
                            : localInventory.status === "CHECKING"
                                ? "OLLAMA INVENTORY // SCANNING"
                                : localInventory.status === "NOT_CHECKED"
                                    ? "OLLAMA INVENTORY // NOT SCANNED"
                                    : "OLLAMA INVENTORY // UNAVAILABLE"
                        textFormat: Text.PlainText
                        color: Colors.orange
                        font.pixelSize: 10
                        wrapMode: Text.WordWrap
                        horizontalAlignment: Text.AlignHCenter
                    }
                    GohuText {
                        // Keep explanatory detail in taller stages. This does
                        // not hide any active chat or personal conversation.
                        visible: root.frameHeight >= 540
                        width: parent.width
                        text: root.fixtureOnly ? "SAMPLE THEN TEST // FIXED PROMPT"
                            : "LOCAL DRAFT ONLY // SEND LOCKED"
                        textFormat: Text.PlainText
                        color: Colors.cyan
                        font.pixelSize: 10
                        wrapMode: Text.WordWrap
                        horizontalAlignment: Text.AlignHCenter
                    }
                }
            }
            // One coffee ActionButton owns both compact and expanded
            // states. The expanded slider fills the SAME rail host:
            // its reserved 38px top header IS the red coffee close cap,
            // not a separate button floating above the bar.
            Item {
                id: reasoningRailHost
                objectName: "forestReasoningRail"
                z: 12
                enabled: root.menuOpen
                anchors.top: chatDivider.bottom
                anchors.topMargin: 7
                anchors.bottom: promptRow.bottom
                anchors.right: parent.right
                anchors.rightMargin: 7
                width: 46

                ActionButton {
                    id: reasoningCoffeeButton
                    objectName: "forestReasoningCoffee"
                    // Inset the red close state INSIDE the slider's own
                    // 40px frame/38px top cap. The surround is part of the
                    // existing SelectorSlider, not another floating row.
                    x: root.reasoningRailExpanded ? 4 : 0
                    y: root.reasoningRailExpanded
                       ? 4 : Math.max(0, parent.height - height)
                    width: root.reasoningRailExpanded ? 32 : 40
                    height: root.reasoningRailExpanded ? 30 : 40
                    z: 40
                    radius: 0
                    acceptedButtons: Qt.LeftButton
                    available: root.menuOpen
                    interactive: root.menuOpen
                    Accessible.name: root.reasoningRailExpanded
                        ? "Close Forest reasoning slider"
                        : "Open Forest reasoning slider"
                    Accessible.description:
                        "Coffee control expands or collapses the four-step local reasoning selector."
                    onLeftClicked: {
                        if (root.menuOpen)
                            root.reasoningRailExpanded = !root.reasoningRailExpanded;
                    }

                    // Compact: Tree gradient + spiritual halo. Expanded:
                    // standard close identity (red border/glyph/glow on
                    // black, yellow hover, red pressed fill). The same
                    // coffee and white stars stay present throughout.
                    accentColor: root.reasoningRailExpanded
                        ? Colors.red : root.activeTree.identityColor
                    idleFillColor: Colors.black
                    hoverFillColor: Colors.yellow
                    pressedFillColor: root.reasoningRailExpanded
                        ? Colors.red : Colors.magenta
                    idleForegroundColor: accentColor
                    hoverForegroundColor: root.reasoningRailExpanded
                        ? Colors.red : root.activeTree.gradientAccentColor
                    pressedForegroundColor: Colors.black
                    idleBorderColor: accentColor
                    hoverBorderColor: root.reasoningRailExpanded
                        ? Colors.red : root.activeTree.gradientAccentColor
                    pressedBorderColor: root.reasoningRailExpanded
                        ? Colors.black : Colors.magenta
                    // One sampled glow for the complete cup + ornament
                    // cluster, in the active Tree's native icon-glow color.
                    // This stays consistent in compact and red-close modes.
                    idleContentGlowColor: root.activeTree.iconIdleGlowColor
                    hoverContentGlowColor: root.activeTree.iconIdleGlowColor
                    pressedContentGlowColor: root.activeTree.iconIdleGlowColor
                    idleSoftGlowColor: root.reasoningRailExpanded
                        ? Colors.red : root.activeTree.spiritualIdleGlowColor
                    hoverSoftGlowColor: root.reasoningRailExpanded
                        ? Colors.red : root.activeTree.gradientAccentColor
                    pressedSoftGlowColor: root.reasoningRailExpanded
                        ? Colors.red : Colors.magenta
                    softGlowEnabled: true
                    wideGlowEnabled: root.reasoningRailExpanded
                    idleWideGlowColor: Colors.red
                    hoverWideGlowColor: root.reasoningRailExpanded
                        ? Colors.red : root.activeTree.gradientAccentColor
                    pressedWideGlowColor: Colors.red
                    // Source the ActionButton's *stable anchored* content
                    // host rather than the nested OpacityMask cup. Directly
                    // sampling the moving cup could leave a second-looking
                    // red ghost when the close cap animates/resizes.
                    // The host samples all four stars plus the cup together.
                    // Keep a restrained, silhouette-following glyph glow.
                    // The diffuse *front* wash uses the existing HaloGlow
                    // primitive on a separate, non-sampled sibling plane.
                    contentGlowEnabled: true
                    contentGlowSource: contentItem
                    contentGlowRadius: 7
                    contentGlowSamples: 7
                    contentGlowIdleOpacity: 0.34
                    contentGlowHoverOpacity: 0.72
                    // A black pressed glyph must not retain a colored ghost.
                    contentGlowPressedOpacity: 0.0

                    // Four physically separate white ornaments. Previously
                    // the top/bottom combining marks were inside the gradient
                    // coffee glyph and inherited its Tree/red coloring.
                    // Close-button press uses black for ALL ornaments and
                    // for the cup against the standard red pressed fill.
                    Item {
                        id: coffeeGlyph
                        anchors.centerIn: parent
                        width: root.reasoningRailExpanded ? 28 : 36
                        height: root.reasoningRailExpanded ? 24 : 34
                        // Idle remains white. Hover adopts the same solid
                        // accent as the cup's active corner (Tree color
                        // when compact, red when used as the close cap).
                        // Red close press keeps the full artwork black.
                        readonly property color starInk:
                            reasoningCoffeeButton.pressed ? Colors.black
                            : reasoningCoffeeButton.hovered
                              ? (root.reasoningRailExpanded
                                  ? Colors.red
                                  : root.activeTree.gradientAccentColor)
                              : Colors.white

                        // The cup is the only gradient-filled text.
                        ForestGradientName {
                            id: coffeeGradientGlyph
                            anchors.centerIn: parent
                            width: root.reasoningRailExpanded ? 18 : 29
                            height: parent.height
                            anchors.verticalCenterOffset:
                                root.reasoningRailExpanded ? 3 : 0
                            text: "☕︎"
                            gradientText: text
                            // The inset 32px red cap cannot fit a 26px cup
                            // AND ornaments. Its 18px cup has a real margin.
                            pixelSize: root.reasoningRailExpanded ? 17 : 26
                            bold: false
                            horizontalAlignment: Text.AlignHCenter
                            baseColor: reasoningCoffeeButton.pressed
                                ? Colors.black
                                : root.reasoningRailExpanded
                                  ? Colors.red : root.activeTree.identityColor
                            accentColor: reasoningCoffeeButton.pressed
                                ? Colors.black
                                : root.reasoningRailExpanded
                                  ? Colors.red : root.activeTree.gradientAccentColor
                            accentTopRight: root.activeTree.gradientTopRight
                        }
                        GohuText {
                            id: coffeeLeftStar
                            anchors.left: parent.left
                            anchors.leftMargin: root.reasoningRailExpanded ? 0 : 2
                            anchors.verticalCenter: parent.verticalCenter
                            width: root.reasoningRailExpanded ? 5 : 7
                            height: root.reasoningRailExpanded ? 9 : 11
                            text: "⊹"
                            textFormat: Text.PlainText
                            font.pixelSize: root.reasoningRailExpanded ? 7 : 11
                            color: coffeeGlyph.starInk
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                        GohuText {
                            id: coffeeRightStar
                            anchors.right: parent.right
                            anchors.rightMargin: root.reasoningRailExpanded ? 0 : 2
                            anchors.verticalCenter: parent.verticalCenter
                            width: root.reasoningRailExpanded ? 5 : 7
                            height: root.reasoningRailExpanded ? 9 : 11
                            text: "⭑"
                            textFormat: Text.PlainText
                            font.pixelSize: root.reasoningRailExpanded ? 7 : 10
                            color: coffeeGlyph.starInk
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                        GohuText {
                            id: coffeeTopStar
                            anchors.horizontalCenter: parent.horizontalCenter
                            // Clear the smaller red cup rather than
                            // rendering on top of it.
                            y: root.reasoningRailExpanded ? -2 : 2
                            width: root.reasoningRailExpanded ? 6 : 8
                            height: root.reasoningRailExpanded ? 7 : 10
                            text: "✦"
                            textFormat: Text.PlainText
                            font.pixelSize: root.reasoningRailExpanded ? 7 : 9
                            color: coffeeGlyph.starInk
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                        GohuText {
                            id: coffeeBottomRightStar
                            anchors.right: parent.right
                            anchors.rightMargin: root.reasoningRailExpanded ? 0 : 8
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: root.reasoningRailExpanded ? 0 : 4
                            width: root.reasoningRailExpanded ? 5 : 8
                            height: root.reasoningRailExpanded ? 6 : 8
                            text: "⋆"
                            textFormat: Text.PlainText
                            font.pixelSize: root.reasoningRailExpanded ? 6 : 9
                            color: coffeeGlyph.starInk
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                    }

                    Behavior on x {
                        NumberAnimation {
                            duration: 170
                            easing.type: Easing.OutQuad
                        }
                    }
                    Behavior on width {
                        NumberAnimation {
                            duration: 170
                            easing.type: Easing.OutQuad
                        }
                    }
                    Behavior on y {
                        NumberAnimation {
                            duration: 170
                            easing.type: Easing.OutQuad
                        }
                    }
                    Behavior on height {
                        NumberAnimation {
                            duration: 170
                            easing.type: Easing.OutQuad
                        }
                    }
                }

                // Post-Apollo's existing front-layer rectangular wash.
                // Unlike coffeeInnerGlow this is NOT a filled ellipse and
                // is deliberately NOT parented inside contentItem (which
                // ActionButton samples for the independent glyph shadow).
                // This is the same 10px / .07-.09 wide-wash family used
                // on DockButton / model fruit, now in the Tree's icon hue.
                HaloGlow {
                    id: coffeeFrontWash
                    anchors.fill: reasoningCoffeeButton
                    z: 42
                    spread: 10
                    color: root.activeTree.iconIdleGlowColor
                    glowEnabled: root.menuOpen
                        && !reasoningCoffeeButton.pressed
                    baseOpacity: reasoningCoffeeButton.hovered ? 0.09 : 0.07
                }

                // The same Forest border gradient used on Tree buttons
                // outlines the compact control. Open state uses the
                // ordinary red close-button border instead.
                ForestCornerGradientBorder {
                    anchors.fill: reasoningCoffeeButton
                    lineWidth: 1
                    baseColor: root.activeTree.identityColor
                    accentColor: root.activeTree.gradientAccentColor
                    accentTopRight: root.activeTree.gradientTopRight
                    // On compact hover, expose ActionButton's solid Tree
                    // gradient-accent border. Idle keeps the original ring.
                    visible: !root.reasoningRailExpanded
                        && !reasoningCoffeeButton.hovered
                        && !reasoningCoffeeButton.pressed
                    z: 41
                }

                SelectorSlider {
                    id: reasoningSelectorSlider
                    anchors.left: parent.left
                    // The selector fills the whole host. Its built-in
                    // 38px top ruler/label area is replaced by the coffee
                    // ActionButton's red close cap at y=0. No spacer or
                    // distinct close-button row sits above the rail.
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: 40
                    z: 10
                    visible: root.reasoningRailExpanded
                    selectorProfile: "index"
                    indexInteraction: "legacy"
                    count: 4
                    currentIndex: 3 - root.selectedReasoningStep
                    optionLabels: ["HIGH", "MED", "LOW", "NONE"]
                    // Native number is suppressed only for this Forest
                    // instance; the gradient name below replaces it.
                    showIndexReadout: false
                    accentColor: root.activeTree.identityColor
                    handleColor: root.activeTree.identityColor
                    handleGradientEnabled: true
                    handleGradientBaseColor: root.activeTree.identityColor
                    handleGradientAccentColor:
                        root.activeTree.gradientAccentColor
                    handleGradientTopRight:
                        root.activeTree.gradientTopRight
                    handleGlowColor:
                        root.activeTree.spiritualIdleGlowColor
                    activityGlowColor: root.activeTree.iconIdleGlowColor
                    border.color: "transparent"
                    sideLabel: ""
                    enabledSlider: root.menuOpen && root.reasoningRailExpanded
                    Accessible.name: "Forest reasoning level"
                    Accessible.description:
                        "Local Tree preference only; not connected to inference."
                    onIndexRequested: function(index) {
                        if (root.menuOpen && root.reasoningRailExpanded)
                            root.chooseTreeReasoningStep(3 - index);
                    }
                }

                ForestCornerGradientBorder {
                    anchors.fill: reasoningSelectorSlider
                    lineWidth: 1
                    baseColor: root.activeTree.identityColor
                    accentColor: root.activeTree.gradientAccentColor
                    accentTopRight: root.activeTree.gradientTopRight
                    visible: root.reasoningRailExpanded
                    z: 20
                }

                // Replace the selector's old numeric footer and all
                // external labels with one Tree-gradient Gohu value.
                ForestGradientName {
                    id: reasoningLevelInk
                    anchors.horizontalCenter: reasoningSelectorSlider.horizontalCenter
                    anchors.bottom: reasoningSelectorSlider.bottom
                    anchors.bottomMargin: 6
                    width: reasoningSelectorSlider.width
                    height: 16
                    text: ["HIGH", "MED", "LOW", "NONE"][
                        reasoningSelectorSlider.currentIndex] || "NONE"
                    gradientText: text
                    pixelSize: 10
                    bold: true
                    horizontalAlignment: Text.AlignHCenter
                    baseColor: root.activeTree.identityColor
                    accentColor: root.activeTree.gradientAccentColor
                    accentTopRight: root.activeTree.gradientTopRight
                    visible: root.reasoningRailExpanded
                    z: 22
                }
                TextHashGlow {
                    safeSource: reasoningLevelInk
                    requestedVisible: root.menuOpen && root.reasoningRailExpanded
                    foregroundColor: root.activeTree.identityColor
                    preferredGlowColor: root.activeTree.spiritualIdleGlowColor
                    radius: 4
                    samples: 9
                    opacity: 0.78
                    z: 21
                }
            }

            Item {
                id: promptRow
                objectName: "forestPromptRow"
                z: 40
                anchors.left: parent.left
                anchors.leftMargin: 12
                anchors.right: reasoningRailHost.left
                anchors.rightMargin: 4
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 13
                height: 40

                // Local-only, unsubmitted draft. No provider/session/transport
                // ownership has been authorized; SEND and voice remain gated.
                Rectangle {
                    id: sendGate
                    anchors.left: parent.left
                    anchors.right: forestAskSendButton.left
                    anchors.rightMargin: 6
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    color: Colors.dark
                    // Restore the established Post-Apollo input state colors:
                    // cyan at rest (the original Forest border), orange on
                    // hover and magenta when the draft has keyboard focus.
                    // The interaction is presentational: no host activation.
                    readonly property color promptBorderColor:
                        forestPromptInput.activeFocus ? Colors.magenta
                        : promptHover.hovered ? Colors.orange : Colors.cyan
                    border.width: forestPromptInput.activeFocus ? 2 : 1
                    border.color: promptBorderColor

                    HoverHandler {
                        id: promptHover
                        enabled: root.menuOpen
                    }

                    TextInput {
                        id: forestPromptInput
                        objectName: "forestPromptInput"
                        anchors.left: parent.left
                        anchors.leftMargin: 11
                        anchors.right: voiceToTextButton.left
                        anchors.rightMargin: 6
                        anchors.verticalCenter: parent.verticalCenter
                        height: parent.height - 8
                        verticalAlignment: TextInput.AlignVCenter
                        enabled: root.menuOpen
                        clip: true
                        selectByMouse: true
                        font.family: "GohuFont 11 Nerd Font Mono"
                        font.pixelSize: 16
                        color: Colors.magenta
                        selectionColor: Colors.magenta
                        selectedTextColor: Colors.black
                        // Qt automatically aligns custom cursor height and
                        // position to cursorRectangle. Increasing the font
                        // enlarges its height; make its orange stroke 3px.
                        cursorDelegate: Rectangle {
                            width: 3
                            color: Colors.orange
                        }
                        Accessible.name: "Forest local draft text input"
                        Accessible.description: root.fixtureOnly
                            ? "In-memory draft only. TEST uses a fixed public prompt, not this draft."
                            : root.localViewWanted ? "Local draft. SEND requires independent Runtime acceptance."
                            : "In-memory draft only. SEND is locked until a trusted Forest chat host is connected."
                        // Intentionally no onAccepted / transport / history.
                    }
                    GohuText {
                        anchors.left: forestPromptInput.left
                        anchors.right: forestPromptInput.right
                        anchors.verticalCenter: forestPromptInput.verticalCenter
                        height: forestPromptInput.height
                        verticalAlignment: Text.AlignVCenter
                        visible: forestPromptInput.text.length === 0
                                 && !forestPromptInput.activeFocus
                        text: root.fixtureOnly ? "DRAFT NOT SENT // SAMPLE THEN TEST"
                            : root.localViewWanted ? "MESSAGE..."
                            : root.frameHeight < 540
                            ? "SEND LOCKED // HOST NOT CONNECTED"
                            : "SEND LOCKED // B4 TRUSTED HOST NOT CONNECTED"
                        color: Colors.magenta
                        opacity: 0.74
                        font.pixelSize: 11
                        elide: Text.ElideRight
                    }

                    // Shared Hospital-derived presentation component. Reusing a
                    // button does not import or start Hospital's mic service.
                    // Disabled until a separately reviewed Forest voice host
                    // supplies recorder custody, consent and stop behavior.
                    VoiceToTextButton {
                        id: voiceToTextButton
                        objectName: "forestVoiceButton"
                        anchors.right: modelPickerButton.left
                        anchors.rightMargin: 4
                        anchors.top: parent.top
                        anchors.topMargin: 4
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 4
                        width: Math.max(28, Math.min(34,
                            Math.round(sendGate.width * 0.16)))
                        idleAccent: Colors.omnitrix
                        // The talking-mouth text is centered dynamically as this
                        // button resizes. Sampling the glyph directly can leave
                        // a stale DropShadow origin when that center moves.
                        // Sample ActionButton's anchored contentHost instead:
                        // the same glyph still glows, but both source and glow
                        // keep a resize-stable (0, 0) origin in contentLayer.
                        glyphGlowEnabled: true
                        contentGlowSource: contentItem
                        backendReady: root.voiceHostTrusted
                        busy: false
                        processing: false
                        available: root.voiceHostTrusted && !processing
                        Accessible.name:
                            "VOICE LOCKED // TRUSTED FOREST AUDIO HOST NOT CONNECTED"
                        // No onToggleRequested: protected voice service unavailable.
                    }


                    // Match Forest's ordinary DockButton state grammar: green
                    // fruit identity and perimeter when idle/hovered, magenta
                    // foreground + border + glow on open, yellow selected fill.
                    // The shared control owns the hover/pressed/open transitions
                    // and its teardown-safe source-sampled artwork glow.
                    DockButton {
                        id: modelPickerButton
                        anchors.right: parent.right
                        anchors.rightMargin: 4
                        anchors.top: parent.top
                        anchors.topMargin: 4
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 4
                        width: 39
                        radius: 0
                        acceptedButtons: Qt.LeftButton
                        open: root.modelPopupOpen
                        Accessible.name: "Open Forest model selector"

                        normalForegroundColor: Colors.green
                        hoverForegroundColor: Colors.green
                        pressedForegroundColor: Colors.green
                        openForegroundColor: Colors.magenta

                        normalDockGlowColor: Colors.green
                        hoverDockGlowColor: Colors.green
                        pressedDockGlowColor: Colors.green
                        openGlowColor: Colors.magenta

                        normalContentGlowColor: Colors.green
                        hoverContentGlowColor: Colors.green
                        pressedContentGlowColor: Colors.green
                        contentGlowSource: pickerFlower
                        trackArtworkGlowLocally: true

                        // Border follows the same resolved color as flower/glow.
                        border.width: 1
                        border.color: dockGlowColor

                        // Forest dock precedent: white idle/hover ornaments,
                        // magenta together with the flower when open.
                        readonly property color pickerStarColor:
                            modelPickerButton.open ? Colors.magenta : Colors.white

                        Item {
                            id: modelPickerArt
                            anchors.centerIn: parent
                            width: 34
                            height: 30

                            GohuText {
                                id: pickerLeftStar
                                anchors.left: parent.left
                                anchors.top: parent.top
                                text: "⊹"
                                textFormat: Text.PlainText
                                font.pixelSize: 14
                                color: modelPickerButton.pickerStarColor
                            }
                            GohuText {
                                id: pickerFlower
                                anchors.centerIn: parent
                                text: "❦︎๋࣭"
                                textFormat: Text.PlainText
                                font.pixelSize: 19
                                color: modelPickerButton.foregroundColor
                            }
                            GohuText {
                                id: pickerRightStars
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                text: "⭑"
                                textFormat: Text.PlainText
                                font.pixelSize: 13
                                color: modelPickerButton.pickerStarColor
                            }
                        }
                        onLeftClicked: root.modelPopupOpen = !root.modelPopupOpen
                    }
                }

                // The shared Hospital ASK/SEND component is labeled SEND
                // in Forest. It owns presentation, never provider calls.
                AskSendButton {
                    id: forestAskSendButton
                    objectName: "forestSendButton"
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: Math.max(54, Math.min(86,
                        Math.round(promptRow.width * 0.21)))
                    enabledAction: root.fixtureOnly ? root.fixtureDemoActionAvailable
                        : root.localViewWanted && (root.localRequestState.canStop
                            || (root.localRequestState.canSubmit && forestPromptInput.text.length > 0))
                    recording: false
                    processing: false
                    idleAccent: Colors.green
                    recordingAccent: Colors.magenta
                    askLabel: root.fixtureOnly ? (root.fixtureDemoStreaming ? "STOP" : "TEST")
                        : root.localRequestState.canStop ? "STOP" : "SEND"
                    sendLabel: "SEND"
                    allowSecondaryAction: false
                    Accessible.name: root.fixtureOnly
                        ? (root.fixtureDemoStreaming ? "Stop fixed simulated reply" : "Run fixed public test, no model or save")
                        : root.localViewWanted ? (root.localRequestState.canStop ? "Stop original local request" : "Send local request")
                            : "SEND LOCKED // TRUSTED FOREST CHAT HOST NOT CONNECTED"
                    onPrimaryRequested: root.requestComposerAction()
                }

            }
        }

        // Separate top-deck diagnostic popup. Both menus may stay open.
        // Leave the model selector's right-side footprint clear at every stage.
        Rectangle {
            id: forestDiagnosticsPopup
            visible: root.diagnosticsOpen && !root.fixtureOnly
            z: 40
            anchors.top: header.bottom
            anchors.topMargin: 7
            anchors.left: parent.left
            anchors.leftMargin: 8
            anchors.bottom: footer.top
            anchors.bottomMargin: 7
            width: Math.max(0, Math.min(390, chatPane.x + modelPopup.x - 20))
            color: "#110319"
            border.width: 1
            border.color: Colors.magenta
            clip: true

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
                onPressed: function(mouse) { mouse.accepted = true; }
                onWheel: function(wheel) { wheel.accepted = true; }
            }

            Item {
                id: diagnosticsHeader
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: 7
                height: 34
                GohuText {
                    anchors.left: parent.left
                    anchors.right: diagnosticsClose.left
                    anchors.rightMargin: 5
                    anchors.verticalCenter: parent.verticalCenter
                    text: "FOREST // DIAGNOSTICS"
                    font.pixelSize: 12
                    color: Colors.magenta
                    elide: Text.ElideRight
                }
                CrossCloseButton {
                    id: diagnosticsClose
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: 28
                    Accessible.name: "Close Forest diagnostics"
                    onCloseRequested: root.diagnosticsOpen = false
                }
            }
            GohuText {
                id: diagnosticsStatus
                anchors.top: diagnosticsHeader.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: 7
                anchors.rightMargin: 7
                height: 19
                font.pixelSize: 9
                elide: Text.ElideRight
                color: capacityView.snapshotStatus === "OBSERVED" ? Colors.green : Colors.orange
                text: capacityView.checking ? "P2C // CHECKING"
                    : capacityView.snapshotStatus === "OBSERVED"
                        ? "P2C CHECKED " + capacityView.lastObservedLocalTime + " / READ ONLY"
                    : capacityView.snapshotStatus === "STALE"
                        ? "P2C STALE // CHECK AGAIN (LAST " + capacityView.lastObservedLocalTime + ")"
                    : capacityView.snapshotStatus === "NOT_CHECKED" ? "P2C // NOT CHECKED"
                    : "P2C // UNAVAILABLE"
            }
            ForestHardwareCapacityView {
                id: capacityView
                selectedModelName: root.selectedLocalModel
                anchors.top: diagnosticsStatus.bottom
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: 7
            }
        }

        Rectangle {
            id: forestWorkshopPopup
            visible: root.workshopOpen && !root.fixtureOnly
            z: 40
            anchors.top: header.bottom
            anchors.topMargin: 7
            anchors.left: parent.left
            anchors.leftMargin: 8
            anchors.bottom: footer.top
            anchors.bottomMargin: 7
            width: Math.max(0, Math.min(390, chatPane.x + modelPopup.x - 20))
            color: "#110319"
            border.width: 1
            border.color: Colors.magenta
            clip: true
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
                onPressed: function(mouse) { mouse.accepted = true; }
                onWheel: function(wheel) { wheel.accepted = true; }
            }
            Item {
                id: workshopHeader
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: 7
                height: 34
                GohuText {
                    anchors.left: parent.left
                    anchors.right: workshopClose.left
                    anchors.rightMargin: 5
                    anchors.verticalCenter: parent.verticalCenter
                    text: "FOREST // WORKSHOPS"
                    font.pixelSize: 12
                    color: Colors.magenta
                    elide: Text.ElideRight
                }
                CrossCloseButton {
                    id: workshopClose
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: 28
                    Accessible.name: "Close Forest Workshops"
                    onCloseRequested: root.workshopOpen = false
                }
            }
            ForestWorkshopReferenceView {
                anchors.top: workshopHeader.bottom
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: 7
                profileSupported: root.activeTree.sessionKey === "BRISTLECONE_PINE"
            }
        }

        Rectangle {
            id: footer
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 30
            color: Colors.black
            Rectangle {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: 1
                color: Colors.green
            }
            GohuText {
                anchors.left: parent.left
                anchors.leftMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                text: root.fixtureOnly ? "FIXTURE ONLY // NO MODEL / NO SAVE"
                    : "LOCAL FIRST // OPTIONAL LOOPBACK MODEL SCAN"
                color: Colors.cyan
                font.pixelSize: 10
            }
            GohuText {
                anchors.right: parent.right
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                text: "TOOLS OFF"
                color: Colors.orange
                font.pixelSize: 10
            }
        }
    }
}
