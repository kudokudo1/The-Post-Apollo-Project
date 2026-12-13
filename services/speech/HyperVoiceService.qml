import QtQuick
import Quickshell
import Quickshell.Io

// HV1: single request owner. Text is passed through stdin, never argv,
// shell interpolation, a file, a log, a network request or clipboard polling.
Scope {
    id: root
    objectName: "hyperVoiceService"

    readonly property bool busy: state === "STARTING" || state === "SPEAKING" || state === "PAUSED" || state === "STOPPING"
    // Explicit standalone seekable READ uses the same original Process slot.
    // A paused session still owns the audio service; TALK cannot acquire it.
    property bool seekableActive: false
    property int transportSequence: 0
    property string transportPending: ""
    property bool transportEnding: false
    property bool transportRetired: false
    property bool transportCanceled: false
    property real playbackPosition: 0
    property real playbackDuration: 0
    readonly property bool playbackPaused: seekableActive && state==="PAUSED"
    readonly property bool playbackReady: seekableActive && !transportPending
        && (state==="SPEAKING" || state==="PAUSED") && !retirementUnknown
    readonly property int maximumSeekableTextLength: 4096
    property string state: "IDLE"
    property string statusText: "LOCAL // ESPEAK NG"
    property string pendingText: ""
    property string selectedEngine: "espeak"
    property string activeEngine: "espeak"
    property int speechSequence: 0
    readonly property bool warm: !seekableActive && engine.running && activeEngine === "piper" && state === "IDLE"
    // Worker lifetime is distinct from audible playback completion.
    property bool workerOutstanding: false
    property bool retirementUnknown: false
    signal speechRetired(bool clean)
    signal speechCompleted()
    signal speechFailed(string reason)

    function endSession() {
        if (state !== "STOPPING" && (busy || warm))
            return stop();
        return false;
    }

    function sendPiperText() {
        warmDeadline.stop();
        speechSequence++;
        engine.write(JSON.stringify({op: "READ", seq: speechSequence, text: pendingText}) + "\n");
        pendingText = "";
        startDeadline.restart();
    }

    function speakSeekable(text) {
        if (typeof text!=="string" || !text.trim() || text.length>maximumSeekableTextLength
                || text.indexOf("\u0000")!==-1 || !engineSelectionReady) return false;
        seekableActive=true;
        transportSequence=0; transportPending=""; transportEnding=false;
        transportRetired=false; transportCanceled=false;
        playbackPosition=0; playbackDuration=0;
        activeEngine=selectedEngine; pendingText=text;
        engine.command=["python3",Quickshell.shellPath("scripts/hypervoice-seekable-read.py"),"--session"];
        state="STARTING"; statusText="GENERATING SEEKABLE AUDIO";
        engine.stdinEnabled=true; workerOutstanding=true; engine.running=true;
        startDeadline.restart();
        return true;
    }
    function sendTransport(op, seconds) {
        if (!seekableActive || !engine.running || transportPending || transportSequence>=4096)
            return false;
        const request={op:op,seq:++transportSequence};
        if (op==="LOAD") { request.text=pendingText; request.engine=activeEngine; pendingText=""; }
        if (op==="SEEK") request.seconds=seconds;
        transportPending=op;
        engine.write(JSON.stringify(request)+"\n");
        transportDeadline.restart();
        return true;
    }
    function requestPlayback(op, seconds) {
        if (!playbackReady || ["PLAY","PAUSE","SEEK"].indexOf(op)<0) return false;
        if (op==="SEEK" && (typeof seconds!=="number" || !Number.isFinite(seconds))) return false;
        if (op==="PLAY" && !playbackPaused || op==="PAUSE" && playbackPaused) return false;
        return sendTransport(op,op==="SEEK"?Math.max(0,Math.min(seconds,playbackDuration)):undefined);
    }
    function failTransport(reason) {
        if (!seekableActive || state==="FAILED" || state==="STOPPING") return;
        startDeadline.stop(); transportDeadline.stop();
        pendingText=""; transportPending="";
        state="FAILED"; statusText=reason;
        speechFailed(reason);
        if (engine.running) {
            engine.signal(15);
            stopDeadline.restart();
        }
    }
    function receiveTransport(line) {
        if (!seekableActive || state==="FAILED" || transportCanceled) return;
        let event;
        try { event=JSON.parse(line); } catch (_) { failTransport("INVALID PLAYBACK RECEIPT"); return; }
        if (!event || event.seq!==transportSequence || !transportPending) {
            failTransport("UNMATCHED PLAYBACK RECEIPT"); return;
        }
        const op=transportPending;
        if (op==="STOP") {
            if (event.event==="RETIRED" && transportEnding && Object.keys(event).length===2) {
                transportRetired=true; transportPending=""; transportDeadline.stop();
            }
            // A malformed final receipt cannot establish completion.
            return;
        }
        if (event.event!==(op==="LOAD"?"READY":"STATE")
                || Object.keys(event).length!==6
                || !Number.isFinite(event.position) || !Number.isFinite(event.duration)
                || event.duration<=0 || event.position<0 || event.position>event.duration
                || typeof event.paused!=="boolean" || typeof event.eof!=="boolean") {
            failTransport("INVALID PLAYBACK STATE"); return;
        }
        transportPending=""; transportDeadline.stop(); startDeadline.stop();
        playbackPosition=event.position; playbackDuration=event.duration;
        if (event.eof) {
            transportEnding=true; state="STOPPING"; statusText="FINISHING PLAYBACK";
            if (!sendTransport("STOP")) { transportEnding=false; engine.signal(15); }
            stopDeadline.restart();
            return;
        }
        state=event.paused?"PAUSED":"SPEAKING";
        statusText=(event.paused?"PAUSED":"PLAYING")+" // "+activeEngine.toUpperCase();
        if (op==="LOAD" && !sendTransport("PLAY")) failTransport("PLAYBACK START REFUSED");
    }
    function receiveSpeechEvent(line) {
        if (seekableActive) { receiveTransport(line); return; }
        if (activeEngine !== "piper" || state === "STOPPING" || state === "FAILED")
            return;
        let event;
        try { event = JSON.parse(line); } catch (_) { return; }
        if (!event || event.seq !== speechSequence)
            return;
        if (event.event === "STARTED" && state === "STARTING") {
            startDeadline.stop();
            state = "SPEAKING";
            statusText = "SPEAKING // PIPER";
        } else if (event.event === "COMPLETE" && state === "SPEAKING") {
            state = "IDLE";
            statusText = "COMPLETE // PIPER WARM";
            if (speechSequence >= 256) {
                stop();
            } else {
                warmDeadline.restart();
            }
            speechCompleted();
        }
    }

    readonly property bool engineSelectionReady: !busy && !engine.running && !workerOutstanding && !retirementUnknown
        && ["espeak","piper"].includes(selectedEngine)

    function selectEngine(expected, target) {
        if (!engineSelectionReady || expected!==selectedEngine || target===expected
                || !["espeak","piper"].includes(target)) return false;
        selectedEngine = target;
        statusText = selectedEngine === "piper" ? "LOCAL // PIPER (FORTUNE)" : "LOCAL // ESPEAK NG";
        return true;
    }
    function toggleEngine() {
        return selectEngine(selectedEngine, selectedEngine==="espeak" ? "piper" : "espeak");
    }
    readonly property int maximumTextLength: 65536

    function speak(text) {
        const value = String(text || "");
        if (busy || retirementUnknown || (workerOutstanding && !warm) || (engine.running && !warm))
            return false;
        if (!value.trim() || value.length > maximumTextLength || value.indexOf("\u0000") !== -1) {
            statusText = "TEXT EMPTY OR UNSUPPORTED // MAX 65536";
            return false;
        }
        pendingText = value;
        if (warm) {
            state = "STARTING";
            statusText = "STARTING // PIPER WARM";
            sendPiperText();
            return true;
        }
        speechSequence = 0;
        activeEngine = selectedEngine;
        engine.command = activeEngine === "piper"
            ? ["python3", Quickshell.shellPath("scripts/hypervoice-piper-read.py"), "--session"]
            : ["sh", "-c", "exec espeak-ng --stdin"];
        state = "STARTING";
        statusText = "STARTING // " + activeEngine.toUpperCase();
        engine.stdinEnabled = true;
        workerOutstanding = true;
        engine.running = true;
        startDeadline.restart();
        return true;
    }

    function stop() {
        if (state === "STOPPING" || (!busy && !warm))
            return false;
        warmDeadline.stop();
        if (seekableActive) {
            transportCanceled=true; transportEnding=false;
            transportPending=""; transportDeadline.stop();
        }
        pendingText = "";
        state = "STOPPING";
        statusText = "STOPPING";
        startDeadline.stop();
        // Retain custody until the child actually exits.
        engine.signal(15);
        stopDeadline.restart();
        return true;
    }

    Process {
        id: engine
        // Fixed wrapper replaces itself with the local synthesizer. The
        // user-controlled text only travels through the child's stdin.
        command: ["sh", "-c", "exec espeak-ng --stdin"]
        stdinEnabled: false

        stdout: SplitParser {
            onRead: line => root.receiveSpeechEvent(line)
        }

        onStarted: {
            startDeadline.stop();
            if (root.state !== "STARTING") {
                stdinEnabled = false;
                signal(9);
                return;
            }
            if (root.seekableActive) {
                if (!root.sendTransport("LOAD")) root.failTransport("PLAYBACK LOAD REFUSED");
                return;
            }
            if (root.activeEngine === "piper") {
                root.sendPiperText();
                return;
            }
            write(root.pendingText);
            root.pendingText = "";
            stdinEnabled = false;
            root.state = "SPEAKING";
            root.statusText = "SPEECH REQUEST // " + root.activeEngine.toUpperCase();
        }

        onExited: function(exitCode, exitStatus) {
            startDeadline.stop();
            stopDeadline.stop();
            warmDeadline.stop();
            root.pendingText = "";
            if (root.seekableActive) {
                transportDeadline.stop();
                const complete=exitStatus===0 && exitCode===0 && root.transportEnding && root.transportRetired;
                const canceled=root.transportCanceled && exitStatus===0 && (exitCode===0 || exitCode===143);
                // The worker returns only after its original child cleanup.
                // Unknown/forced termination is never evidence of retirement.
                const clean=exitStatus===0 && [0,143,65,69,71].includes(exitCode);
                const priorFailure=root.state==="FAILED";
                root.seekableActive=false; root.transportPending="";
                root.transportEnding=false; root.transportRetired=false; root.transportCanceled=false;
                root.workerOutstanding=false;
                if (!clean) root.retirementUnknown=true;
                root.state=complete||canceled?"IDLE":"FAILED";
                root.statusText=!clean?"AUDIO CUSTODY UNKNOWN // RESTART REQUIRED"
                    :complete?"PLAYBACK COMPLETE":canceled?"STOPPED"
                    :exitCode===69?"SEEKABLE ENGINE UNAVAILABLE // SELECT DIRECT"
                    :priorFailure?root.statusText:"PLAYBACK FAILED // READY TO RETRY";
                if (!complete) { root.playbackPosition=0; root.playbackDuration=0; }
                if (complete) root.speechCompleted();
                else if (!canceled && !priorFailure) root.speechFailed(root.statusText);
                root.speechRetired(clean);
                return;
            }
            const wasIdle = root.state === "IDLE";
            // A forced death does not prove the playback descendant was reaped.
            const clean = exitStatus === 0 && (exitCode === 0 || exitCode === 143 || exitCode === 65 || exitCode === 69 || exitCode === 127);
            root.workerOutstanding = false;
            if (!clean) root.retirementUnknown = true;
            if (root.state === "STOPPING") {
                root.state = "IDLE";
                root.statusText = "STOPPED";
            } else if (root.state !== "FAILED") {
                const success = exitCode === 0 && exitStatus === 0 && (root.activeEngine !== "piper" || wasIdle);
                root.state = success ? "IDLE" : "FAILED";
                root.statusText = success ? (wasIdle ? "LOCAL // PIPER RELEASED" : "COMPLETE")
                    : root.activeEngine === "piper" && exitCode === 69 ? "PIPER UNAVAILABLE // SELECT ESPEAK"
                    : exitCode === 127 ? "SPEECH ENGINE NOT INSTALLED"
                    : "SPEECH FAILED // EXIT " + exitCode;
                if (!success) root.speechFailed(root.statusText);
                else if (!wasIdle) root.speechCompleted();
            }
            root.speechRetired(clean);
        }
    }

    // One-shot deadlines, armed only by a user request. No idle probes.
    Timer {
        id: startDeadline
        interval: root.seekableActive ? 45000 : root.activeEngine === "piper" ? 30000 : 5000
        repeat: false
        onTriggered: {
            if (root.state !== "STARTING")
                return;
            if (root.seekableActive) { root.failTransport("PLAYBACK START TIMEOUT"); return; }
            root.pendingText = "";
            root.state = "FAILED";
            root.statusText = "SPEECH START TIMEOUT";
            root.speechFailed(root.statusText);
            if (engine.running)
                engine.signal(9);
        }
    }

    // Retire locally before the worker\'s independent 120-second deadline.
    Timer {
        id: warmDeadline
        interval: 115000
        repeat: false
        onTriggered: if (root.warm) root.endSession()
    }

    Timer {
        id: transportPoll
        interval: 400
        repeat: true
        running: root.seekableActive && root.state==="SPEAKING"
        onTriggered: if (root.playbackReady) root.sendTransport("STATUS")
    }
    Timer {
        id: transportDeadline
        interval: root.transportPending==="LOAD"?45000:16000
        repeat: false
        onTriggered: root.failTransport("PLAYBACK RECEIPT TIMEOUT")
    }
    Timer {
        id: stopDeadline
        interval: root.seekableActive?4000:1500
        repeat: false
        onTriggered: {
            if (root.state !== "STOPPING" && !(root.seekableActive && root.state==="FAILED"))
                return;
            if (engine.running)
                engine.signal(9);
            // Only onExited confirms child retirement.
        }
    }
}
