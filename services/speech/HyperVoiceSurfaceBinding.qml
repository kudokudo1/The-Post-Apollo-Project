import QtQuick
import Quickshell

// Held mounting seam for the existing Cherry presentation and coordinator.
// No physical services, conversation owner, transport or grant created here.
// The host owns input lease mutation, verified reply resolution and original
// submit/cancel/settlement routing. A surface is not an admission authority.
Scope {
    id: root
    property var coordinator: null
    property var surfaceView: null
    property var boundCoordinator: null
    property var boundView: null
    property var boundOwner: null
    property var boundLease: null
    property string sessionId: ""
    property var verifier: null
    property var replyResolver: null
    // Owner-provided read-only preference verifier, not a grant. A missing,
    // revoked or replaced callback suppresses automatic compact speech.
    property var spokenReplyPreference: null
    property double bindingGeneration: 0
    property bool checking: false
    property bool lastAccepted: false
    readonly property bool bound: boundOwner!==null
    property double reviewAuthorityEpoch: 0
    // Presentation-only projection of the exact mounted CHAT audio custody.
    // New identity on ownership/retirement changes; never an audio grant.
    readonly property var chatAudioObservation: {
        const c=boundCoordinator,v=boundView;
        if(!bound || c!==coordinator || v!==surfaceView || !c || !v
                || !v.visible || !v.inputReady || v.viewLease!==boundLease
                || v.surface!=="CHAT" || !c.occupied || c.owner!==boundOwner
                || c.lease!==boundLease || c.surfaceScope!=="CHAT"
                || c.surfaceSession!==sessionId) return null;
        const canStop=c.current(boundOwner,boundLease,c.mode);
        return Object.freeze({mode:c.mode,canStop:canStop,
            generation:bindingGeneration,authority:reviewAuthorityEpoch});
    }
    readonly property var chatPlaybackRun: {
        const c=boundCoordinator;
        return chatAudioObservation && chatAudioObservation.mode==="READ" && c
            && c.committedPlaybackRun && c.speechService && c.speechService.seekableActive
            ? c.committedPlaybackRun : null;
    }
    function controlChatPlayback(run,action,seconds) {
        const v=boundView,c=boundCoordinator,o=boundOwner,l=boundLease,s=sessionId;
        if(!run||run!==chatPlaybackRun||!v||!c)return false;
        const revision=v.currentRevision(),generation=bindingGeneration,authority=reviewAuthorityEpoch;
        if(!permitted("CHAT",revision,"SPEAK_REPLY")||run!==chatPlaybackRun
                ||generation!==bindingGeneration||authority!==reviewAuthorityEpoch
                ||v!==boundView||c!==boundCoordinator||o!==boundOwner||l!==boundLease||s!==sessionId)return false;
        return c.controlCommittedPlayback(o,l,s,run,action,seconds,true);
    }
    // Opaque invalidation only. The presentation still obtains text through
    // reviewTranscript(), with independent owner verification on every read.
    readonly property var reviewGeneration: reviewNotice(boundCoordinator ? boundCoordinator.reviewGeneration : null,
        boundOwner,boundLease,boundView,sessionId,coordinator,surfaceView,reviewAuthorityEpoch,
        boundView ? boundView.surfaceEpoch : -1,boundView ? boundView.currentRevision() : -1,
        boundView ? boundView.inputReady : false,boundView ? boundView.visible : false,
        boundView ? boundView.allowedActions : null)
    function reviewNotice(audio,o,l,v,s,c,m,epoch,surface,revision,ready,visible,actions) {
        return Object.freeze({});
    }
    // Owner/host calls this on independent authority changes not represented
    // by a QML view property (for example a canonical lease transfer).
    function notifyReviewAuthorityChanged(candidateOwner) {
        if (!bound || candidateOwner!==boundOwner) return false;
        reviewAuthorityEpoch++;
        return true;
    }

    function bind(owner,lease,session,verify,resolve) {
        if (bound || checking || !coordinator || coordinator.occupied || coordinator.held
                || !surfaceView || !surfaceView.visible || !surfaceView.inputReady
                || !owner || typeof owner!=="object" || !lease || typeof lease!=="object"
                || surfaceView.viewLease!==lease || typeof session!=="string"
                || !session.trim() || session.length>256 || session.indexOf("\u0000")>=0
                || typeof verify!=="function") return false;
        bindingGeneration++;
        boundCoordinator=coordinator; boundView=surfaceView; boundOwner=owner;
        boundLease=lease; sessionId=session; verifier=verify; replyResolver=resolve;
        if (!permitted(boundView.surface,boundView.currentRevision(),"BIND")) {
            unbind(); return false;
        }
        return true;
    }
    // Convenience for the existing shared-owner facade. The mounting host
    // still verifies that this session/subscription belongs to this view.
    // Operation readiness/read() is never a substitute for input custody.
    function bindSharedOwner(owner,subscription,lease,session,resolve,authorized) {
        if (authorized!==true || !owner || !owner.client || !subscription
                || !lease || lease.subscription!==subscription || !surfaceView
                || surfaceView.conversationClient.ownerClient!==owner.client
                || surfaceView.conversationClient.subscription!==subscription
                || typeof owner.client.verifyLease!=="function"
                || typeof owner.client.verifyDraft!=="function") return false;
        const client=owner.client;
        return bind(owner,lease,session,function(o,l,s,v,surface,revision,action) {
            return o===owner && l===lease && s===session && owner.client===client
                && v.conversationClient.ownerClient===client
                && v.conversationClient.subscription===subscription
                && client.verifyLease(subscription,l)===true
                && client.verifyDraft(subscription,l,revision)===true;
        },resolve);
    }
    function matches(surface,revision) {
        return bound && boundCoordinator===coordinator && boundView===surfaceView
            && !!boundView && boundView.visible && boundView.inputReady
            && boundView.viewLease===boundLease && boundView.surface===surface
            && ["CHAT","VOICE"].indexOf(surface)>=0
            && Number.isSafeInteger(revision) && revision===boundView.currentRevision();
    }
    function actionAllowed(action) {
        // A verified input lease does not itself authorize an audio operation.
        return action==="BIND" || (!!boundView && Array.isArray(boundView.allowedActions)
            && boundView.allowedActions.indexOf(action)>=0);
    }
    function permitted(surface,revision,action) {
        if (checking || !matches(surface,revision) || !actionAllowed(action)) return false;
        const o=boundOwner, l=boundLease, v=boundView, c=boundCoordinator, s=sessionId;
        checking=true;
        let ok=false;
        try { ok=verifier(o,l,s,v,surface,revision,action)===true; }
        catch (_) { ok=false; }
        finally { checking=false; }
        return ok && boundOwner===o && boundLease===l && boundView===v
            && boundCoordinator===c && sessionId===s && matches(surface,revision) && actionAllowed(action);
    }
    function route(lease,surface,action,text,revision) {
        if (lease!==boundLease || ["MIC","READ","TALK","STOP_AUDIO"].indexOf(action)<0
                || !permitted(surface,revision,action)) return false;
        if (text!==boundView.currentText()) return false;
        const o=boundOwner,l=boundLease,s=sessionId,v=boundView,c=boundCoordinator;
        const verifyEffect=function(type,token,session,tree) {
            return root.boundOwner===o && root.boundLease===l && root.boundView===v
                && root.boundCoordinator===c && root.sessionId===s
                && session===s && tree==="CHERRY"
                && root.permitted(surface,v.currentRevision(),"TALK");
        };
        const preference=spokenReplyPreference;
        const verifySpeechPreference=function(token,session,tree) {
            if (typeof preference!=="function" || root.spokenReplyPreference!==preference
                    || !verifyEffect("SPEAK",token,session,tree)) return false;
            const allowed=preference(o,l,s,v,token)===true;
            return allowed && root.spokenReplyPreference===preference
                && verifyEffect("SPEAK",token,session,tree);
        };
        return c.routeSurface(o,l,s,surface,action,text,true,action==="TALK"?verifyEffect:undefined,
            action==="TALK"?verifySpeechPreference:undefined);
    }
    // UI may request an ephemeral snapshot only through the current owner.
    // No canonical history or editor write occurs until explicit INSERT.
    function verifyReviewCapture(capture) {
        return !!capture && capture.lease===boundLease && !!boundView
            && boundView.currentCapture(capture)===true
            && permitted(capture.surface,capture.revision,"REVIEW_TRANSCRIPT")
            && !!boundView && boundView.currentCapture(capture)===true;
    }
    function reviewTranscript(capture) {
        if (!verifyReviewCapture(capture)) return null;
        return boundCoordinator.reviewSurfaceTranscript(boundOwner,boundLease,sessionId,capture.surface,true);
    }
    function changeTranscript(capture,ref,action,text) {
        if (["EDIT_TRANSCRIPT","CLEAR_TRANSCRIPT"].indexOf(action)<0
                || !capture || capture.lease!==boundLease || !boundView
                || boundView.currentCapture(capture)!==true
                || !permitted(capture.surface,capture.revision,action)) return false;
        return boundCoordinator.changeSurfaceTranscript(boundOwner,boundLease,sessionId,
            capture.surface,ref,action,text,true);
    }
    function insert(capture,expectedRef) {
        if (!capture || capture.lease!==boundLease || !boundView
                || boundView.currentCapture(capture)!==true
                || !expectedRef || !permitted(capture.surface,capture.revision,"INSERT_TRANSCRIPT")) return false;
        return boundCoordinator.insertSurfaceTranscript(boundOwner,boundLease,sessionId,
            capture.surface,capture,function(c,text) {
                return root.permitted(c.surface,c.revision,"INSERT_TRANSCRIPT")
                    && root.boundView.applyInput(c,text);
            },true,expectedRef);
    }
    function speakReply(replyRef,revision) {
        const o=boundOwner,l=boundLease,s=sessionId,v=boundView,c=boundCoordinator,
            resolve=replyResolver,verify=verifier,generation=bindingGeneration,authority=reviewAuthorityEpoch;
        if (!v || !c || !replyRef || typeof resolve!=="function") return false;
        const epoch=v.surfaceEpoch;
        function same() {
            return root.bindingGeneration===generation && root.reviewAuthorityEpoch===authority
                && root.boundOwner===o && root.boundLease===l && root.sessionId===s
                && root.boundView===v && root.boundCoordinator===c
                && root.replyResolver===resolve && root.verifier===verify
                && v.surfaceEpoch===epoch && v.committedReplyRef===replyRef;
        }
        function current() {
            return same() && root.permitted("CHAT",revision,"SPEAK_REPLY") && same();
        }
        if (!current()) return false;
        return c.speakCommittedReply(o,l,s,replyRef,function(ref,owner,lease,session) {
            if(ref!==replyRef || owner!==o || lease!==l || session!==s || !current()) return null;
            const text=resolve(ref,owner,lease,session);
            return current() ? text : null;
        },true,current);
    }
    function leave(lease,surface) {
        if (!bound || lease!==boundLease || !boundCoordinator) return false;
        if (!boundCoordinator.occupied) return true;
        if (boundCoordinator.owner!==boundOwner || boundCoordinator.lease!==boundLease) return false;
        if (boundCoordinator.revoking) return true;
        return boundCoordinator.leaveSurface(boundOwner,boundLease,surface);
    }
    function unbind() {
        if (!bound) return false;
        const c=boundCoordinator, o=boundOwner, l=boundLease;
        // Fence the visible view before invoking retirement. Original owner
        // still receives its correlation through the coordinator, not here.
        bindingGeneration++;
        boundOwner=null; boundLease=null; boundCoordinator=null; boundView=null;
        verifier=null; replyResolver=null; sessionId=""; lastAccepted=false;
        if (!c || !c.occupied || c.revoking) return true;
        if (c.owner!==o || c.lease!==l) return false;
        return c.leaveSurface(o,l,c.surfaceScope);
    }
    onCoordinatorChanged: if (bound && coordinator!==boundCoordinator) unbind()
    onSurfaceViewChanged: if (bound && surfaceView!==boundView) unbind()
    Connections {
        target: root.boundView
        function onGestureRequested(lease,surface,action,text,revision) {
            root.lastAccepted=root.route(lease,surface,action,text,revision);
        }
        function onTranscriptInsertRequested(capture) {
            root.lastAccepted=!!root.boundView
                && root.boundView.allowedActions.indexOf("INSERT_TRANSCRIPT")>=0
                && root.boundView.currentCapture(capture)===true
                && root.insert(capture,capture.reviewRef);
        }
        function onReplySpeakRequested(lease,replyRef,revision) {
            root.lastAccepted=!!root.boundView && lease===root.boundLease
                && !!replyRef && replyRef===root.boundView.committedReplyRef
                && root.boundView.allowedActions.indexOf("SPEAK_REPLY")>=0
                && root.speakReply(replyRef,revision);
        }
        function onSurfaceLeaving(lease,surface) { root.leave(lease,surface); }
        function onViewLeaseChanged() {
            if (root.bound && root.boundView.viewLease!==root.boundLease) root.unbind();
        }
        function onInputReadyChanged() {
            if (root.bound && !root.boundView.inputReady) root.unbind();
        }
        function onVisibleChanged() {
            if (root.bound && !root.boundView.visible) root.unbind();
        }
    }
}
