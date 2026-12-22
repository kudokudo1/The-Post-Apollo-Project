import QtQuick
import Quickshell

// HyperVoice consumer only. A host must supply the exclusive microphone
// broker, not a raw HospitalLiveDictationService or a second recorder.
// Broker contract (candidate, pending owner review):
// ready, acquire(epoch) -> bool, stop(epoch) -> bool, cancel(epoch);
// signals partial(epoch,text), finished(epoch), retired(epoch), failed(epoch).
// retired means original capture/transcription custody is actually released.
Scope {
    id: root
    property var microphoneHost: null
    // This additional physical interlock can only deny/retire an existing
    // broker lease; plugging in is never a listen gesture or a grant.
    property bool capturePathSeated: true
    readonly property string idleStatus: !capturePathSeated ? "MIC CAPSULE // UNPLUGGED"
        : microphoneHost?.ready === true ? "MICROPHONE READY" : "MICROPHONE // HOST NOT CONNECTED"
    onCapturePathSeatedChanged: {
        if (!capturePathSeated && owner) cancel();
        else if (!custodyPending) statusText = idleStatus;
    }
    property var owner: null
    property int epoch: 0
    property string state: "IDLE"
    property string statusText: "MICROPHONE // HOST NOT CONNECTED"
    property string transcript: ""
    property bool completed: false
    property bool custodyPending: false
    readonly property bool busy: custodyPending
    readonly property bool available: capturePathSeated && !busy && microphoneHost !== null
        && microphoneHost.ready === true
    readonly property int maximumTranscript: 4096
    signal transcriptReady(string text)
    signal inputRetired()

    function listen() {
        if (!available || epoch >= 2147483646)
            return false;
        epoch++;
        transcript = "";
        completed = false;
        custodyPending = true;
        owner = microphoneHost;
        state = "LISTENING";
        statusText = "LISTENING";
        // A refusal must establish no custody; exceptions are uncertain.
        try {
            const accepted = owner.acquire(epoch);
            if (accepted === false && owner) {
                custodyPending = false;
                owner = null;
                state = "IDLE";
                statusText = "MICROPHONE REFUSED";
                return false;
            }
            if (accepted !== true) {
                cancel();
                return false;
            }
        } catch (_) {
            cancel();
            return false;
        }
        return true;
    }

    function finish() {
        if (state !== "LISTENING" || !owner)
            return false;
        state = "TRANSCRIBING";
        statusText = "TRANSCRIBING";
        try {
            if (owner.stop(epoch) === true)
                return true;
        } catch (_) {}
        cancel();
        return false;
    }

    function cancel() {
        if (!owner || state === "STOPPING")
            return false;
        transcript = "";
        completed = false;
        state = "STOPPING";
        statusText = "MICROPHONE // WAITING FOR RELEASE";
        try { owner.cancel(epoch); } catch (_) {}
        // Never infer release from a timeout, STOP or logical cancellation.
        return true;
    }

    function acceptPartial(id, text) {
        if (id !== epoch || !owner || completed
                || (state !== "LISTENING" && state !== "TRANSCRIBING"))
            return;
        if (typeof text !== "string" || text.indexOf("\u0000") !== -1) {
            cancel();
            return;
        }
        const value = text.trim();
        if (!value)
            return;
        const next = transcript ? transcript + " " + value : value;
        if (next.length > maximumTranscript) {
            cancel();
            return;
        }
        transcript = next;
    }

    function acceptFinished(id) {
        if (id !== epoch || !owner || state === "STOPPING" || completed)
            return;
        completed = true;
        state = "TRANSCRIBING";
        statusText = "TRANSCRIPT // WAITING FOR RELEASE";
    }

    function acceptRetired(id) {
        if (id !== epoch || !owner)
            return;
        const text = completed && state !== "STOPPING" ? transcript : "";
        transcript = "";
        completed = false;
        custodyPending = false;
        owner = null;
        state = "IDLE";
        statusText = text ? "TRANSCRIPT READY // REVIEW"
            : capturePathSeated ? "MICROPHONE RELEASED" : idleStatus;
        if (text)
            transcriptReady(text);
        inputRetired();
    }

    onOwnerChanged: {
        if (!owner && custodyPending) {
            transcript = "";
            completed = false;
            state = "STOPPING";
            statusText = "MICROPHONE // CUSTODY UNKNOWN";
        }
    }

    onMicrophoneHostChanged: {
        if (owner && owner !== microphoneHost)
            cancel();
        else if (!owner && !custodyPending)
            statusText = idleStatus;
    }

    Connections {
        target: root.owner
        ignoreUnknownSignals: true
        function onPartial(id, text) { root.acceptPartial(id, text); }
        function onFinished(id) { root.acceptFinished(id); }
        function onRetired(id) { root.acceptRetired(id); }
        function onFailed(id) {
            if (id === root.epoch)
                root.cancel();
        }
    }
}
