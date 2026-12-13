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

    function toggleEngine() {
        if (busy || engine.running)
            return false;
        selectedEngine = selectedEngine === "espeak" ? "piper" : "espeak";
        statusText = selectedEngine === "piper" ? "LOCAL // PIPER (FORTUNE)" : "LOCAL // ESPEAK NG";
        return true;
    }
    readonly property int maximumTextLength: 65536

    function speak(text) {
        const value = String(text || "");
        if (busy || engine.running)
            return false;
        if (!value.trim() || value.length > maximumTextLength || value.indexOf("\u0000") !== -1) {
            statusText = "TEXT EMPTY OR UNSUPPORTED // MAX 65536";
            return false;
        }
        pendingText = value;
        activeEngine = selectedEngine;
        engine.command = activeEngine === "piper"
            ? ["python3", Quickshell.shellPath("scripts/hypervoice-piper-read.py")]
            : ["sh", "-c", "exec espeak-ng --stdin"];
        state = "STARTING";
        statusText = "STARTING // " + activeEngine.toUpperCase();
        engine.stdinEnabled = true;
        engine.running = true;
        startDeadline.restart();
        return true;
    }

    function stop() {
        if (!busy)
            return false;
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

        onStarted: {
            startDeadline.stop();
            if (root.state !== "STARTING") {
                stdinEnabled = false;
                signal(9);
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
            root.pendingText = "";
            if (root.state === "STOPPING") {
                root.state = "IDLE";
                root.statusText = "STOPPED";
            } else if (root.state !== "FAILED") {
                root.state = exitCode === 0 && exitStatus === 0 ? "IDLE" : "FAILED";
                root.statusText = exitCode === 0 && exitStatus === 0 ? "COMPLETE"
                    : root.activeEngine === "piper" && exitCode === 69 ? "PIPER UNAVAILABLE // SELECT ESPEAK"
                    : exitCode === 127 ? "SPEECH ENGINE NOT INSTALLED"
                    : "SPEECH FAILED // EXIT " + exitCode;
            }
        }
    }

    // One-shot deadlines, armed only by a user request. No idle probes.
    Timer {
        id: startDeadline
        interval: 5000
        repeat: false
        onTriggered: {
            if (root.state !== "STARTING")
                return;
            root.pendingText = "";
            root.state = "FAILED";
            root.statusText = "SPEECH START TIMEOUT";
            if (engine.running)
                engine.signal(9);
        }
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
