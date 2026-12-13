import QtQuick
import Quickshell
import Quickshell.Io

// HV1: single request owner. Text is passed through stdin, never argv,
// shell interpolation, a file, a log, a network request or clipboard polling.
Scope {
    id: root
    objectName: "hyperVoiceService"

    readonly property bool busy: state === "STARTING" || state === "SPEAKING" || state === "STOPPING"
    property string state: "IDLE"
    property string statusText: "LOCAL // ESPEAK NG"
    property string pendingText: ""
    property string selectedEngine: "espeak"
    property string activeEngine: "espeak"
    property int speechSequence: 0
    readonly property bool warm: engine.running && activeEngine === "piper" && state === "IDLE"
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

    function receiveSpeechEvent(line) {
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
        interval: root.activeEngine === "piper" ? 30000 : 5000
        repeat: false
        onTriggered: {
            if (root.state !== "STARTING")
                return;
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
        id: stopDeadline
        interval: 1500
        repeat: false
        onTriggered: {
            if (root.state !== "STOPPING")
                return;
            if (engine.running)
                engine.signal(9);
            // Only onExited confirms child retirement.
        }
    }
}
