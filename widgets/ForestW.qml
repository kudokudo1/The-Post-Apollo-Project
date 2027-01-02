import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"
import "forest/ui2" as PublicPreview
import "forest/ui2/InteractionTargetLatch.js" as GestureLatch
import "ForestChassisPolicy.js" as ForestSizing
import "../services/tesseract/ResizeCurve.js" as ResizeCurve
import "ForestLocalRequestOwner.js" as LocalRequest
import "forest/ui2/LocalConversationPresentation.js" as LocalPresentation
import "../services/forest"
import "../services/forest/ForestResidencyPolicy.js" as ResidencyPolicy
import "../services/forest/ForestInventoryPolicy.js" as InventoryPolicy
import "../services/forest/ForestModelLoadingPolicy.js" as LoadingPolicy
import "../services/forest/ForestModelFormPolicy.js" as ModelFormPolicy
import "../services/forest/ForestPreferencePolicy.js" as Preferences
import "forest/ui2/CherryPreferenceAccess.js" as CherryPreferences

// FOREST V0: self-contained visual workspace. No model, PX or Hospital calls.
PanelWindow {
    id: root
    readonly property var tomographForestPreferencesStatus: fixtureOnly ? null : preferenceStore.status
    readonly property var tomographForestInventoryStatus: fixtureOnly ? null : localInventory.status
    readonly property var tomographForestResidencyStatus: fixtureOnly ? null : modelResidency.status
    readonly property var passiveCapacityReport: fixtureOnly ? null : forestDiagnosticsPopup.passiveCapacityReport
    property alias forestPromptInput: sendGate.editor
    readonly property var modelWorkspace: modelPopup

    property bool menuOpen: false
    property var geometryStore:null
    readonly property alias placementOwner:placement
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
    property var localRequestState: ({status:"HELD",displayLabel:"HELD",canSubmit:false,canStop:false})
    property double localViewEpoch: 0
    property var localPendingDraft: null
    property double localDraftRevision: 0
    property bool localMountCompleted: false
    // Transport readiness must not erase the completed conversation view.
    // Explicit Tree/model/host/view changes still withdraw its original scope.
    readonly property bool localTransportReady: !!localRequestHost && localRequestHost.ready === true
    readonly property bool localViewWanted: !fixtureOnly && menuOpen && visible
        && !!localRequestHost
        && !!selectedLocalModel && !!sessionPreview
        && sessionPreview.width >= 300 && sessionPreview.height >= 160
    function publishLocalRequestState() {
        localRequestState = localRequestOwner.state();
    }
    function retireLocalRequestView() {
        if (!localRequestOwner)
            return;
        localPendingDraft = null;
        localRequestOwner.withdraw();
        publishLocalRequestState();
    }
    function synchronizeLocalRequestView() {
        if (localRequestState.epoch === localViewEpoch && localRequestState.epoch !== null)
            return;
        retireLocalRequestView();
        if (!localMountCompleted || !localViewWanted || !localTransportReady || !publicPreviewLoader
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
        else if (localTransportReady && localRequestState.canSubmit && forestPromptInput) {
            const exactDraft = forestPromptInput.text;
            localPendingDraft = {host:localRequestHost, epoch:localViewEpoch,
                text:exactDraft, revision:localDraftRevision};
            accepted = localRequestOwner.submit(selectedLocalModel, exactDraft, localViewEpoch);
            if (accepted && forestPromptInput.text === exactDraft)
                consumeLocalDraft(localRequestHost,localViewEpoch);
            if (localRequestOwner.state().status !== "SUBMITTING"
                    && localRequestOwner.state().status !== "ATTACHING")
                localPendingDraft = null;
        }
        publishLocalRequestState();
        return accepted;
    }
    function consumeLocalDraft(host,epoch) {
        const draft = localPendingDraft;
        localPendingDraft = null;
        if (draft && draft.host === host && draft.epoch === epoch
                && forestPromptInput.text === draft.text && localDraftRevision === draft.revision)
            forestPromptInput.clear();
    }
    // Only events from the currently bound Runtime facade are connected.
    // The facade owns disposal of retired acceptance, including after unbind.
    Connections {
        target: root.localRequestHost
        ignoreUnknownSignals: true
        function onObserved(epoch,result) {
            root.localRequestOwner.observed(target,epoch,result);
            root.publishLocalRequestState();
        }
        function onSubmissionFinished(epoch,result) {
            const accepted = root.localRequestOwner.submissionFinished(target,epoch,result);
            if (accepted) root.consumeLocalDraft(target,epoch);
            root.publishLocalRequestState();
        }
        function onAttachmentFinished(epoch,correlation,acknowledged) {
            const accepted = root.localRequestOwner.attachmentFinished(target,epoch,correlation,acknowledged);
            if (accepted) root.consumeLocalDraft(target,epoch);
            root.publishLocalRequestState();
        }
        function onSnapshotReceived(epoch,correlation,snapshot) {
            root.receiveLocalSnapshot(epoch,correlation,snapshot);
        }
        function onCancellationFinished(epoch,result) {
            root.localRequestOwner.cancellationFinished(target,epoch,result);
            root.publishLocalRequestState();
        }
        function onStopFinished(epoch,correlation,stopped) {
            root.localRequestOwner.stopFinished(target,epoch,correlation,stopped);
            root.publishLocalRequestState();
        }
        function onFault(epoch,correlation) {
            if (root.localRequestOwner.fault(target,epoch,correlation))
                root.localPendingDraft = null;
            root.publishLocalRequestState();
        }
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
    onLocalTransportReadyChanged: {
        if (localTransportReady && localMountCompleted)
            Qt.callLater(synchronizeLocalRequestView);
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
    property int customSizeTick: -1
    readonly property var sizeTicks: [0, 33, 67, 100]
    readonly property int sizeTick: customSizeTick >= 0 ? customSizeTick
        : sizeTicks[Math.max(0, Math.min(sizeTicks.length - 1, chassisLevel))]

    property int selectedTreeIndex: 0
    // Two independent local equipment slots per Tree. Assignment is not
    // residency or runtime authorization; AUTO has no resolved model yet.
    property var selectedTreeEquipment: ModelFormPolicy.emptyEquipment(5)
    readonly property var selectedEquipment: selectedTreeEquipment[selectedTreeIndex]
    readonly property string selectedModelForm: selectedEquipment ? selectedEquipment.form : "AUTO"
    // Per-Tree local visual preference only. No Ollama/Hermes transport
    // consumes this setting while the trusted Forest host is disconnected.
    property var selectedTreeReasoningSteps: [0, 0, 0, 0, 0]
    // Local choice only, not permission to play a reply.
    property bool cherrySpokenReplies: false
    readonly property var preferenceKeys: treeSlots.map(function(tree) { return tree.sessionKey; })
    readonly property var currentPreferences: Preferences.pack(
        preferenceKeys, selectedTreeEquipment, selectedTreeReasoningSteps, cherrySpokenReplies)
    readonly property bool preferenceDirty: preferenceStore.committed
        ? !Preferences.same(currentPreferences, preferenceStore.committed.trees) : false
    // Read-only middle-column data from the original inventory and exact
    // Cherry equipment, not the currently selected Tree in full Forest.
    readonly property var cherryStatusObservation: fixtureOnly ? null : Object.freeze({
        inventoryStatus:localInventory.status,
        discoveredModels:localInventory.modelCount,
        selectedModel:ModelFormPolicy.selectedModel(
            currentPreferences ? currentPreferences.CHERRY : null,
            localInventory.status,localInventory.models)
    })
    // Shared local preference owner. No second store or runtime grant.
    readonly property var cherryPreferenceObservation: CherryPreferences.observe(
        Preferences, ModelFormPolicy, currentPreferences, preferenceStore.committed,
        preferenceStore.status, preferenceStore.busy, localInventory.status,
        localInventory.models, localInventory.scanning, fixtureOnly)
    // Independent read-only preference check for an already authorized
    // playback recipient. No SETTINGS surface or mutation action required.
    function verifyCherrySpokenReplyPreference(observation, revision, verifyRecipient) {
        function current() {
            return CherryPreferences.spokenReplyCurrent(root.cherryPreferenceObservation,
                observation, revision, !root.fixtureOnly && preferenceStore.status==="READY"
                && !preferenceStore.busy && !!preferenceStore.committed
                && preferenceStore.committed.revision===revision);
        }
        if (typeof verifyRecipient!=="function" || !current()) return false;
        let allowed=false;
        try { allowed=verifyRecipient(observation, revision, "CHERRY")===true; }
        catch (_) {}
        // The independent verifier can revoke or replace the observation.
        return allowed && current();
    }
    function verifyCherryPreference(observation, revision, tree, action, verifyRecipient) {
        if (tree !== "CHERRY" || !observation || observation !== cherryPreferenceObservation
                || revision !== observation.revision || observation.actions.indexOf(action) < 0
                || typeof verifyRecipient !== "function") return false;
        let allowed = false;
        try { allowed = verifyRecipient(observation, revision, tree, action) === true; }
        catch (_) {}
        return allowed && observation === cherryPreferenceObservation;
    }
    function requestCherryPreference(observation, revision, action, value, verifyRecipient) {
        if (!verifyCherryPreference(observation, revision, "CHERRY", action, verifyRecipient))
            return false;
        const intent = CherryPreferences.plan(Preferences, ModelFormPolicy,
            cherryPreferenceObservation, observation, revision, action, value);
        if (!intent) return false;
        if (intent.kind === "LOAD") return preferenceStore.load();
        if (intent.kind === "SAVE") return preferenceStore.save(observation.trees);
        const projected = Preferences.unpack(preferenceKeys, intent.trees);
        if (!projected) return false;
        selectedTreeEquipment = projected.equipment;
        selectedTreeReasoningSteps = projected.reasoning;
        cherrySpokenReplies = projected.spokenReplies;
        return true;
    }
    ForestPreferenceStore {
        id: preferenceStore
        onLoaded: function(trees) {
            const projected = Preferences.unpack(root.preferenceKeys, trees);
            if (projected) {
                root.selectedTreeEquipment = projected.equipment;
                root.selectedTreeReasoningSteps = projected.reasoning;
                root.cherrySpokenReplies = projected.spokenReplies;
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
    // Explicit evidence sources for the extracted model workspace.
    readonly property var modelInventorySource: localInventory
    readonly property var modelResidencySource: modelResidency
    readonly property string modelScanPhase: LoadingPolicy.phase(localInventory,modelResidency)
    readonly property real modelScanProgress: LoadingPolicy.progress(localInventory,modelResidency)
    readonly property var modelPreferenceSource: preferenceStore
    // Published B0/P0 display evidence only, not adapter handles or authority.
    readonly property var cherryModelEvidence: fixtureOnly ? null : Object.freeze({
        inventoryStatus: localInventory.status,
        inventoryScanning: localInventory.scanning,
        models: Object.freeze(localInventory.models.map(row=>Object.freeze({name:row.name,size_bytes:row.size_bytes}))),
        residencyStatus: modelResidency.status,
        residencyScanning: modelResidency.scanning,
        lastObservedLocalTime: modelResidency.lastObservedLocalTime,
        residentModels: Object.freeze(modelResidency.models.slice()),
        records: Object.freeze(modelResidency.records.map(row=>Object.freeze({
            model:row.model,size_bytes_reported:row.size_bytes_reported,
            vram_bytes_reported:row.vram_bytes_reported,context_length_reported:row.context_length_reported}))),
        lastScannedModel: lastScannedModel,
        lastModelScanResult: lastModelScanResult
    })
    function requestCherryModelScan(name, verifyRecipient) {
        if (fixtureOnly || typeof verifyRecipient!=="function" || typeof name!=="string"
                || (name!=="" && !ModelFormPolicy.installed(localInventory.status,localInventory.models,name)))
            return false;
        let verified=false;
        try { verified=verifyRecipient()===true; } catch (_) {}
        if (!verified || !refreshLocalModelEvidence()) return false;
        pendingModelScan=name;
        lastScannedModel="";
        lastModelScanResult="";
        return true;
    }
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
        treeColumn.selectorRepeater.count > selectedTreeIndex
        ? treeColumn.selectorRepeater.itemAt(selectedTreeIndex) : null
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
    function chassisForLevel(level) {
        return ForestSizing.frame(level, root.screen ? root.screen.width : 1366,
            root.screen ? root.screen.height : 768,
            glowGutter, frameTopInset, bottomScreenGap,
            gitFullscreenWidthCap, gitFullscreenHeightCap);
    }
    readonly property var sizeStops: ["COMPACT", "TALL", "FULL HEIGHT", "FULL WIDTH"].map((label, index) => {
        const size = chassisForLevel(index);
        return {tick: sizeTicks[index], label: label, width: size.width, height: size.height};
    })
    readonly property var chassisFrame:
        (customSizeTick >= 0 ? ResizeCurve.sample(customSizeTick, sizeStops) : null)
        || chassisForLevel(chassisLevel)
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
        if (!menuOpen || !placement.ready || placement.dimensionLocked || typeof level !== "string"
                || !/^[0-3]$/.test(level)) return false;
        const index = Number(level);
        if (index >= ForestSizing.stages.length) return false;
        chassisLevel = index;
        customSizeTick = -1;
        return true;
    }
    function requestSizeTick(tick) {
        if (!menuOpen || !placement.ready || placement.dimensionLocked || !ResizeCurve.validTick(tick) || tick === sizeTick)
            return false;
        const index = sizeTicks.indexOf(tick);
        if (index >= 0)
            return requestHeaderSize(String(index));
        // Keep the existing shell's dock suppression exclusive to exact
        // Full Width, never a nearby position on the continuous control.
        chassisLevel = tick > 67 ? 2 : tick > 33 ? 1 : 0;
        customSizeTick = tick;
        return true;
    }
    function expandChassis() {
        return requestSizeTick(sizeTicks.find(tick => tick > sizeTick));
    }
    function collapseChassis() {
        return requestSizeTick(sizeTicks.slice().reverse().find(tick => tick < sizeTick));
    }

    implicitWidth: frameWidth + glowGutter * 2
    implicitHeight: frameHeight + frameTopInset + bottomScreenGap
    anchors {
        top: true
        bottom: false
        left: true
        right: false
    }
    ManagedTopLeftPlacement {
        id:placement
        widgetId:"forest";geometryStore:root.geometryStore;outputScreen:root.screen;open:root.menuOpen
        movable:root.sizeTick!==100
        footprint:({width:root.implicitWidth,height:root.implicitHeight})
        usableArea:root.screen?({x:0,y:0,width:root.screen.width,height:root.screen.height}):null
        defaultOrigin:Qt.point(ForestSizing.leftMargin(root.screen?root.screen.width:1366,root.implicitWidth,root.dockCenterX),
            ForestSizing.topMargin(root.screen?root.screen.height:768,root.implicitHeight))
        allowedLevels:["compact","tall","full-height","full-width"]
        storedLevel:root.customSizeTick<0?allowedLevels[root.chassisLevel]:""
        restoreLevel:level=>{const i=placement.allowedLevels.indexOf(level);if(i<0)return false;root.chassisLevel=i;root.customSizeTick=-1;return true;}
    }
    margins {
        top: placement.top
        left: placement.left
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

    readonly property rect audioPatchFace: Qt.rect(margins.left + forestFrame.x,
        margins.top + forestFrame.y, forestFrame.width, forestFrame.height)

    ForestWorkspaceFrame {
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
        borderColor: Colors.green
        borderWidth: 1
        glowColor: Colors.green
        glowVisible: root.menuOpen
        // Existing body siblings and anchors remain intact. Only header
        // presentation is opted in; no second SurfaceFrame or reparented body.
        managed: true
        managedChrome.z: 10
        widgetName: "FOREST"
        widgetHeading: root.fixtureOnly ? "FOREST // DEV FIXTURE" : "FOREST // AI WORKSPACE"
        managedHeaderTitleReserve: 64
        managedHeaderExtras: forestHeaderExtras
        managedStatusHeaderOrder: true
        managedHeaderStatus: forestResidencyStatus
        managedHeaderStatusWidth: 60
        managedCloseAccessibleName: "Close Forest workspace"
        managedReloadAccessibleName: localInventory.scanning
            ? "Forest model inventory scan in progress"
            : "Rescan local Ollama model inventory (read-only)"
        reloadSupported: true
        reloadLoadingArtwork: true
        reloadLoadingPhase: root.modelScanPhase
        reloadLoadingProgress: root.modelScanProgress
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
        onManagedCloseRequested: root.menuOpen = false
        onManagedReloadRequested: root.requestHeaderRescan()
        tesseractResizeParent: true
        tesseractResizeProgress: root.sizeTick
        tesseractResizeStops: root.sizeStops
        onManagedResizeProgressRequested: tick => root.requestSizeTick(tick)
        onManagedSizeRequested: level => root.requestHeaderSize(level)
        geometryReady:placement.ready
        positionSupported:placement.movable
        geometryOutputName:root.screen?root.screen.name:""
        geometryOutput:placement.output;geometryArea:placement.usableArea;geometryFootprint:placement.footprint
        managedTitlePosition:placement.titleMargins;managedTitleDragObjectName:"forestPositionDrag"
        managedTitleDragSubmit:(operation,args)=>placement.submit(operation,args)
        positionCustom:placement.custom;positionReadout:placement.custom?"CUSTOM":"DOCK DEFAULT"
        lockSupported:true;positionLocked:placement.positionLocked;dimensionLocked:placement.dimensionLocked
        onManagedPositionRequested:(output,x,y)=>placement.request(output,x,y)
        onManagedPositionResetRequested:placement.reset()
        onManagedLocksRequested:(position,dimensions)=>placement.locks(position,dimensions)
        persistenceSupported:!!root.geometryStore;persistenceAvailable:placement.saveAvailable
        persistenceDeferred:placement.deferred;persistenceReadout:placement.readout
        onManagedGeometrySaveRequested:replace=>placement.save(replace)
        Keys.onEscapePressed: function(event) {
            if (forestFrame.dismissMenus()) {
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

        // Stable nonvisual body anchor: no body reparenting or duplicate header.
        Item {
            id: header
            objectName: "forestHeaderBoundary"
            width: parent.width
            height: 56
            visible: false
        }

        Component {
            id: forestHeaderExtras
            Row {
                objectName: "forestHeaderExtras"
                spacing: 7
                ForestWorkshopButton {
                    objectName: "forestHeaderWorkshop"
                    enabled: !root.fixtureOnly
                    anchors.verticalCenter: parent.verticalCenter
                    workshopOpen: root.workshopOpen
                    onWorkshopToggleRequested: root.workshopOpen = !root.workshopOpen
                }
                DiagnosticsDockButton {
                    id: forestDiagnosticsButton
                    objectName: "forestHeaderDiagnostics"
                    enabled: !root.fixtureOnly
                    anchors.verticalCenter: parent.verticalCenter
                    diagnosticsOpen: root.diagnosticsOpen
                    onToggleRequested: root.diagnosticsOpen = !root.diagnosticsOpen
                }
            }
        }
        Component {
            id: forestResidencyStatus
            Item {
                Rectangle {
                    id: liveIndicator
                    objectName: "forestHeaderResidency"
                    anchors.centerIn: parent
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
            ForestNavigationRail {
                id: treeColumn
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: treeHeading.bottom
                anchors.topMargin: 14
                anchors.leftMargin: 9
                anchors.rightMargin: 9
                entries: root.treeSlots
                selectedIndex: root.selectedTreeIndex
                menuOpen: root.menuOpen
                onSelectionRequested: index => root.selectedTreeIndex = index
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
            objectName: "forestActiveChatRail"
            newChatShown: true
            // No trusted session creation owner in this mount yet.
            newChatAvailable: false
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

            ForestConversationHeading {
                id: chatHeadingRow
                objectName: "forestChatHeading"
                anchors.top: parent.top
                anchors.topMargin: 9
                anchors.left: parent.left
                anchors.leftMargin: 14
                anchors.right: parent.right
                anchors.rightMargin: 85
                height: 27
                activeTree: root.activeTree
                menuOpen: root.menuOpen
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

            ForestModelWorkspace {
                id: modelPopup
                owner: root
                localInventory: root.modelInventorySource
                modelResidency: root.modelResidencySource
                preferenceStore: root.modelPreferenceSource
                objectName: "forestModelPopup"
                visible: root.modelPopupOpen
                z: 30
                anchors.right: promptRow.right
                anchors.bottom: promptRow.top
                anchors.bottomMargin: Math.max(6,promptRow.speechModeTopClearance)
                width: Math.min(390, chatPane.width - 24)
                // Compact stages retain a scrollable list without covering
                // the Forest header or escaping the 340px viewport.
                height: Math.max(120, Math.min(360, promptRow.y - 42))
                preferenceColor: preferenceStore.status === "FAILED" ? Colors.red
                    : root.preferenceDirty ? Colors.yellow : Colors.cyan
                preferenceAccessibleName: preferenceStore.status === "READY"
                    ? "Save all five Trees' local equipment and reasoning preferences"
                    : "Load saved preferences, replacing current local choices"
                preferenceLabel: root.fixtureOnly ? "OFF"
                    : preferenceStore.busy ? "..."
                    : preferenceStore.status !== "READY" ? "LOAD"
                    : root.preferenceDirty ? "SAVE"
                    : preferenceStore.committed.revision > 0 ? "SAVED" : "DEFAULT"
                preferenceEnabled: !root.fixtureOnly && !preferenceStore.busy
                    && (preferenceStore.status !== "READY" || root.preferenceDirty)
                scanLabel: root.fixtureOnly ? "SCAN OFF"
                    : localInventory.scanning || modelResidency.scanning ? "..." : "SCAN ALL"
                scanEnabled: !localInventory.scanning && !modelResidency.scanning && !root.fixtureOnly
                onPreferenceRequested: root.saveModelPreferences()
                onScanRequested: {
                    root.lastScannedModel = "";
                    root.lastModelScanResult = "";
                    root.refreshLocalModelEvidence();
                }
                onCloseRequested: root.modelPopupOpen = false

            }
            // Compact empty-session state remains below the chat heading.
            // The selector lives in its own overlay and cannot cover the prompt.
            Item {
                id: sessionPreview
                objectName: "forestSessionPreview"
                anchors.top: chatDivider.bottom
                anchors.topMargin: 12
                anchors.bottom: promptRow.top
                anchors.bottomMargin: Math.max(8,promptRow.speechModeTopClearance)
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
                    ForestConversationPanel {
                        property alias localConversationFeed: self.feed
                        id: self
                        statusObjectName: "forestRealLocalStatus"
                        feedObjectName: "forestRealLocalFeed"
                        statusVisible: true
                        statusText: "LOCAL // " + root.localRequestState.displayLabel
                        conversation: ({id:"forest-local-"+root.localViewEpoch,
                            displayNameInProfile:root.activeTree.name})
                        scopeId: "forest-local-" + root.localViewEpoch
                        emptyConversationLabel: "LOCAL // NO RESPONSE YET"
                        transcriptExportEnabled:root.localRequestState.status==="LOCAL_COMMITTED"
                            &&root.localRequestState.localOutcome==="COMMITTED_LOCAL"&&!root.localRequestState.provisional
                        transcriptSettledTail:transcriptExportEnabled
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
            ForestReasoningRail {
                id: reasoningRailHost
                objectName: "forestReasoningRail"
                z: 12
                anchors.top: chatDivider.bottom
                anchors.topMargin: VisualLanguage.forestCoffeeTopGap
                anchors.bottom: promptRow.bottom
                anchors.right: parent.right
                anchors.rightMargin: VisualLanguage.forestCoffeeOuterGap
                menuOpen: root.menuOpen
                reasoningRailExpanded: root.reasoningRailExpanded
                activeTree: root.activeTree
                selectedReasoningStep: root.selectedReasoningStep
                onExpandedRequested: expanded => root.reasoningRailExpanded = expanded
                onChooseTreeReasoningStep: step => root.chooseTreeReasoningStep(step)
            }

            PromptComposerRow {
                id: promptRow
                objectName: "forestPromptRow"
                z: 40
                anchors.left: parent.left
                anchors.leftMargin: VisualLanguage.forestComposerLeftGap
                anchors.right: reasoningRailHost.left
                anchors.rightMargin: VisualLanguage.forestCoffeeComposerGap
                anchors.bottom: parent.bottom
                anchors.bottomMargin: VisualLanguage.forestComposerBottomGap
                height: sendGate.mechanicalDeck ? sendGate.deckTopHeight + sendGate.deckHeight + Math.max(40, Math.min(Math.max(40, root.frameHeight * 0.32), forestPromptInput.implicitHeight + 8)) : VisualLanguage.forestComposerHeight(forestPromptInput.implicitHeight)
                speechModeDial: sendGate.speechDial
                speechModeField: sendGate

                // Local-only, unsubmitted draft. No provider/session/transport
                // ownership has been authorized; SEND and voice remain gated.
                ForestPromptComposerField {
                    id: sendGate
                    anchors.fill: promptRow.fieldGuide
                    mechanicalDeck: chatMode && promptRow.width - promptRow.primaryWidth >= 300
                    deckRightInset: promptRow.primaryWidth
                    enabled: root.menuOpen
                    attachmentShown: root.frameWidth >= 800
                    attachmentAvailable: false
                    attachmentDropEnabled: false
                    speechObjectName: "forestVoiceButton"
                    speechInteractive: root.menuOpen
                    speechActivationEnabled: false
                    speechAccessibleName: "VOICE LOCKED // TRUSTED FOREST AUDIO HOST NOT CONNECTED"
                    speechAccessibleDescription: "Rotate to preview speech mode; audio activation is unavailable."
                    modelPickerOpen: root.modelPopupOpen
                    onModelPickerRequested: root.modelPopupOpen = !root.modelPopupOpen
                    editorObjectName: "forestPromptInput"
                    accessibleName: "Forest local draft text input"
                    accessibleDescription: root.fixtureOnly
                        ? "In-memory draft only. TEST uses a fixed public prompt, not this draft."
                        : root.localViewWanted ? "Local draft. SEND requires independent Runtime acceptance."
                        : "In-memory draft only. SEND is locked until a trusted Forest chat host is connected."
                    onTextChanged: root.localDraftRevision += 1
                    placeholder: root.fixtureOnly ? "DRAFT NOT SENT // SAMPLE THEN TEST"
                        : root.localViewWanted ? "MESSAGE..."
                        : root.frameHeight < 540
                        ? "SEND LOCKED // HOST NOT CONNECTED"
                        : "SEND LOCKED // B4 TRUSTED HOST NOT CONNECTED"

                    Connections {
                        target: root
                        function onMenuOpenChanged() { sendGate.resetSpeechSelection(); }
                        function onActiveTreeChanged() { sendGate.resetSpeechSelection(); }
                    }
                }

                // The shared Hospital ASK/SEND component is labeled SEND
                // in Forest. It owns presentation, never provider calls.
                AskSendButton {
                    id: forestAskSendButton
                    objectName: "forestSendButton"
                    mechanicalKey: sendGate.mechanicalDeck
                    plasticMaterial: sendGate.plasticMaterial
                    anchors.fill: promptRow.primaryGuide
                    enabledAction: root.fixtureOnly ? root.fixtureDemoActionAvailable
                        : root.localViewWanted && (root.localRequestState.canStop
                            || (root.localTransportReady && root.localRequestState.canSubmit && forestPromptInput.text.length > 0))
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
        ForestDiagnosticsMenu {
            id: forestDiagnosticsPopup
            objectName: "forestDiagnosticsPopup"
            visible: root.diagnosticsOpen && !root.fixtureOnly
            z: 40
            anchors.top: header.bottom
            anchors.topMargin: 7
            anchors.left: parent.left
            anchors.leftMargin: 8
            anchors.bottom: footer.top
            anchors.bottomMargin: 7
            width: Math.max(0, Math.min(390, chatPane.x + modelPopup.x - 20))
            selectedModelName: root.selectedLocalModel
            checkEnabled: root.menuOpen && !root.fixtureOnly
            onCloseRequested: root.diagnosticsOpen = false
        }

        ForestWorkshopMenu {
            id: forestWorkshopPopup
            objectName: "forestWorkshopPopup"
            visible: root.workshopOpen && !root.fixtureOnly
            z: 40
            anchors.top: header.bottom
            anchors.topMargin: 7
            anchors.left: parent.left
            anchors.leftMargin: 8
            anchors.bottom: footer.top
            anchors.bottomMargin: 7
            width: Math.max(0, Math.min(390, chatPane.x + modelPopup.x - 20))
            profileSupported: root.activeTree.sessionKey === "BRISTLECONE_PINE"
            onCloseRequested: root.workshopOpen = false
        }

        ForestWorkspaceFooter {
            id: footer
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            leftText: root.fixtureOnly ? "FIXTURE ONLY // NO MODEL / NO SAVE"
                : "LOCAL FIRST // OPTIONAL LOOPBACK MODEL SCAN"
            rightText: "TOOLS OFF"
        }
    }
}
