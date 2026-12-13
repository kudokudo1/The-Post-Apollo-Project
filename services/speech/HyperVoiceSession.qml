import QtQuick
import Quickshell
import "HyperVoiceInteraction.js" as Interaction

// Detached consumer of the existing services. The mounting owner must grant
// exclusive UI/service custody, validate Forest receipts and supply admission.
// No provider dispatch, recorder, new history or default activation here.
Scope {
    id: root
    property var inputService: null
    property var speechService: null
    property var lockedInput: null
    property var lockedSpeech: null
    property var machine: Interaction.initialState()
    property var operation: null
    property var retainedEffectVerifier: null
    property var retainedSpeechPreference: null
    property bool verifyingEffect: false
    property int expectedInputEpoch: 0
    property string pendingTranscript: ""
    property string speechOutcome: ""
    property bool blocked: false
    readonly property string phase: machine.phase
    readonly property bool active: phase !== "IDLE"
    readonly property bool muted: machine.muted
    readonly property bool detaching: machine.intent === "DETACH" || machine.intent === "DETACH_STOP"
    readonly property bool transcribing: phase === "LISTENING" && lockedInput !== null
        && lockedInput.state === "TRANSCRIBING"
    signal submitRequested(var request)
    signal cancelTurnRequested(var request)

    function start(session, tree, authorized, verifyEffect, verifySpeechPreference) {
        if (active || blocked || verifyingEffect || authorized !== true
                || (verifyEffect!==undefined && typeof verifyEffect!=="function")
                || (verifySpeechPreference!==undefined && typeof verifySpeechPreference!=="function")
                || !inputService || !speechService
                || !inputService.available || speechService.busy || speechService.retirementUnknown
                || (speechService.workerOutstanding && !speechService.warm))
            return false;
        retainedEffectVerifier=verifyEffect===undefined ? null : verifyEffect;
        retainedSpeechPreference=verifySpeechPreference===undefined ? null : verifySpeechPreference;
        lockedInput = inputService;
        lockedSpeech = speechService;
        advance({type:"START", session:session, tree:tree, authorized:true});
        if (!active) { lockedInput = null; lockedSpeech = null; retainedEffectVerifier=null; retainedSpeechPreference=null; }
        return active;
    }

    function control(type, authorized) {
        if (["MUTE","UNMUTE","RESUME","STOP","END"].indexOf(type) < 0 || !active
                || (detaching && type !== "END" && type !== "STOP"))
            return false;
        advance({type:type, authorized:authorized === true && !blocked});
        return true;
    }

    // Called by the retained audio owner after visible control lease revocation.
    // Not a Forest STOP/END; original settlement must still reach this owner.
    // No view may restart the session until actual retirement.
    function detachAudio() {
        if (!active || blocked || detaching) return false;
        pendingTranscript = "";
        advance({type:"DETACH"});
        return true;
    }

    function finishInput() {
        return !detaching && phase === "LISTENING" && operation !== null && lockedInput
            && lockedInput.epoch === expectedInputEpoch && lockedInput.finish();
    }

    // Only the original Forest mounting owner may call this with verified
    // accepted object identity, committed result, settlement and admission.
    function forestEvent(event) {
        if (blocked || phase !== "THINKING" || !operation || !event
                || ["TURN_ACCEPTED","TURN_RESULT"].indexOf(event.type) < 0
                || event.token !== operation.token || event.session !== operation.session
                || event.tree !== operation.tree)
            return false;
        // A matching token alone is not acceptance: the pure controller
        // may ignore a copied correlation, duplicate or unsettled receipt.
        // Determine acknowledgement before executing effects, which may
        // synchronously advance the machine again.
        return advance(event);
    }

    function advance(event) {
        const previous = machine;
        const result = Interaction.step(previous, event);
        const changed = result.effects.length > 0
            || Object.keys(previous).some(key => previous[key] !== result.state[key]);
        machine = result.state;
        if (phase === "IDLE") {
            operation = null; lockedInput = null; lockedSpeech = null; retainedEffectVerifier=null; retainedSpeechPreference=null;
            pendingTranscript = ""; speechOutcome = "";
        } else if (phase === "PAUSED") {
            operation = null; pendingTranscript = ""; speechOutcome = "";
        }
        for (const effect of result.effects) execute(effect);
        return changed;
    }

    function receipt(effect, type, outcome, extra) {
        if (!effect || operation !== effect || blocked) return;
        advance(Object.assign({type:type, token:effect.token, session:effect.session,
            tree:effect.tree, settled:true, outcome:outcome}, extra || {}));
    }

    function execute(effect) {
        if (effect.type === "CANCEL") {
            if (effect.phase === "THINKING") cancelTurnRequested(effect);
            else if (effect.phase === "LISTENING" && lockedInput) lockedInput.cancel();
            else if (effect.phase === "SPEAKING" && lockedSpeech) {
                speechOutcome = "CANCELED";
                lockedSpeech.endSession();
            }
            return;
        }
        operation = effect;
        // Revalidate at the real side-effect boundary, not just the button
        // press or prior terminal receipt. Cleanup is never blocked by a
        // revoked visible lease. Legacy direct callers retain their API.
        if (retainedEffectVerifier && ["LISTEN","SUBMIT","SPEAK"].includes(effect.type)) {
            const verify=retainedEffectVerifier;
            const prior=machine;
            verifyingEffect=true;
            let ok=false;
            try { ok=verify(effect.type,effect.token,effect.session,effect.tree)===true; }
            catch (_) { ok=false; }
            finally { verifyingEffect=false; }
            if (operation!==effect || machine!==prior || retainedEffectVerifier!==verify) {
                // A verifier must be side-effect-free; never execute an old
                // effect after reentrant state change.
                blocked=true; return;
            }
            if (!ok) {
                advance({type:"EFFECT_REFUSED",token:effect.token,session:effect.session,tree:effect.tree});
                return;
            }
        }
        if (effect.type === "LISTEN") {
            pendingTranscript = "";
            if (!lockedInput || !lockedSpeech || lockedSpeech.busy
                    || lockedSpeech.retirementUnknown
                    || (lockedSpeech.workerOutstanding && !lockedSpeech.warm)) {
                receipt(effect,"INPUT_RESULT","REFUSED");
                return;
            }
            expectedInputEpoch = lockedInput.epoch + 1;
            const ok = lockedInput.listen();
            // Uncertain acquisition keeps custody pending; never manufacture a release.
            if (!ok && operation === effect && !lockedInput.busy)
                receipt(effect,"INPUT_RESULT","REFUSED");
        } else if (effect.type === "SUBMIT") {
            submitRequested(effect);
        } else if (effect.type === "SPEAK") {
            // A preference is not authority to speak. The current effect
            // verifier above remains mandatory on the compact path.
            if (retainedSpeechPreference) {
                const preference=retainedSpeechPreference, prior=machine;
                verifyingEffect=true;
                let allowed=false;
                try { allowed=preference(effect.token,effect.session,effect.tree)===true; }
                catch (_) {}
                finally { verifyingEffect=false; }
                if (operation!==effect || machine!==prior || retainedSpeechPreference!==preference) {
                    blocked=true; return;
                }
                if (!allowed) {
                    advance({type:"SPEECH_SKIPPED",token:effect.token,session:effect.session,tree:effect.tree});
                    return;
                }
            }
            speechOutcome = "";
            if (!lockedSpeech || !lockedInput || lockedInput.busy || lockedSpeech.retirementUnknown) {
                blocked = true; return;
            }
            const ok = lockedSpeech.speak(effect.text);
            if (!ok && operation === effect) {
                if (lockedSpeech.busy || lockedSpeech.workerOutstanding) blocked = true;
                else receipt(effect,"SPEECH_RESULT","FAILED");
            }
        } else if (effect.type === "CLOSE_SPEECH") {
            if (!lockedSpeech || lockedSpeech.retirementUnknown) { blocked = true; return; }
            if (lockedSpeech.workerOutstanding || lockedSpeech.busy)
                lockedSpeech.endSession();
            else receipt(effect,"CLOSE_RESULT","RELEASED");
        }
    }

    Connections {
        target: root.lockedInput
        function onTranscriptReady(text) {
            if (!root.detaching && root.phase === "LISTENING" && root.operation
                    && root.lockedInput.epoch === root.expectedInputEpoch)
                root.pendingTranscript = text;
        }
        function onInputRetired() {
            if (root.phase !== "LISTENING" || !root.operation || root.lockedInput.busy
                    || root.lockedInput.epoch !== root.expectedInputEpoch) return;
            const effect = root.operation;
            const value = root.pendingTranscript;
            root.pendingTranscript = "";
            root.receipt(effect,"INPUT_RESULT",value ? "COMPLETE" : "CANCELED",{text:value});
        }
    }

    Connections {
        target: root.lockedSpeech
        function onSpeechCompleted() {
            if (root.phase !== "SPEAKING" || !root.operation) return;
            if (root.speechOutcome !== "CANCELED") root.speechOutcome = "COMPLETE";
            // Warm Piper COMPLETE is emitted only after playback is reaped.
            // The request cap can instead put the worker into STOPPING.
            if (!root.lockedSpeech.busy && !root.lockedSpeech.retirementUnknown
                    && (root.lockedSpeech.warm || !root.lockedSpeech.workerOutstanding))
                root.receipt(root.operation,"SPEECH_RESULT",root.speechOutcome);
        }
        function onSpeechFailed(reason) {
            if (root.phase !== "SPEAKING" || !root.operation) return;
            if (root.speechOutcome !== "CANCELED") root.speechOutcome = "FAILED";
            // Failure may precede worker exit. Wait for the separate retirement signal.
        }
        function onSpeechRetired(clean) {
            if (!root.operation || (root.phase !== "SPEAKING" && root.phase !== "CLOSING")) return;
            if (!clean || root.lockedSpeech.retirementUnknown) { root.blocked = true; return; }
            if (root.lockedSpeech.workerOutstanding) return;
            if (root.phase === "CLOSING")
                root.receipt(root.operation,"CLOSE_RESULT","RELEASED");
            else
                root.receipt(root.operation,"SPEECH_RESULT",root.speechOutcome || "FAILED");
        }
    }
}
