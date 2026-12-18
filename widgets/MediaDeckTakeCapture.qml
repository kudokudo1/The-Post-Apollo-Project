import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id:capture
    visible:false
    property bool panelOpen:false
    property string sourceSerial:""
    property string capturedSerial:""
    property string phase:"idle"
    property string captureKind:""
    property string memoSource:"mic"
    readonly property bool memoActive: (captureKind === "memo" || captureKind === "memo-hi-fi") && phase !== "idle"
    readonly property bool canMemo: panelOpen && !busy && phase === "idle"
        && (memoSource === "mic" || (memoSource === "hi-fi" && /^[1-9][0-9]{0,19}$/.test(sourceSerial)))
    property string lastTake:""
    readonly property string takesDirectory: Quickshell.dataDir + "/hi-fi-takes"
    property var savedTakes: []
    property bool refreshQueued:false
    property string errorText:""
    readonly property bool recording: phase === "recording" || phase === "paused"
    readonly property bool paused: phase === "paused"
    readonly property bool busy: worker.running
    readonly property bool canPause: recording && !memoActive
    readonly property bool canRecord: panelOpen && !busy && phase === "idle" && /^[1-9][0-9]{0,19}$/.test(sourceSerial)
    readonly property string statusText: errorText || (busy ? "VERIFYING / SAVING TAKE"
        : canRecord ? "RECORD FROM HI-FI STREAM" : "NO VERIFIED HI-FI STREAM")

    function refreshTakes() {
        if (!panelOpen) return;
        if (listWorker.running) {
            refreshQueued = true;
            return;
        }
        listWorker.exec(["/usr/bin/python3", "-B", Quickshell.shellPath("scripts/audio/hifi_record_take.py"),
                         "--list-takes", "--directory", takesDirectory]);
    }

    function startCapture() {
        if (!canRecord) return false;
        captureKind = "stream";
        capturedSerial = sourceSerial;
        errorText = "";
        phase = "starting";
        worker.exec(["/usr/bin/python3", "-B", Quickshell.shellPath("scripts/audio/hifi_record_take.py"),
                     "--serial", capturedSerial, "--directory", takesDirectory]);
        return true;
    }
    function startMemo() {
        if (!canMemo) return false;
        const mic = memoSource === "mic";
        captureKind = mic ? "memo" : "memo-hi-fi";
        capturedSerial = mic ? "" : sourceSerial;
        errorText = "";
        phase = "starting";
        const args = ["/usr/bin/python3", "-B", Quickshell.shellPath("scripts/audio/hifi_record_take.py")];
        if (mic) args.push("--mic-memo");
        else args.push("--serial", capturedSerial);
        args.push("--directory", takesDirectory);
        worker.exec(args);
        return true;
    }
    function stopMemo() {
        if (!memoActive) return false;
        return stopCapture();
    }
    function pauseCapture() {
        if (!canPause || paused || !busy) return false;
        worker.write("pause\n");
        return true;
    }
    function resumeCapture() {
        if (!canPause || !paused || !busy) return false;
        worker.write("resume\n");
        return true;
    }
    function stopCapture() {
        if (!busy || phase === "stopping") return false;
        phase = "stopping";
        worker.write("stop\n");
        return true;
    }
    onPanelOpenChanged: {
        if (panelOpen) refreshTakes();
        else { refreshQueued = false; stopCapture(); }
    }

    Process {
        id:listWorker
        stdout: SplitParser {
            onRead: line => {
                let event;
                try { event = JSON.parse(line); } catch (_) { return; }
                if (event.state === "takes" && Array.isArray(event.takes))
                    capture.savedTakes = event.takes;
            }
        }
        onExited: if (capture.refreshQueued) {
            capture.refreshQueued = false;
            capture.refreshTakes();
        }
    }
    onSourceSerialChanged: if (busy && (captureKind === "stream" || captureKind === "memo-hi-fi") && capturedSerial !== sourceSerial) stopCapture()

    Process {
        id:worker
        stdinEnabled:true
        stdout: SplitParser {
            onRead: line => {
                let event;
                try { event = JSON.parse(line); } catch (_) { return; }
                if ((event.state === "recording" || event.state === "paused") && capture.phase !== "stopping")
                    capture.phase = event.state;
                if (event.state === "saved" && typeof event.take === "string" && event.take.startsWith("file:///")) {
                    capture.lastTake = event.take;
                    capture.refreshTakes();
                    capture.phase = "idle";
                } else if (event.state === "cancelled") {
                    capture.phase = "idle";
                } else if (event.state === "error") {
                    capture.errorText = String(event.reason || "RECORDING UNAVAILABLE").slice(0,90);
                    capture.phase = "idle";
                }
            }
        }
        onExited: (code,status) => {
            if (capture.phase !== "idle" && code !== 0)
                capture.errorText = "RECORDING NOT SAVED";
            capture.phase = "idle";
            capture.capturedSerial = "";
            capture.captureKind = "";
        }
    }
}
