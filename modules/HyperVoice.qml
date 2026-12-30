import QtQuick
import Quickshell
import Quickshell.Wayland
import "../components"
import "../widgets/FinanceChassisPolicy.js" as ChassisPolicy
import "../services/tesseract/ResizeCurve.js" as ResizeCurve
import "../widgets/WidgetPositionPolicy.js" as PositionPolicy
import "../services/speech" as Speech
import "../widgets/forest/ui2" as ForestUI
import "../widgets" as ForestWidgets
import "../services/forest" as ForestServices
import "../widgets/forest/ui2/SharedConversationOwner.js" as SharedOwner

// Cherry is a new utility next to Power, not a replacement for Forest's tree.
Scope {
    id: root
    readonly property alias legacyDraftEditor: scroll.editor
    property alias screen: dockWindow.screen
    property Item dockHost: null
    readonly property alias dockButtonItem: cherryButton
    // Host-controlled spacing keeps the standalone Cherry default intact.
    property int dockRightMargin: 73
    property bool menuOpen: false
    // Held desktop presentation only. Explicit preview selection, never startup.
    property bool heldCompactPreview: false
    // Read-only mount observations, not a grant or an exposed editor object.
    readonly property bool heldPreviewMounted: compactPreviewLoader.status === Loader.Ready
        && !!compactPreviewLoader.item && compactPreviewLoader.item.visible
    readonly property bool heldPreviewInteractive: !!compactPreviewLoader.item
        && (compactPreviewLoader.item.inputReady || !!compactPreviewLoader.item.viewLease
            || compactPreviewLoader.item.allowedActions.length > 0)
    readonly property bool legacyReaderPresented: legacyReaderBody.visible && legacyReaderBody.enabled
    readonly property bool legacyTransportMounted: legacyTransport.status===Loader.Ready && legacyReaderPresented
    readonly property bool legacyTransportFits: legacyTransportMounted
        && legacyTransport.y+legacyTransport.height<=legacyReaderBody.height
        && legacySpeechStatus.y+legacySpeechStatus.height<=legacyReaderBody.height
    // Held owner attachment only. The owner verifies the actual recipient
    // before subscribe; this mount never transfers another client's lease.
    // The shell supplies the existing ForestW preference owner. Settings
    // recipient custody is independent of conversation/audio input custody.
    // No preference store, inventory scan or automatic LOAD/SAVE here.
    property var preferenceOwner: null
    // C1: explicit text-only development connection, never startup dispatch.
    // No protected journal, tool, attachment, audio or resource-policy grant.
    property bool allowDevelopmentChat: false
    property bool developmentRequested: false
    property var developmentOwner: null
    readonly property bool developmentStartAvailable: allowDevelopmentChat && menuOpen
        && heldCompactPreview && heldPreviewMounted
        && !!compactPreviewLoader.item && compactPreviewLoader.item.surface==="CHAT"
        && (!heldPreviewOwner || heldPreviewOwner===developmentOwner)
        && !heldPreviewAttaching && !heldPreviewDetaching && !heldPreviewDetachUnknown
        && !compactAudioCoordinator.occupied && !compactAudioCoordinator.held
        && (!developmentRequested || (!!developmentRuntimeLoader.item && developmentRuntimeLoader.item.reaped))
    function refreshDevelopmentChat() {
        const view=compactPreviewLoader.item;
        if(view && developmentOwner && heldPreviewOwner===developmentOwner)
            view.conversationClient.refresh();
    }
    function endDevelopmentChat() {
        if (!developmentRequested) return;
        const host=developmentRuntimeLoader.item;
        if (developmentOwner && heldPreviewOwner===developmentOwner && !releaseHeldPreviewOwner()) {
            if(host && !host.reaped)host.end();
            return;
        }
        developmentOwner=null;
        if(host && !host.reaped)host.end();
        else developmentRequested=false;
    }
    function startDevelopmentChat(view) {
        if(!developmentStartAvailable || view!==compactPreviewLoader.item) return false;
        if(developmentRequested) {
            endDevelopmentChat();
            if(developmentRequested || heldPreviewOwner) return false;
        }
        developmentRequested=true;
        return true;
    }
    function attachDevelopmentChat(host) {
        const view=compactPreviewLoader.item, identity=host.runtimeIdentity;
        if (!developmentRequested || host!==developmentRuntimeLoader.item || !host.ready
                || !identity || identity.admission!=="DEVELOPMENT_LOCAL"
                || !menuOpen || !heldCompactPreview || !heldPreviewMounted || !view
                || view.surface!=="CHAT" || heldPreviewOwner || developmentOwner) {
            host.end();return false;
        }
        const binding={ownerId:identity.ownerId,sessionId:"dev-"+identity.ownerId,
            treeKey:"CHERRY",revision:0,model:"Cherry:Tree"};
        const owner=SharedOwner.createOwner(host,binding,
            function(v,b) {return developmentRequested && developmentOwner===owner
                && host===developmentRuntimeLoader.item && v===view
                && v===compactPreviewLoader.item && menuOpen && heldCompactPreview && v.visible;},
            function(v) {return v===view?v.chatRevision:-1;},true);
        developmentOwner=owner;
        if(!attachHeldPreviewOwner(owner,binding.sessionId,
                function(o,v,session){return o===owner && v===view && session===binding.sessionId;},true)
                || !owner.start()) {
            endDevelopmentChat();return false;
        }
        refreshDevelopmentChat();
        return true;
    }
    property var heldPreviewOwner: null
    property var heldPreviewSubscription: null
    property var heldPreviewClient: null
    property var heldPreviewLease: null
    property bool heldPreviewDetaching: false
    property bool heldPreviewDetachUnknown: false
    property bool heldPreviewAttaching: false
    readonly property bool heldPreviewBound: compactAudioBinding.bound
    function attachHeldPreviewOwner(owner,session,authorize,authorized) {
        const view=compactPreviewLoader.item;
        if (authorized!==true || !heldCompactPreview || !menuOpen || !heldPreviewMounted
                || heldPreviewOwner || heldPreviewAttaching || heldPreviewDetaching || heldPreviewDetachUnknown || !view || !owner || !owner.client
                || typeof authorize!=="function" || compactAudioCoordinator.occupied
                || typeof session!=="string" || !session.trim()) return false;
        const client=owner.client;
        if (typeof client.subscribe!=="function" || typeof client.acquire!=="function"
                || typeof client.detach!=="function" || typeof client.verifyLease!=="function"
                || typeof client.verifyDraft!=="function") return false;
        heldPreviewAttaching=true;
        let sub=null, accepted=false;
        try {
            if (authorize(owner,view,session)!==true || !menuOpen
                    || !heldCompactPreview || compactPreviewLoader.item!==view) return false;
            sub=client.subscribe(view);
            if (!sub) return false;
            const lease=client.acquire(sub);
            if (!lease || !client.verifyLease(sub,lease) || !menuOpen
                    || owner.client!==client || compactPreviewLoader.item!==view) return false;
            heldPreviewOwner=owner; heldPreviewSubscription=sub;
            heldPreviewClient=client; heldPreviewLease=lease;
            view.conversationClient.ownerClient=client;
            view.conversationClient.subscription=sub;
            view.conversationClient.inputLease=lease;
            view.viewLease=lease;
            view.inputReady=true;
            // No audio grant, no reply resolver and no dispatch in this slice.
            view.allowedActions=[];
            if (owner===developmentOwner && developmentRequested) {
                view.allowedActions=["SEND","STOP_REPLY"];
                accepted=true;
            } else accepted=compactAudioBinding.bindSharedOwner(owner,sub,lease,session,null,true);
            return accepted;
        } catch (_) { return false; }
        finally {
            heldPreviewAttaching=false;
            if (!accepted) {
                if (heldPreviewOwner===owner) releaseHeldPreviewOwner();
                else if (sub) {
                    // Even a partially attached subscription needs an exact
                    // retirement acknowledgement. Keep failed cleanup held.
                    heldPreviewOwner=owner; heldPreviewSubscription=sub;
                    heldPreviewClient=client; heldPreviewLease=null;
                    releaseHeldPreviewOwner();
                }
            }
        }
    }
    // The canonical host notifies us when ownership changes independently
    // of QML (transfer, recipient revocation, owner replacement). Never
    // acquire a new lease or retain old controls on that notification.
    function notifyHeldPreviewAuthorityChanged(candidateOwner) {
        if (!heldPreviewOwner || candidateOwner!==heldPreviewOwner
                || heldPreviewAttaching || heldPreviewDetaching || heldPreviewDetachUnknown) return false;
        const owner=heldPreviewOwner,client=heldPreviewClient,sub=heldPreviewSubscription;
        const lease=heldPreviewLease,view=compactPreviewLoader.item;
        let valid=false;
        try {
            valid=!!view && !!client && owner.client===client && !!sub && !!lease
                && view.viewLease===lease && view.conversationClient.ownerClient===client
                && view.conversationClient.subscription===sub && client.verifyLease(sub,lease)===true;
        } catch (_) {}
        if (!valid || (owner!==developmentOwner && !compactAudioBinding.bound)) {
            releaseHeldPreviewOwner();
            return false;
        }
        return owner===developmentOwner ? true : compactAudioBinding.notifyReviewAuthorityChanged(candidateOwner);
    }
    function releaseHeldPreviewOwner() {
        const owner=heldPreviewOwner, sub=heldPreviewSubscription, client=heldPreviewClient;
        if (!owner || !sub || !client || heldPreviewDetaching || heldPreviewDetachUnknown) return false;
        heldPreviewDetaching=true;
        // Fence the view first. Detach only the exact original client and
        // subscription, not whichever client the owner happens to expose now.
        compactAudioBinding.unbind();
        const view=compactPreviewLoader.item;
        if (view) {
            view.inputReady=false; view.allowedActions=[]; view.viewLease=null;
            view.committedReplyRef=null;
            view.conversationClient.inputLease=null;
            view.conversationClient.subscription=null;
            view.conversationClient.ownerClient=null;
            view.conversationClient.refresh();
        }
        let detached=false;
        try { detached=client.detach(sub)===true; }
        catch (_) {}
        finally {
            // A refused/uncertain detach cannot establish custody release.
            // Retain the original pair, with all controls fenced.
            if (detached) {
                heldPreviewOwner=null; heldPreviewSubscription=null;
                heldPreviewClient=null; heldPreviewLease=null;
            } else heldPreviewDetachUnknown=true;
            heldPreviewDetaching=false;
        }
        return detached;
    }
    // Read-only preference check. Never use the settings mutation grant
    // or preference storage as an audio or settlement authority.
    function verifyHeldSpokenReplyPreference(owner,lease,session,view,token) {
        const source=preferenceOwner, observation=source ? source.cherryPreferenceObservation : null;
        if (!source || !observation || typeof source.verifyCherrySpokenReplyPreference!=="function"
                || !Number.isSafeInteger(token) || token<=0
                || !Number.isSafeInteger(observation.revision) || observation.revision<0
                || !observation.trees || !observation.trees.CHERRY
                || observation.trees.CHERRY.spokenReplies!==true) return false;
        const revision=observation.revision;
        function current() {
            return root.preferenceOwner===source && source.cherryPreferenceObservation===observation
                && observation.revision===revision && observation.trees.CHERRY.spokenReplies===true
                && root.menuOpen && root.heldCompactPreview && root.heldPreviewMounted
                && !root.heldPreviewDetaching && !root.heldPreviewDetachUnknown
                && owner===root.heldPreviewOwner && lease===root.heldPreviewLease
                && !!view && view===compactPreviewLoader.item && view.visible
                && view.surface==="CHAT" && view.inputReady && view.viewLease===lease
                && compactAudioBinding.boundOwner===owner && compactAudioBinding.boundLease===lease
                && compactAudioBinding.boundView===view && compactAudioBinding.sessionId===session
                && compactAudioBinding.permitted("CHAT",view.currentRevision(),"TALK");
        }
        if (!current()) return false;
        try {
            return source.verifyCherrySpokenReplyPreference(observation,revision,function(o,r,tree) {
                return o===observation && r===revision && tree==="CHERRY" && current();
            })===true && current();
        } catch (_) { return false; }
    }
    // Local engine configuration only. No service start, preference write,
    // model acquisition or conversation admission.
    readonly property bool compactEngineIdle: speech.engineSelectionReady
        && !voiceSession.active && !voiceSession.blocked && !voiceInput.busy
        && !reviewedTranscript && !compactAudioCoordinator.occupied && !compactAudioCoordinator.held
        && !heldPreviewAttaching && !heldPreviewDetaching && !heldPreviewDetachUnknown
    readonly property var compactEngineObservation: observeCompactEngine(
        compactPreviewLoader.item, menuOpen, heldCompactPreview, heldPreviewMounted,
        compactPreviewLoader.item ? compactPreviewLoader.item.surfaceEpoch : -1,
        compactPreviewLoader.item ? compactPreviewLoader.item.surface : "",
        compactPreviewLoader.item ? compactPreviewLoader.item.visible : false,
        speech.selectedEngine, compactEngineIdle)
    function observeCompactEngine(view,open,preview,mounted,epoch,surface,visible,engine,idle) {
        if (!view || !open || !preview || !mounted || !visible || !["CHAT","VOICE"].includes(surface)
                || !Number.isSafeInteger(epoch) || epoch<0 || !speech.engines.includes(engine)) return null;
        return Object.freeze({engine:engine,selectable:idle===true});
    }
    function selectCompactEngine(view,observation,target) {
        if (!view || view!==compactPreviewLoader.item || !menuOpen || !heldCompactPreview
                || !heldPreviewMounted || !view.visible || !["CHAT","VOICE"].includes(view.surface)
                || !observation || observation!==compactEngineObservation
                || observation.selectable!==true || !compactEngineIdle
                || observation.engine!==speech.selectedEngine
                || !speech.engines.includes(target) || target===observation.engine) return false;
        // When an attached conversation recipient exists, do not use an
        // expired lease to exercise local settings controls.
        if (heldPreviewOwner) {
            const client=heldPreviewClient, sub=heldPreviewSubscription, lease=heldPreviewLease;
            try {
                if (!client || heldPreviewOwner.client!==client || !sub || !lease
                        || view.viewLease!==lease || view.conversationClient.ownerClient!==client
                        || view.conversationClient.subscription!==sub || client.verifyLease(sub,lease)!==true) return false;
            } catch (_) { return false; }
            if (heldPreviewClient!==client || heldPreviewSubscription!==sub || heldPreviewLease!==lease) return false;
        }
        if (view!==compactPreviewLoader.item || observation!==compactEngineObservation
                || !compactEngineIdle || !["CHAT","VOICE"].includes(view.surface) || !view.visible
                || speech.selectedEngine!==observation.engine) return false;
        return speech.selectEngine(observation.engine,target);
    }
    readonly property bool previewSwitchIdle: !voiceSession.active
        && !voiceSession.blocked && !voiceInput.busy && !reviewedTranscript
        && !speech.busy && !speech.workerOutstanding && !speech.retirementUnknown
        && !compactAudioCoordinator.occupied && !compactAudioCoordinator.held
        && !heldPreviewOwner && !heldPreviewAttaching && !heldPreviewBound
        && !heldPreviewDetaching && !heldPreviewDetachUnknown
    function applyPreviewMode(enabled, visibleRequest) {
        if (typeof enabled !== "boolean" || typeof visibleRequest !== "boolean"
                || menuOpen !== visibleRequest || !previewSwitchIdle) return false;
        heldCompactPreview = enabled;
        return true;
    }
    function selectHeldCompactPreview(enabled) {
        return applyPreviewMode(enabled, false);
    }
    function requestVisiblePreviewMode(enabled) {
        return applyPreviewMode(enabled, true);
    }
    // Local editor READ is not a conversation lease or a provider grant.
    // Only the currently visible standalone VOICE editor can request it.
    property var localReaderCustody: null
    readonly property var localReaderMount: observeLocalReader(
        compactPreviewLoader.item, menuOpen, heldCompactPreview, heldPreviewMounted,
        heldPreviewOwner, heldPreviewAttaching, heldPreviewDetaching, heldPreviewDetachUnknown,
        compactPreviewLoader.item ? compactPreviewLoader.item.surface : "",
        compactPreviewLoader.item ? compactPreviewLoader.item.surfaceEpoch : -1,
        compactPreviewLoader.item ? compactPreviewLoader.item.visible : false)
    function observeLocalReader(view,open,preview,mounted,owner,attaching,detaching,unknown,surface,epoch,visible) {
        if (!view || !open || !preview || !mounted || owner || attaching || detaching || unknown
                || !visible || surface!=="VOICE" || !Number.isSafeInteger(epoch)) return null;
        return Object.freeze({view:view,epoch:epoch});
    }
    readonly property bool localReaderCanRead: !!localReaderMount
        && !voiceSession.active && !voiceSession.blocked && !voiceInput.busy
        && !speech.busy && !speech.retirementUnknown && !reviewedTranscript
        && (!compactAudioCoordinator.occupied
            ? !speech.workerOutstanding
            : localReaderCustody===localReaderMount && !compactAudioCoordinator.held
                && !compactAudioCoordinator.revoking && speech.warm)
    readonly property bool localReaderCanStop: !!localReaderMount
        && localReaderCustody===localReaderMount && compactAudioCoordinator.occupied
        && !compactAudioCoordinator.held && !compactAudioCoordinator.revoking
    function requestLocalReader(view,capture,action) {
        const ticket=localReaderMount;
        if (!ticket || !capture || capture.mount!==ticket || ticket.view!==view
                || view!==compactPreviewLoader.item || view.surface!=="VOICE"
                || !view.visible || ticket.epoch!==view.surfaceEpoch) return false;
        if (action==="STOP_AUDIO")
            return localReaderCanStop && retireLocalReader();
        if (["READ","READ_SEEKABLE"].indexOf(action)<0 || !localReaderCanRead || capture.revision!==view.currentRevision()
                || capture.text!==view.currentText() || !capture.text.trim()) return false;
        localReaderCustody=ticket;
        const accepted=compactAudioCoordinator.routeSurface(ticket,ticket,
            "cherry-local-reader","VOICE",action,capture.text,true);
        if (!compactAudioCoordinator.occupied) localReaderCustody=null;
        return accepted;
    }
    // The transport's presentation never owns another player. Each gesture
    // captures the visible editor mount and the original playback run.
    property bool seekableReaderPreferred: true
    property var deckRun: null
    readonly property var legacyDeckMount: menuOpen && !heldCompactPreview
        ? Object.freeze({legacy:true}) : null
    function clearReaderDraft(view) {
        const mount=deckMount(view);
        if (!mount) return false;
        // CLEAR is explicit local cancellation, never a conversation STOP.
        if (view) {
            if (localReaderCustody===mount && !compactAudioCoordinator.revoking)
                retireLocalReader();
            return view.edit("");
        }
        if (!voiceSession.active && (speech.busy || speech.warm) && speech.state!=="STOPPING")
            speech.stop();
        legacyDraftEditor.clear();
        reviewedTranscript="";
        return true;
    }
    function deckMount(view) {
        return view ? (view===compactPreviewLoader.item ? localReaderMount : null) : legacyDeckMount;
    }
    function deckCanStart(view, text) {
        if (!deckMount(view) || typeof text!=="string" || !text.trim()
                || text.indexOf("\u0000")>=0 || text.length>(seekableReaderPreferred?4096:65536)) return false;
        if (view ? !localReaderCanRead : (voiceSession.active || voiceSession.blocked || voiceInput.busy
                || speech.busy || speech.retirementUnknown || compactAudioCoordinator.occupied
                || compactAudioCoordinator.held || (speech.workerOutstanding && !speech.warm))) return false;
        return !seekableReaderPreferred || speech.engineSelectionReady;
    }
    function deckOwnsPlayback(view) {
        const mount=deckMount(view);
        return !!mount && !!deckRun && (view?deckRun.mount===mount:deckRun.mount.legacy===true)
            && speech.seekableActive && (!view || (localReaderCustody===mount
                && compactAudioCoordinator.current(mount,mount,"READ")));
    }
    function deckCanStop(view) {
        return !!deckMount(view) && (view ? localReaderCanStop
            : voiceSession.active ? !voiceSession.blocked && voiceSession.phase!=="CLOSING"
                : (speech.busy || speech.warm) && speech.state!=="STOPPING");
    }
    function captureDeck(view,action,seconds) {
        const mount=deckMount(view);
        if (!mount) return null;
        return Object.freeze({mount:mount,run:deckRun,action:action,seconds:seconds,
            preferred:seekableReaderPreferred,revision:view?view.currentRevision():-1,
            text:action==="START"?(view?view.currentText():legacyDraftEditor.text):""});
    }
    function requestDeck(view,capture) {
        if (!capture || capture.mount!==deckMount(view) || capture.run!==deckRun
                || capture.preferred!==seekableReaderPreferred) return false;
        const action=capture.action;
        if (action==="CLEAR") return clearReaderDraft(view);
        if (action==="START") {
            if (view && capture.revision!==view.currentRevision()
                    || capture.text!==(view?view.currentText():legacyDraftEditor.text)
                    || !deckCanStart(view,capture.text)) return false;
            const prior=deckRun;
            deckRun=Object.freeze({mount:capture.mount});
            const accepted=view ? requestLocalReader(view,capture,seekableReaderPreferred?"READ_SEEKABLE":"READ")
                : seekableReaderPreferred?speech.speakSeekable(capture.text):speech.speak(capture.text);
            if (!accepted) deckRun=prior;
            return accepted;
        }
        if (action==="STOP") {
            if (!deckCanStop(view)) return false;
            if (view) return retireLocalReader();
            if (voiceSession.active) voiceSession.control("STOP", false);
            else speech.stop();
            return true;
        }
        if (action==="MODE") {
            if (!speech.engineSelectionReady || voiceSession.active || voiceInput.busy
                    || compactAudioCoordinator.occupied) return false;
            seekableReaderPreferred=!seekableReaderPreferred;
            return true;
        }
        if (!deckOwnsPlayback(view) || !speech.playbackReady) return false;
        if (action==="REWIND" || action==="FORWARD")
            return speech.requestPlayback("SEEK",speech.playbackPosition+(action==="REWIND"?-10:10));
        if (action==="SEEK" && typeof capture.seconds==="number" && Number.isFinite(capture.seconds))
            return speech.requestPlayback("SEEK",capture.seconds);
        return ["PLAY","PAUSE"].indexOf(action)>=0 && speech.requestPlayback(action);
    }
    function retireLocalReader() {
        const ticket=localReaderCustody;
        if (!ticket) return false;
        if (!compactAudioCoordinator.occupied) { localReaderCustody=null; return true; }
        if (compactAudioCoordinator.owner!==ticket || compactAudioCoordinator.lease!==ticket) return false;
        return compactAudioCoordinator.revoke(ticket,ticket);
    }
    onLocalReaderMountChanged: if (localReaderCustody && localReaderCustody!==localReaderMount) retireLocalReader()
    // No default recorder. Only an admitted host may provide this broker.
    property var microphoneHost: null
    // Default for other mounts is unchanged; the physical Cherry deck
    // may additionally withhold access to the already-approved broker.
    property bool microphoneCapsuleSeated: true
    onMicrophoneCapsuleSeatedChanged: if (!microphoneCapsuleSeated && voiceSession.active)
        voiceSession.control("MUTE",false)
    property string reviewedTranscript: ""
    // Candidate Forest host seam; default null keeps TALK unavailable.
    // The original Forest owner must verify session/tree, admission and receipts.
    property var voiceConversationHost: null
    property var voiceOwner: null
    readonly property bool voiceHostReady: voiceConversationHost !== null
        && voiceConversationHost.ready === true
    readonly property bool talkAvailable: menuOpen && !heldCompactPreview && voiceHostReady && !voiceSession.active
        && !voiceSession.blocked && voiceInput.available && !reviewedTranscript
        && !speech.busy && !speech.retirementUnknown
        && (!speech.workerOutstanding || speech.warm)
    signal talkRequested(var owner)
    signal voiceSubmitRequested(var owner, var request)
    signal voiceCancelRequested(var owner, var request)
    signal voiceResumeRequested(var owner, bool unmute)
    function startVoiceConversation(owner, sessionId, treeId, authorized) {
        if (!talkAvailable || owner !== voiceConversationHost || authorized !== true)
            return false;
        voiceOwner = owner;
        const started = voiceSession.start(sessionId, treeId, true);
        if (!started) voiceOwner = null;
        return started;
    }
    function acceptVoiceForestEvent(owner, event) {
        if (!voiceSession.active || !voiceOwner || owner !== voiceOwner) return false;
        return voiceSession.forestEvent(event);
    }
    function resumeVoiceConversation(owner, unmute, authorized) {
        if (!menuOpen || !voiceHostReady || !voiceOwner || owner !== voiceOwner
                || owner !== voiceConversationHost || authorized !== true
                || voiceSession.phase !== "PAUSED" || !voiceSession.machine.rearm)
            return false;
        return voiceSession.control(unmute ? "UNMUTE" : "RESUME", true);
    }
    onVoiceConversationHostChanged: {
        if (!heldCompactPreview && voiceSession.active && voiceOwner !== voiceConversationHost)
            voiceSession.control("END", false);
    }
    onVoiceHostReadyChanged: {
        if (!heldCompactPreview && !voiceHostReady && voiceSession.active) voiceSession.control("END", false);
    }
    onMenuOpenChanged: {
        if (!menuOpen) {
            if (heldCompactPreview) { retireLocalReader(); endDevelopmentChat(); releaseHeldPreviewOwner(); return; }
            if (voiceSession.active) voiceSession.control("END", false);
            else if (voiceInput.busy) voiceInput.cancel();
        }
    }
    onHeldCompactPreviewChanged: if (!heldCompactPreview) { endDevelopmentChat(); releaseHeldPreviewOwner(); }
    // One speech service and one fixed dock; independent reader surface.
    property string chassisLevel: "compact"
    property int customSizeTick: -1
    readonly property int sizeTick: customSizeTick >= 0 ? customSizeTick
        : chassisLevel === "fullscreen" ? 100 : chassisLevel === "expanded" ? 33 : 0
    property bool dimensionLocked: false
    property var geometryStore: null
    property bool geometryRecovered: false
    property bool keepOpen: false
    property bool startupReopen: false
    property bool startupVisibilityTouched: false
    readonly property bool geometryReady: !geometryStore || geometryRecovered
    readonly property string geometryStorageState: geometryStore ? geometryStore.storageState : "unavailable"
    readonly property var savedGeometry: geometryStore && screen
        ? geometryStore.recordForOutput("cherry", screen.name) : null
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
        return geometryStore.save("cherry", {level:storedLevel, position:requestedPosition,
            positionLocked:positionLocked, dimensionLocked:dimensionLocked,
            keepOpen:keepOpen, startupReopen:startupReopen});
    }
    function setLifecyclePreferences(keep,reopen) {
        if (!menuOpen || !geometryReady || typeof keep !== "boolean" || typeof reopen !== "boolean") return false;
        keepOpen = keep;
        startupReopen = reopen;
        return true;
    }
    // Deliberate local prefill only. No owner attach, send, audio or model start.
    function openSelectedTextDraft(text) {
        if (typeof text !== "string" || !text.length || !heldCompactPreview
                || (developmentRequested && !heldPreviewOwner) || heldPreviewAttaching || heldPreviewDetaching
                || heldPreviewDetachUnknown || compactAudioCoordinator.occupied
                || compactAudioCoordinator.held || voiceInput.busy || speech.busy)
            return false;
        if (!menuOpen && !toggle()) return false;
        const view = compactPreviewLoader.item;
        if (!heldPreviewMounted || !view || view.surface !== "CHAT"
                || typeof view.beginSelectedTextDraft !== "function") return false;
        return view.beginSelectedTextDraft(text);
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

    property bool positionLocked: false
    property var requestedPosition: null
    readonly property var positionOutput: screen ? ({x: 0, y: 0, width: viewportWidth, height: viewportHeight}) : null
    // Reserve the bottom dock strip; the full reader footprint includes glow gutters.
    readonly property var positionArea: screen ? ({x: 10, y: 10, width: viewportWidth - 20, height: viewportHeight - 90}) : null
    readonly property var positionFootprint: ({width: readerWindow.implicitWidth, height: readerWindow.implicitHeight})
    // Old frame ended 205px from right and 90px from bottom.
    // The independent window adds 10px gutters around that same frame.
    readonly property var defaultPosition: ({x: viewportWidth - 195 - positionFootprint.width,
                                            y: viewportHeight - 80 - positionFootprint.height})
    readonly property var resolvedPosition: requestedPosition && screen && requestedPosition.output === screen.name
        ? PositionPolicy.leftBottomMargins(positionOutput, positionArea, positionFootprint, requestedPosition) : null
    readonly property var resolvedDefault: PositionPolicy.leftBottomMargins(positionOutput, positionArea, positionFootprint, defaultPosition)
    readonly property bool manualPositionActive: !!resolvedPosition && resolvedPosition.ok
    readonly property int effectiveLeft: manualPositionActive ? resolvedPosition.left : resolvedDefault.ok ? resolvedDefault.left : 10
    readonly property int effectiveBottom: manualPositionActive ? resolvedPosition.bottom : resolvedDefault.ok ? resolvedDefault.bottom : 80
    function requestPosition(output, x, y) {
        if (!menuOpen || !geometryReady || positionLocked || !screen || screen.name !== output) return false;
        const target = PositionPolicy.leftBottomMargins(positionOutput, positionArea, positionFootprint, {x:x,y:y});
        if (!target.ok) return false;
        requestedPosition = {output:output, x:Math.round(target.x), y:Math.round(target.y)};
        return true;
    }
    function resetPosition(){if(!menuOpen||!geometryReady||positionLocked)return false;requestedPosition=null;return true;}
    function requestLocks(lockPosition, lockDimensions) {
        if (!menuOpen || !geometryReady || typeof lockPosition !== "boolean" || typeof lockDimensions !== "boolean") return false;
        if (lockPosition && !positionLocked) {
            if (!screen || !requestPosition(screen.name, effectiveLeft, viewportHeight - effectiveBottom - positionFootprint.height)) return false;
        }
        positionLocked = lockPosition;
        dimensionLocked = lockDimensions;
        return true;
    }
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
    readonly property int viewportWidth: screen && screen.width > 0 ? screen.width : 635
    readonly property int viewportHeight: screen && screen.height > 0 ? screen.height : 530
    // Clamp the legacy footprints before interpolation so short displays
    // cannot produce a shrinking segment or move the reader outside its area.
    function legacyFootprint(level) {
        const targetWidth = level === "compact" ? 562 : level === "expanded" ? 1000 : viewportWidth;
        const targetHeight = level === "compact" ? 440 : level === "expanded" ? 800 : viewportHeight;
        return {
            width: Math.max(1, Math.min(targetWidth, screen ? viewportWidth - 73 : 562) - 122),
            height: Math.max(1, Math.min(targetHeight, screen ? viewportHeight - 90 : 440) - 70)
        };
    }
    readonly property var sizeStops: {
        const compact = legacyFootprint("compact");
        const expanded = legacyFootprint("expanded");
        const full = legacyFootprint("fullscreen");
        return [
            { tick: 0, label: "COMPACT", width: compact.width, height: compact.height },
            { tick: 33, label: "EXPANDED", width: expanded.width, height: expanded.height },
            { tick: 67, label: "WIDE", width: Math.round((expanded.width + full.width) / 2),
                height: Math.round((expanded.height + full.height) / 2) },
            { tick: 100, label: "FULL", width: full.width, height: full.height }
        ];
    }
    readonly property var readerFootprint: customSizeTick < 0 ? legacyFootprint(chassisLevel)
        : ResizeCurve.sample(customSizeTick, sizeStops);


    Component.onCompleted: Qt.callLater(root.recoverGeometry)

    // Observation only: expose bounded lifecycle values, never the service
    // object, its request text, or execution methods.
    readonly property string tomographVoiceState: speech.state
    readonly property bool tomographVoiceBusy: speech.busy
    // Only Cherry's existing development loader; never an aggregate Forest claim.
    readonly property string tomographCherryRuntimeOutcome: developmentRuntimeLoader.item
        ? developmentRuntimeLoader.item.outcome : "NOT_MOUNTED"
    readonly property string tomographVoiceSessionPhase: voiceSession.phase
    readonly property string tomographVoiceCoordinatorState: compactAudioCoordinator.held ? "HELD"
        : compactAudioCoordinator.revoking ? "REVOKING"
        : compactAudioCoordinator.transitioning ? "TRANSITIONING"
        : compactAudioCoordinator.resolvingReply ? "RESOLVING_REPLY"
        : compactAudioCoordinator.mode || "IDLE"
    // Retain the original process outside the compact view until retirement.
    Loader {
        id: developmentRuntimeLoader
        active: root.developmentRequested
        sourceComponent: Component {
            ForestServices.ForestRuntimeProcess {
                // No file writes or database in C1. No user home is exposed
                // as the child's HOME/TMPDIR; the operator service is separate.
                privateDirectory: "/"
            }
        }
        onLoaded: if(!item.start(1,true)) root.developmentRequested=false
    }
    Connections {
        target: developmentRuntimeLoader.item
        function onReadyChanged(){if(target.ready)root.attachDevelopmentChat(target);}
        function onObserved(e,r){if(root.developmentOwner)root.developmentOwner.transport.observed(target,e,r);root.refreshDevelopmentChat();}
        function onSubmissionFinished(e,r){if(root.developmentOwner)root.developmentOwner.transport.submissionFinished(target,e,r);root.refreshDevelopmentChat();}
        function onAttachmentFinished(e,c,r){if(root.developmentOwner)root.developmentOwner.transport.attachmentFinished(target,e,c,r);root.refreshDevelopmentChat();}
        function onSnapshotReceived(e,c,s){if(root.developmentOwner)root.developmentOwner.transport.receive(target,e,c,s);root.refreshDevelopmentChat();}
        function onCancellationFinished(e,r){if(root.developmentOwner)root.developmentOwner.transport.cancellationFinished(target,e,r);root.refreshDevelopmentChat();}
        function onStopFinished(e,c,r){if(root.developmentOwner)root.developmentOwner.transport.stopFinished(target,e,c,r);root.refreshDevelopmentChat();}
        function onFault(e,c){if(root.developmentOwner)root.developmentOwner.transport.fault(target,e,c);root.refreshDevelopmentChat();}
        function onFinished(){root.refreshDevelopmentChat();if(target.reaped && !root.developmentOwner)root.developmentRequested=false;}
    }
    Speech.HyperVoiceService { id: speech }
    Speech.HyperVoiceInputService {
        id: voiceInput
        microphoneHost: root.microphoneHost
        capturePathSeated: root.microphoneCapsuleSeated
        onTranscriptReady: text => {
            if (!voiceSession.active && !root.heldCompactPreview) root.reviewedTranscript = text;
        }
    }
    Speech.HyperVoiceSession {
        id: voiceSession
        inputService: voiceInput
        speechService: speech
        onSubmitRequested: request => {
            if (root.voiceOwner) root.voiceSubmitRequested(root.voiceOwner, request);
        }
        onCancelTurnRequested: request => {
            if (root.voiceOwner) root.voiceCancelRequested(root.voiceOwner, request);
        }
        onActiveChanged: if (!active) root.voiceOwner = null
    }

    // The compact mount reuses the original physical services. No audio
    // actions are granted by attachHeldPreviewOwner, and no original turn
    // dispatch or settlement authority is installed by this held slice.
    Speech.HyperVoiceModeCoordinator {
        id: compactAudioCoordinator
        inputService: voiceInput
        speechService: speech
        talkSession: voiceSession
        onOccupiedChanged: if (!occupied) root.localReaderCustody=null
    }
    Connections {
        target: speech
        function onSpeechRetired(clean) {
            root.deckRun=null;
            if (clean && root.localReaderCustody) root.retireLocalReader();
        }
    }
    Speech.HyperVoiceSurfaceBinding {
        id: compactAudioBinding
        coordinator: compactAudioCoordinator
        surfaceView: compactPreviewLoader.item
        spokenReplyPreference: function(o,l,s,v,t) {
            return root.verifyHeldSpokenReplyPreference(o,l,s,v,t);
        }
    }

    ForestUI.CherryPreferenceBinding {
        owner: root.preferenceOwner
        surfaceView: compactPreviewLoader.item
        hostActive: root.menuOpen && root.heldCompactPreview && root.heldPreviewMounted
            && !root.heldPreviewDetachUnknown && !root.heldPreviewDetaching
        verifyRecipient: function(o,v) {
            return !!o && o===root.preferenceOwner && !!v && v===compactPreviewLoader.item
                && root.menuOpen && root.heldCompactPreview && root.heldPreviewMounted
                && !root.heldPreviewDetachUnknown && !root.heldPreviewDetaching
                && v.visible
                && ((v.surface==="CHAT" && ((v.modelPopupOpen && v.preferenceScope==="MODELS")
                    || (v.coffeeExpanded && !v.modelPopupOpen && v.preferenceScope==="COFFEE")))
                    || (["CHAT","VOICE"].indexOf(v.surface)>=0 && v.voicePopupOpen && v.preferenceScope==="VOICE"));
        }
    }

    // Both reader surfaces instantiate the same transport artwork and gesture
    // routing. The compact loader supplies its exact visible recipient.
    Component {
        id: readerTransport
        Rectangle {
            id: deck
            objectName: "cherryAudioTransport"
            property var compactView: null
            property bool chatTransport: false
            readonly property bool ownsPlayback: chatTransport ? !!compactAudioBinding.chatPlaybackRun : root.deckOwnsPlayback(compactView)
            readonly property bool controlsReady: ownsPlayback && speech.playbackReady
            readonly property bool paused: ownsPlayback && speech.playbackPaused
            readonly property string draft: compactView?compactView.currentText():legacyDraftEditor.text
            readonly property bool canStart: !chatTransport && root.deckCanStart(compactView,draft)
            readonly property bool canStop: chatTransport ? !!compactAudioBinding.chatAudioObservation
                && compactAudioBinding.chatAudioObservation.canStop && !!compactView
                && compactView.allowedActions.indexOf("STOP_AUDIO")>=0 : root.deckCanStop(compactView)
            readonly property real position: ownsPlayback?speech.playbackPosition:0
            readonly property real duration: ownsPlayback?speech.playbackDuration:0
            readonly property real keyScale: Math.max(0.15,Math.min(0.60,(width-24)/420))
            implicitHeight: 28+62*keyScale
            color: "#14041C"
            border.color: Colors.cyan
            border.width: 1
            function stamp(seconds) {
                const s=Math.max(0,Math.floor(seconds));
                return String(Math.floor(s/60)).padStart(2,"0")+":"+String(s%60).padStart(2,"0");
            }
            function capture(action,seconds) {
                if(!chatTransport)return root.captureDeck(compactView,action,seconds);
                const run=compactAudioBinding.chatPlaybackRun;
                return run&&compactView===compactAudioBinding.boundView
                    ? Object.freeze({run:run,action:action,seconds:seconds,input:compactView.captureEditorSelection()}) : null;
            }
            function perform(capture) {
                if(!chatTransport)return root.requestDeck(compactView,capture);
                if(!capture||!capture.run||capture.run!==compactAudioBinding.chatPlaybackRun
                    ||compactView!==compactAudioBinding.boundView||!compactView.currentCapture(capture.input))return false;
                if(capture.action==="STOP")
                    return compactView.request("STOP_AUDIO",capture.input.lease,"CHAT",capture.input);
                return compactAudioBinding.controlChatPlayback(capture.run,capture.action,capture.seconds);
            }
            Rectangle {
                id: timeline
                x:4; y:4; width:Math.max(0,parent.width-8); height:20
                color:"#0C0211"; border.color:"#2A1434"
                GohuText {
                    x:4; y:1; font.pixelSize:9; color:Colors.cyan
                    text:deck.stamp(deck.position)
                }
                GohuText {
                    anchors.right:parent.right; anchors.rightMargin:4; y:1
                    font.pixelSize:9; color:Colors.cyan
                    text:deck.duration>0?deck.stamp(deck.duration):"--:--"
                }
                ActionButton {
                    anchors.horizontalCenter:parent.horizontalCenter
                    y:1; width:76; height:11
                    visible:!deck.chatTransport
                    label:root.seekableReaderPreferred?"SEEKABLE":"DIRECT READ"
                    labelPixelSize:8; accentColor:Colors.orange
                    softGlowEnabled:false; contentGlowEnabled:false
                    available:speech.engineSelectionReady && !voiceSession.active
                        && !voiceInput.busy && !compactAudioCoordinator.occupied
                    onLeftClicked: deck.perform(deck.capture("MODE"))
                }
                Rectangle {
                    id: track
                    x:4; y:14; width:Math.max(0,parent.width-8); height:3
                    color:"#3D3746"
                    Rectangle { width:parent.width*(deck.duration>0?Math.min(1,deck.position/deck.duration):0)
                        height:parent.height; color:Colors.cyan }
                    MouseArea {
                        anchors.fill:parent; anchors.topMargin:-2; anchors.bottomMargin:-2
                        enabled:deck.controlsReady && deck.duration>0
                        property var captured:null
                        onPressed: mouse => captured=deck.capture("SEEK",Math.max(0,Math.min(1,mouse.x/width))*deck.duration)
                        onClicked: { deck.perform(captured); captured=null; }
                        onCanceled: captured=null
                    }
                }
            }
            Row {
                anchors.horizontalCenter:parent.horizontalCenter
                y:26; spacing:4
                Repeater {
                    model:[{symbol:"rewind",action:"REWIND",name:"Rewind 10 seconds"},
                           {symbol:"play",action:"PLAY",name:"Play or resume"},
                           {symbol:"pause",action:"PAUSE",name:"Pause"},
                           {symbol:"stop",action:"STOP",name:"Stop"},
                           {symbol:"forward",action:"FORWARD",name:"Fast forward 10 seconds"}]
                    PlaybackTransportKey {
                        required property var modelData
                        objectName:"cherryTransport"+modelData.action
                        symbol:modelData.symbol
                        uiScale:deck.keyScale
                        accessibleLabel:modelData.name
                        property var captured:null
                        readonly property string action:modelData.action==="PLAY" && !deck.ownsPlayback
                            ? "START":modelData.action
                        available:action==="START"?deck.canStart
                            :action==="STOP"?deck.canStop
                            :deck.controlsReady && (action==="PLAY"?deck.paused
                                :action==="PAUSE"?!deck.paused:true)
                        onPressStateChanged: down => { if(down) captured=deck.capture(action); }
                        onTriggered: {
                            if (available) deck.perform(deck.chatTransport?captured:(captured || deck.capture(action)));
                            captured=null;
                        }
                        onAvailableChanged: if(!available) captured=null
                    }
                }
            }
        }
    }

    PanelWindow {
        id: dockWindow
        objectName: "hyperVoiceWindow"
        visible: !root.dockHost
        anchors { bottom: true; right: true }
        margins { bottom: 10; right: root.dockRightMargin }
        implicitWidth: 70
        implicitHeight: 70
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        mask: Region { item: cherryButton }

        DockButton {
            id: cherryButton
            parent: root.dockHost ?? dockWindow.contentItem
            // Semantic border // Cherry // Hyper Voice: pink (magenta token; no pink token exists)
            borderEnabled: true
            normalBorderColor: Colors.white
            objectName: "postApolloCherryButton"
            width: 50
            height: 50
            anchors.right: parent.right
            anchors.rightMargin: root.dockHost ? root.dockRightMargin + 10 : 10
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 10
            radius: 0
            open: root.menuOpen
            acceptedButtons: Qt.LeftButton
            normalContentGlowColor: Colors.magenta
            normalDockGlowColor: Colors.magenta
            contentGlowSource: cherryArt
            Accessible.name: "Cherry // Hyper Voice"
            Accessible.description: "Open or close the local text-to-speech reader"
            onLeftClicked: root.toggle()

            Image {
                id: cherryArt
                anchors.centerIn: parent
                width: 44
                height: 44
                fillMode: Image.PreserveAspectFit
                source: cherryButton.open ? "../assets/forest/cherry-open-magenta.svg"
                    : cherryButton.hovered || cherryButton.pressed ? "../assets/forest/cherry-hover-orange.svg"
                    : "../assets/forest/cherry-outline.svg"
            }
        }
    }

    readonly property var audioPatchWindow: readerWindow
    readonly property rect audioPatchFace: Qt.rect(readerWindow.margins.left + panel.x,
        (readerWindow.screen?.height ?? 0) - readerWindow.margins.bottom - readerWindow.height + panel.y,
        panel.width, panel.height)

    PanelWindow {
        id: readerWindow
        objectName: "hyperVoiceReaderWindow"
        screen: dockWindow.screen
        anchors { bottom: true; left: true }
        margins { bottom: root.effectiveBottom; left: root.effectiveLeft }
        implicitWidth: root.readerFootprint.width
        implicitHeight: root.readerFootprint.height
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.keyboardFocus: root.menuOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
        mask: Region {
            x: panel.x
            y: panel.y
            width: root.menuOpen ? panel.width : 0
            height: root.menuOpen ? panel.height : 0
        }

        ForestWorkspaceFrame {
            id: panel
            forestWorkspacePresentation: root.heldCompactPreview
            objectName: "hyperVoicePanel"
            x: 10
            y: 10
            width: Math.max(1, readerWindow.width - 20)
            height: Math.max(1, readerWindow.height - 20)
            visible: root.menuOpen
            fillColor: Colors.black
            borderColor: Colors.magenta
            borderWidth: 1
            glowColor: Colors.magenta
            clipContent: true

            managed: true
            // Use the same managed Component slot as the full Forest WORK
            // button; keep a single loaded action row with a narrow fallback.
            property bool workshopOpen: false
            property bool diagnosticsOpen: false
            onWorkshopOpenChanged: if (workshopOpen) diagnosticsOpen = false
            onDiagnosticsOpenChanged: if (diagnosticsOpen) workshopOpen = false
            readonly property bool previewActionsInChrome: root.heldCompactPreview && width >= 470
            managedHeaderTitleReserve: previewActionsInChrome ? 64 : 0
            managedHeaderExtras: previewActionsInChrome ? previewActions : null
            widgetName: "CHERRY"
            widgetHeading: root.heldCompactPreview ? "CHERRY // MINI FOREST PREVIEW" : "CHERRY // HYPER VOICE"
            soulExplanation: root.heldCompactPreview
                ? "Mini Forest has local VOICE reading only; no conversational inference is granted. Preview drafts are temporary; EXIT PREVIEW restores the original reader."
                : "READ starts local speech. TALK requests a Forest voice session. Closing ends TALK; standalone READ keeps its original STOP control. MINI FOREST opens the visual preview."
            prismExplanation: "Magenta identifies Cherry. The CRT transport reads the editor locally; TALK is a separate conversation request. Red STOP cancels the active operation."
            currentSize: root.customSizeTick < 0 ? root.chassisLevel : "custom"
            tesseractResizeParent: true
            tesseractResizeProgress: root.sizeTick
            tesseractResizeStops: root.sizeStops
            onManagedResizeProgressRequested: tick => root.requestSizeTick(tick)
            sizeOptions: ChassisPolicy.levels.map(level => ({id: level, label: level === "fullscreen" ? "FULL" : level.toUpperCase()}))
            dimensionLocked: root.dimensionLocked
            positionSupported: true
            geometryOutputName: root.screen ? root.screen.name : ""
            geometryOutput: root.positionOutput
            geometryArea: root.positionArea
            geometryFootprint: root.positionFootprint
            managedTitlePosition:({left:root.effectiveLeft,bottom:root.effectiveBottom})
            managedTitleDragObjectName:"cherryPositionDrag"
            managedTitleDragSubmit:(operation,args)=>operation==="move"?root.requestPosition(args.output,args.x,args.y):operation==="reset"?root.resetPosition():false
            positionCustom: root.requestedPosition !== null
            positionReadout: root.manualPositionActive ? "CUSTOM" : "DOCK DEFAULT"
            lockSupported: true
            positionLocked: root.positionLocked
            onManagedPositionRequested: (output,x,y) => root.requestPosition(output,x,y)
            onManagedPositionResetRequested: root.resetPosition()
            onManagedLocksRequested: (lockPosition,lockDimensions) => root.requestLocks(lockPosition,lockDimensions)
            onManagedSizeRequested: level => root.requestChassisLevel(level)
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
            managedBodyItem: cherryBody
            Component {
                id: previewActions
                Row {
                    spacing: 6
                    ForestWidgets.ForestWorkshopButton {
                        objectName: "cherryHeaderWorkshop"
                        anchors.verticalCenter: parent.verticalCenter
                        enabled: root.menuOpen && root.heldCompactPreview
                        workshopOpen: panel.workshopOpen
                        onWorkshopToggleRequested: panel.workshopOpen = !panel.workshopOpen
                    }
                    DiagnosticsDockButton {
                        objectName: "cherryHeaderDiagnostics"
                        anchors.verticalCenter: parent.verticalCenter
                        available: root.menuOpen && root.heldCompactPreview && root.heldPreviewMounted
                        diagnosticsOpen: panel.diagnosticsOpen
                        onToggleRequested: if (available) panel.diagnosticsOpen = !panel.diagnosticsOpen
                    }
                    ActionButton {
                        objectName: "cherryExitPreview"
                        width: 116
                        height: 32
                        anchors.verticalCenter: parent.verticalCenter
                        label: "EXIT PREVIEW"
                        accentColor: Colors.magenta
                        acceptedButtons: Qt.LeftButton
                        available: root.menuOpen && root.previewSwitchIdle
                        onLeftClicked: root.requestVisiblePreviewMode(false)
                    }
                }
            }
            Connections {
                target: root
                function onMenuOpenChanged() { if (!root.menuOpen) { panel.workshopOpen = false; panel.diagnosticsOpen = false; } }
                function onHeldCompactPreviewChanged() { if (!root.heldCompactPreview) { panel.workshopOpen = false; panel.diagnosticsOpen = false; } }
            }
            Item {
                id: cherryBody
                parent: panel.managedBodyHost
                anchors.fill: parent
                // Preserve the existing reader and its editor state. The
                // alternate surface is only a held visual mount; no grants.
                ForestWorkspaceFooter {
                    id: previewFooter
                    objectName: "cherryPreviewFooter"
                    // Match Forest's outer-frame footer, not the inset chrome body.
                    readonly property real chromeInset: cherryBody.parent ? Math.max(0,cherryBody.parent.x) : 0
                    anchors.left: parent.left
                    anchors.leftMargin: -chromeInset
                    anchors.right: parent.right
                    anchors.rightMargin: -chromeInset
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: -chromeInset
                    visible: root.heldCompactPreview
                    narrowActionRow: !panel.previewActionsInChrome
                    dividerObjectName: "cherryPreviewFooterDivider"
                    noticeObjectName: "cherryPreviewDraftNotice"
                    trailingActive: root.heldCompactPreview && !panel.previewActionsInChrome
                    trailingComponent: previewActions
                    leftText: root.developmentRequested ? "DEV CHAT // NOT SAVED" : "HELD // TEMPORARY DRAFTS"
                    leftTextColor: Colors.orange
                }
                Loader {
                    id: compactPreviewLoader
                    objectName: "cherryCompactBody"
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: previewFooter.top
                    active: root.heldCompactPreview && root.menuOpen
                    visible: active
                    sourceComponent: Component {
                        ForestUI.CherryCompactSurface {
                            id: heldCompactSurface
                            objectName: "cherryHeldCompactPreview"
                            inputReady: false
                            viewLease: null
                            allowedActions: []
                            developmentStartAvailable: root.developmentStartAvailable
                            onDevelopmentStartRequested: root.startDevelopmentChat(heldCompactSurface)
                            statusObservation: root.preferenceOwner ? root.preferenceOwner.cherryStatusObservation || null : null
                            localTransportComponent: readerTransport
                            localReaderStatus: speech.retirementUnknown ? "AUDIO CUSTODY UNKNOWN // RESTART REQUIRED"
                                : speech.statusText
                            localReaderClear: function(c) {
                                return root.requestDeck(heldCompactSurface,c);
                            }
                            localReaderClearCapture: function() {
                                return root.captureDeck(heldCompactSurface,"CLEAR");
                            }
                            localReaderObservation: root.localReaderMount
                            localReaderReadAvailable: root.localReaderCanRead
                            localReaderStopAvailable: root.localReaderCanStop
                            localReaderRequest: function(c,action) {
                                return root.requestLocalReader(heldCompactSurface,c,action);
                            }
                            voiceEngineObservation: root.compactEngineObservation
                            voiceEngineSelector: function(observation,target) {
                                return root.selectCompactEngine(heldCompactSurface,observation,target);
                            }
                            // No grant is created by this connection. The
                            // existing host must explicitly authorize each
                            // action; the binding revalidates every capture.
                            readonly property bool currentReviewMount: root.heldPreviewBound
                                && root.heldPreviewMounted && !root.heldPreviewDetaching
                                && !root.heldPreviewDetachUnknown
                                && compactAudioBinding.boundView===heldCompactSurface
                            chatAudioObservation: compactAudioBinding.chatAudioObservation
                            chatPlaybackRun: compactAudioBinding.chatPlaybackRun
                            transcriptReviewGranted: currentReviewMount
                                && allowedActions.indexOf("REVIEW_TRANSCRIPT")>=0
                            transcriptReviewGeneration: compactAudioBinding.reviewGeneration
                            transcriptCaptureVerifier: function(c) {
                                return heldCompactSurface.currentReviewMount
                                    && compactAudioBinding.verifyReviewCapture(c);
                            }
                            transcriptReviewer: function(c) {
                                return heldCompactSurface.currentReviewMount
                                    ? compactAudioBinding.reviewTranscript(c) : null;
                            }
                            transcriptChanger: function(c,ref,action,text) {
                                return heldCompactSurface.currentReviewMount
                                    && compactAudioBinding.changeTranscript(c,ref,action,text);
                            }
                            transcriptInserter: function(c,ref) {
                                return heldCompactSurface.currentReviewMount
                                    && compactAudioBinding.insert(c,ref);
                            }
                        }
                    }
                }
                ForestWidgets.ForestDiagnosticsMenu {
                    objectName: "cherryDiagnosticsPopup"
                    visible: root.menuOpen && root.heldCompactPreview && panel.diagnosticsOpen
                    z: 40
                    anchors.top: compactPreviewLoader.top
                    anchors.left: parent.left
                    anchors.bottom: previewFooter.top
                    width: Math.min(390, parent.width)
                    // No model identity inferred from an unrelated Forest selection.
                    selectedModelName: ""
                    checkEnabled: root.menuOpen && root.heldCompactPreview && root.heldPreviewMounted
                    onCloseRequested: panel.diagnosticsOpen = false
                }
                ForestWidgets.ForestWorkshopMenu {
                    objectName: "cherryWorkshopPopup"
                    visible: root.menuOpen && root.heldCompactPreview && panel.workshopOpen
                    z: 40
                    anchors.top: compactPreviewLoader.top
                    anchors.left: parent.left
                    anchors.bottom: previewFooter.top
                    width: Math.min(390, parent.width)
                    // Cherry has no approved Bristlecone workshop profile.
                    profileSupported: false
                    onCloseRequested: panel.workshopOpen = false
                }
                Column {
                id: legacyReaderBody
                anchors.fill: parent
                visible: !root.heldCompactPreview
                enabled: !root.heldCompactPreview
                Keys.onEscapePressed: {
                    if (!panel.dismissMenus()) root.requestClose(false);
                }
                spacing: 5

                Row {
                    width: parent.width
                    height: 26
                    spacing: 6
                    ActionButton {
                        objectName: "cherryEnterPreview"
                        width: Math.max(0, parent.width - engineSelector.width - talkButton.width - 2 * parent.spacing)
                        height: parent.height
                        label: "MINI FOREST"
                        accentColor: Colors.magenta
                        acceptedButtons: Qt.LeftButton
                        available: root.menuOpen && root.previewSwitchIdle
                        onLeftClicked: {
                            scroll.releaseInputFocus();
                            root.requestVisiblePreviewMode(true);
                        }
                    }
                    ActionButton {
                        id: engineSelector
                        width: 100
                        height: parent.height
                        label: speech.warm ? speech.activeEngine.toUpperCase() + " WARM" : speech.selectedEngine.toUpperCase()
                        accentColor: Colors.cyan
                        acceptedButtons: Qt.LeftButton
                        available: !voiceSession.active && !speech.busy && !speech.warm && !speech.retirementUnknown
                        onLeftClicked: {
                            scroll.releaseInputFocus();
                            speech.toggleEngine();
                        }
                    }
                    ActionButton {
                        id: talkButton
                        width: 62
                        height: parent.height
                        label: "TALK"
                        accentColor: Colors.magenta
                        acceptedButtons: Qt.LeftButton
                        available: root.talkAvailable
                        onLeftClicked: root.talkRequested(root.voiceConversationHost)
                    }
                }

                Rectangle {
                    width: parent.width
                    height: Math.max(44, parent.height - (26+26+legacyTransport.height+30+18+18+6*legacyReaderBody.spacing))
                    color: Colors.dark
                    border.width: 1
                    border.color: legacyDraftEditor.activeFocus ? Colors.orange : Colors.cyan
                    clip: true

                    PromptTextEditor {
                        id: scroll
                        anchors.fill: parent
                        anchors.margins: 8
                        textColor: Colors.white
                        selectedTextColor: Colors.white
                        fontPixelSize: 14
                        editorObjectName: "cherryLegacyDraftEditor"
                        accessibleName: "Text to read aloud"
                        onEditingEscape: legacyReaderBody.forceActiveFocus()

                        GohuText {
                            anchors.top: parent.top
                            anchors.left: parent.left
                            visible: legacyDraftEditor.length === 0
                            color: Colors.cyan
                            opacity: 0.65
                            font.pixelSize: 14
                            text: "Paste or type text..."
                        }
                    }
                }

                Row {
                    width: parent.width
                    height: 26
                    spacing: 6

                    ActionButton {
                        width: (parent.width - parent.spacing) / 2
                        height: parent.height
                        label: "PASTE"
                        accentColor: Colors.cyan
                        acceptedButtons: Qt.LeftButton
                        onLeftClicked: {
                            legacyDraftEditor.forceActiveFocus();
                            if (legacyDraftEditor.canPaste) {
                                legacyDraftEditor.selectAll();
                                legacyDraftEditor.paste();
                            }
                        }
                    }
                    ActionButton {
                        width: (parent.width - parent.spacing) / 2
                        height: parent.height
                        label: "CLEAR"
                        accentColor: Colors.cyan
                        acceptedButtons: Qt.LeftButton
                        available: legacyDraftEditor.length > 0 || !!root.reviewedTranscript
                        onLeftClicked: root.clearReaderDraft(null)
                    }
                }
                Loader {
                    id:legacyTransport
                    width:parent.width
                    height:item?item.implicitHeight:65
                    active:root.menuOpen && !root.heldCompactPreview
                    sourceComponent:readerTransport
                }

                Row {
                    width: parent.width
                    height: 30
                    spacing: 6
                    ActionButton {
                        width: (parent.width - 18) / 4
                        height: parent.height
                        label: voiceSession.active ? (voiceSession.muted ? "UNMUTE" : "MUTE") : "LISTEN"
                        accentColor: Colors.cyan
                        acceptedButtons: Qt.LeftButton
                        available: voiceSession.active ? !voiceSession.blocked && (!voiceSession.muted || (root.voiceHostReady && voiceSession.phase === "PAUSED" && voiceSession.machine.rearm))
                            : voiceInput.available && !speech.busy && !speech.retirementUnknown && (!speech.workerOutstanding || speech.warm) && !root.reviewedTranscript
                        onLeftClicked: {
                            if (!voiceSession.active) voiceInput.listen();
                            else if (voiceSession.muted) root.voiceResumeRequested(root.voiceOwner, true);
                            else voiceSession.control("MUTE", false);
                        }
                    }
                    ActionButton {
                        width: (parent.width - 18) / 4
                        height: parent.height
                        label: "FINISH"
                        accentColor: Colors.orange
                        acceptedButtons: Qt.LeftButton
                        available: voiceInput.state === "LISTENING" && (!voiceSession.active || !voiceSession.blocked)
                        onLeftClicked: {
                            if (voiceSession.active) voiceSession.finishInput();
                            else voiceInput.finish();
                        }
                    }
                    ActionButton {
                        width: (parent.width - 18) / 4
                        height: parent.height
                        label: "END"
                        accentColor: Colors.red
                        acceptedButtons: Qt.LeftButton
                        available: voiceSession.active ? !voiceSession.blocked : voiceInput.busy && voiceInput.state !== "STOPPING"
                        onLeftClicked: {
                            if (voiceSession.active) voiceSession.control("END", false);
                            else voiceInput.cancel();
                        }
                    }
                    ActionButton {
                        width: (parent.width - 18) / 4
                        height: parent.height
                        label: voiceSession.active ? "RESUME" : "INSERT"
                        accentColor: Colors.cyan
                        acceptedButtons: Qt.LeftButton
                        available: voiceSession.active ? !voiceSession.blocked && !voiceSession.muted && root.voiceHostReady && voiceSession.phase === "PAUSED" && voiceSession.machine.rearm
                            : !!root.reviewedTranscript && !voiceInput.busy
                        onLeftClicked: {
                            if (voiceSession.active) root.voiceResumeRequested(root.voiceOwner, false);
                            else {
                                legacyDraftEditor.insert(legacyDraftEditor.cursorPosition, root.reviewedTranscript);
                                root.reviewedTranscript = "";
                            }
                        }
                    }
                }
                GohuText {
                    width: parent.width
                    height: 18
                    text: voiceSession.active ? (voiceSession.blocked ? "VOICE // CUSTODY UNKNOWN" : "VOICE // " + (voiceSession.transcribing ? "TRANSCRIBING" : voiceSession.phase) + (voiceSession.muted ? " // MUTED" : ""))
                        : root.reviewedTranscript ? "TRANSCRIPT READY // INSERT TO REVIEW" : voiceInput.statusText
                    color: Colors.cyan
                    font.pixelSize: 12
                    elide: Text.ElideRight
                }

                GohuText {
                    id:legacySpeechStatus
                    width: parent.width
                    height: 18
                    text: speech.retirementUnknown ? "AUDIO CUSTODY UNKNOWN // RESTART REQUIRED" : speech.statusText
                    color: speech.state === "FAILED" ? Colors.red
                        : speech.busy ? Colors.orange : Colors.cyan
                    font.pixelSize: 12
                    elide: Text.ElideRight
                }
                }
            }
        }
    }

    // Standalone READ survives closing as before. Closing TALK requests END.
    // Opening, pasting and focusing do not initiate audio or model work.
}
