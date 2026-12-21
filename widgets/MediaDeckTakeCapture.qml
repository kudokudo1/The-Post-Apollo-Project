import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id:capture
    visible:false
    property bool panelOpen:false
    property bool takeListingAllowed: panelOpen
    property string sourceSerial:""
    property string capturedSerial:""
    property string verifiedMicSerial: ""
    property string phase:"idle"
    property string captureKind:""
    property string patchTicket: ""
    property string capturedPatch: ""
    property string recordSource: "hi-fi"
    // Only the seated media owner may supply this exact immutable blank receipt.
    property var seatedVoiceOGraphBlank: null
    property var probedVoiceOGraphBlank: null
    property var probingVoiceOGraphBlank: null
    property var capturedVoiceOGraphBlank: null
    readonly property bool voiceOGraphEncodingAvailable: !!seatedVoiceOGraphBlank
        && probedVoiceOGraphBlank === seatedVoiceOGraphBlank
    readonly property bool canVoiceOGraphRecord: canRecord && voiceOGraphEncodingAvailable
        && validVoiceOGraphBlank(seatedVoiceOGraphBlank)
    signal voiceOGraphRecorded(var blank, var receipt)

    function validVoiceOGraphBlank(blank) {
        return !!blank && blank.kind === "blank-voice-o-graph"
            && blank.id === "stock:voice-o-graph";
    }

    function probeVoiceOGraphEncoder() {
        if (!panelOpen || voiceOGraphProbe.running || !validVoiceOGraphBlank(seatedVoiceOGraphBlank)) return;
        probingVoiceOGraphBlank = seatedVoiceOGraphBlank;
        voiceOGraphProbe.exec(["/usr/bin/python3", "-B", Quickshell.shellPath("scripts/audio/hifi_record_take.py"),
            "--opus-capability", "--directory", takesDirectory]);
    }

    onSeatedVoiceOGraphBlankChanged: {
        probedVoiceOGraphBlank = null;
        if (capturedVoiceOGraphBlank && capturedVoiceOGraphBlank !== seatedVoiceOGraphBlank) interruptCapture();
        probeVoiceOGraphEncoder();
    }
    onRecordSourceChanged: if (capturedVoiceOGraphBlank) interruptCapture()

    Process {
        id: voiceOGraphProbe
        stdout: StdioCollector { id: voiceOGraphProbeReply }
        onExited: code => {
            const exact = capture.probingVoiceOGraphBlank;
            capture.probingVoiceOGraphBlank = null;
            let event = null;
            try { if (!code) event = JSON.parse(voiceOGraphProbeReply.text); } catch (_) {}
            if (capture.panelOpen && exact && exact === capture.seatedVoiceOGraphBlank
                    && event?.state === "opus-capability" && event.available === true)
                capture.probedVoiceOGraphBlank = exact;
            if (exact !== capture.seatedVoiceOGraphBlank) Qt.callLater(capture.probeVoiceOGraphEncoder);
        }
    }
    readonly property bool memoActive: captureKind === "memo" && phase !== "idle"
    readonly property bool canMemo: panelOpen && !busy && !trashBusy && phase === "idle"
    property string replayMeterTake: ""
    property int replayMeterPosition: 0
    readonly property string desiredReplay: panelOpen && phase === "idle" ? replayMeterTake : ""
    property string activeReplay: ""
    property string completedReplay: ""
    property bool retiringReplay: false
    property int lastMeterPosition: -1
    property real captureLeft: 0
    property real captureRight: 0
    property real replayLeft: 0
    property real replayRight: 0
    readonly property real meterLeft: !panelOpen ? 0 : phase === "recording" ? captureLeft
        : !retiringReplay && desiredReplay && desiredReplay === activeReplay ? replayLeft : 0
    readonly property real meterRight: !panelOpen ? 0 : phase === "recording" ? captureRight
        : !retiringReplay && desiredReplay && desiredReplay === activeReplay ? replayRight : 0
    onDesiredReplayChanged: {
        completedReplay = "";
        replayLeft = replayRight = 0;
        lastMeterPosition = -1;
        syncReplayMeter();
    }

    function readLevel(event) {
        return Number.isFinite(event.left) && Number.isFinite(event.right)
            && event.left >= 0 && event.left <= 1 && event.right >= 0 && event.right <= 1;
    }
    function syncReplayMeter() {
        if (activeReplay) {
            if (activeReplay !== desiredReplay && !retiringReplay) {
                retiringReplay = true;
                playbackMeter.running = false;
            }
            return;
        }
        if (!desiredReplay || desiredReplay === completedReplay) return;
        activeReplay = desiredReplay;
        playbackMeter.exec(["/usr/bin/python3", "-B", Quickshell.shellPath("scripts/audio/hifi_record_take.py"),
            "--meter-take", activeReplay, "--directory", takesDirectory]);
    }
    Timer {
        interval: 85
        repeat: true
        running: !capture.retiringReplay && playbackMeter.running && !!capture.activeReplay && capture.activeReplay === capture.desiredReplay
        onTriggered: {
            const position = Math.max(0, capture.replayMeterPosition);
            if (position !== capture.lastMeterPosition) {
                capture.lastMeterPosition = position;
                playbackMeter.write(position + "\n");
            }
        }
    }
    Timer {
        id: captureMeterExpiry
        interval: 420
        onTriggered: capture.captureLeft = capture.captureRight = 0
    }
    Timer {
        id: replayMeterExpiry
        interval: 420
        onTriggered: capture.replayLeft = capture.replayRight = 0
    }
    Process {
        id: playbackMeter
        stdinEnabled: true
        stdout: SplitParser {
            onRead: line => {
                if (capture.retiringReplay || !capture.activeReplay || capture.activeReplay !== capture.desiredReplay) return;
                let event;
                try { event = JSON.parse(line); } catch (_) { return; }
                if (event.state !== "level" || !capture.readLevel(event)
                        || !Number.isInteger(event.position)
                        || Math.abs(event.position - capture.replayMeterPosition) > 450) return;
                capture.replayLeft = event.left;
                capture.replayRight = event.right;
                replayMeterExpiry.restart();
            }
        }
        onExited: {
            capture.completedReplay = capture.retiringReplay ? "" : capture.activeReplay;
            capture.retiringReplay = false;
            capture.activeReplay = "";
            capture.replayLeft = capture.replayRight = 0;
            replayMeterExpiry.stop();
            if (capture.desiredReplay !== capture.completedReplay)
                Qt.callLater(capture.syncReplayMeter);
        }
    }
    onPhaseChanged: {
        if (phase === "idle" || phase === "starting") verifiedMicSerial = "";
        captureLeft = captureRight = 0;
        captureMeterExpiry.stop();
    }
    property string lastTake:""
    readonly property string takesDirectory: Quickshell.dataDir + "/hi-fi-takes"
    property var savedTakes: []
    property var savedTakeIdentities: ({})
    property string pendingTrash: ""
    property string trashStatus: ""
    readonly property bool trashBusy: pendingTrash !== ""
    signal takeTrashed(string uri, string neighbor)
    function canTrashTake(uri) {
        return panelOpen && phase === "idle" && !busy && !trashBusy
            && savedTakes.includes(uri) && typeof savedTakeIdentities[uri] === "string"
            && /^[0-9]+(?::[0-9]+){4}$/.test(savedTakeIdentities[uri]);
    }
    function trashTake(uri) {
        if (!canTrashTake(uri)) return false;
        pendingTrash = uri;
        trashStatus = "MOVING TO TRASH…";
        trashWorker.exec(["/usr/bin/python3", "-B", Quickshell.shellPath("scripts/audio/hifi_record_take.py"),
            "--trash-take", uri, "--take-identity", savedTakeIdentities[uri], "--directory", takesDirectory]);
        return true;
    }
    function confirmTakeTrashed(uri) {
        const index = savedTakes.indexOf(uri);
        if (!pendingTrash || uri !== pendingTrash || index < 0) return false;
        // The browser shows newest first: prefer the next visible row, or
        // the previous one when the row removed was at the bottom.
        const neighbor = savedTakes[index - 1] || savedTakes[index + 1] || "";
        if (lastTake === uri) lastTake = "";
        savedTakes = savedTakes.filter(take => take !== uri);
        const identities = Object.assign({}, savedTakeIdentities);
        delete identities[uri];
        savedTakeIdentities = identities;
        trashStatus = "MOVED TO TRASH";
        takeTrashed(uri, neighbor);
        return true;
    }
    Process {
        id: trashWorker
        stdout: SplitParser {
            onRead: line => {
                if (!capture.pendingTrash) return;
                let event;
                try { event = JSON.parse(line); } catch (_) { return; }
                if (event.state === "trashed") {
                    capture.confirmTakeTrashed(event.take);
                } else if (event.state === "trash-error") {
                    capture.trashStatus = String(event.reason || "TRASH UNAVAILABLE").slice(0, 80);
                }
            }
        }
        onExited: {
            capture.pendingTrash = "";
            if (capture.trashStatus === "MOVING TO TRASH…") capture.trashStatus = "TRASH NOT CONFIRMED";
            capture.refreshTakes();
        }
    }
    property bool refreshQueued:false
    property string errorText:""
    readonly property bool recording: phase === "recording" || phase === "paused"
    readonly property bool paused: phase === "paused"
    readonly property bool busy: worker.running
    readonly property bool canPause: recording && !memoActive
    readonly property bool canRecord: canMemo && (recordSource === "mic"
        || (recordSource === "px6" && !!patchTicket)
        || (recordSource === "hi-fi" && /^[1-9][0-9]{0,19}$/.test(sourceSerial)))
    readonly property string statusText: errorText || (busy ? "VERIFYING / SAVING TAKE"
        : recordSource === "mic" ? "RECORD FROM MICROPHONE"
        : recordSource === "px6" ? (patchTicket ? "RECORD FROM PATCH IN" : "PATCH IN / NO VERIFIED SOURCE")
        : canRecord ? "RECORD FROM HI-FI STREAM" : "NO VERIFIED HI-FI STREAM")

    function refreshTakes() {
        if (!takeListingAllowed) return;
        if (listWorker.running) {
            refreshQueued = true;
            return;
        }
        listWorker.exec(["/usr/bin/python3", "-B", Quickshell.shellPath("scripts/audio/hifi_record_take.py"),
                         "--list-takes", "--directory", takesDirectory]);
    }

    function startCapture() {
        return !validVoiceOGraphBlank(seatedVoiceOGraphBlank) && startCaptureForBlank(null);
    }
    function startVoiceOGraphCapture(blank) {
        if (!canVoiceOGraphRecord || blank !== seatedVoiceOGraphBlank) return false;
        return startCaptureForBlank(blank);
    }
    function startCaptureForBlank(blank) {
        if (!canRecord || (blank ? (!canVoiceOGraphRecord || blank !== seatedVoiceOGraphBlank)
                : validVoiceOGraphBlank(seatedVoiceOGraphBlank))) return false;
        capturedVoiceOGraphBlank = blank;
        const mic = recordSource === "mic";
        const patched = recordSource === "px6";
        capturedPatch = patched ? patchTicket : "";
        captureKind = mic ? "record-mic" : patched ? "patch" : "stream";
        capturedSerial = mic ? "" : sourceSerial;
        errorText = "";
        phase = "starting";
        const route = mic ? ["--mic-record"] : patched
            ? ["--record-patch", ...JSON.parse(capturedPatch).slice(1)]
            : ["--serial", capturedSerial];
        worker.exec(["/usr/bin/python3", "-B", Quickshell.shellPath("scripts/audio/hifi_record_take.py")]
            .concat(route, ["--directory", takesDirectory], blank ? ["--format", "opus"] : []));
        return true;
    }
    function startMemo() {
        if (!canMemo) return false;
        captureKind = "memo";
        capturedSerial = "";
        errorText = "";
        phase = "starting";
        worker.exec(["/usr/bin/python3", "-B", Quickshell.shellPath("scripts/audio/hifi_record_take.py"),
            "--mic-memo", "--directory", takesDirectory]);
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
        // Legacy callers (including panel close) may never finalize a Voice-O-Graph.
        return capturedVoiceOGraphBlank ? interruptCapture() : finalizeCapture();
    }
    function stopVoiceOGraphCapture(blank) {
        if (!panelOpen || !blank || blank !== capturedVoiceOGraphBlank || blank !== seatedVoiceOGraphBlank)
            return false;
        if ((captureKind === "patch" && (recordSource !== "px6" || patchTicket !== capturedPatch))
                || (captureKind === "stream" && (recordSource !== "hi-fi" || sourceSerial !== capturedSerial))
                || (captureKind === "record-mic" && recordSource !== "mic")) {
            interruptCapture();
            return false;
        }
        return finalizeCapture();
    }
    function interruptCapture() {
        if (!capturedVoiceOGraphBlank) return finalizeCapture();
        if (!busy || phase === "cancelling") return false;
        phase = "cancelling";
        // Queued input covers startup; SIGTERM covers already-running encoding.
        worker.write("cancel\n");
        worker.signal(15);
        return true;
    }
    function finalizeCapture() {
        if (!busy || phase === "stopping" || phase === "cancelling") return false;
        phase = "stopping";
        worker.write("stop\n");
        return true;
    }
    onPanelOpenChanged: {
        if (panelOpen) { refreshTakes(); probeVoiceOGraphEncoder(); }
        else { probedVoiceOGraphBlank = null; interruptCapture(); }
    }
    onTakeListingAllowedChanged: {
        if (takeListingAllowed) refreshTakes();
        else refreshQueued = false;
    }

    Process {
        id:listWorker
        stdout: SplitParser {
            onRead: line => {
                let event;
                try { event = JSON.parse(line); } catch (_) { return; }
                if (event.state === "takes" && Array.isArray(event.takes) && !capture.trashBusy) {
                    capture.savedTakeIdentities = event.identities || ({});
                    capture.savedTakes = event.takes;
                }
            }
        }
        onExited: if (capture.refreshQueued) {
            capture.refreshQueued = false;
            capture.refreshTakes();
        }
    }
    onPatchTicketChanged: if (busy && captureKind === "patch" && patchTicket !== capturedPatch) interruptCapture()
    onSourceSerialChanged: if (busy && captureKind === "stream" && capturedSerial !== sourceSerial) interruptCapture()

    Process {
        id:worker
        stdinEnabled:true
        stdout: SplitParser {
            onRead: line => {
                let event;
                try { event = JSON.parse(line); } catch (_) { return; }
                if (event.state === "level" && capture.panelOpen && capture.phase === "recording" && capture.readLevel(event)) {
                    capture.captureLeft = event.left;
                    capture.captureRight = event.right;
                    captureMeterExpiry.restart();
                }
                if ((event.state === "recording" || event.state === "paused") && capture.phase !== "stopping" && capture.phase !== "cancelling") {
                    capture.verifiedMicSerial = (capture.captureKind === "memo" || capture.captureKind === "record-mic")
                        && typeof event.micSerial === "string" && /^[1-9][0-9]{0,19}$/.test(event.micSerial)
                        ? event.micSerial : "";
                    capture.phase = event.state;
                }
                if (event.state === "saved" && typeof event.take === "string" && event.take.startsWith("file:///")) {
                    if (capture.capturedVoiceOGraphBlank) {
                        if (capture.phase === "stopping" && capture.panelOpen
                                && capture.capturedVoiceOGraphBlank === capture.seatedVoiceOGraphBlank
                                && event.format === "ogg" && event.codec === "opus" && event.take.endsWith(".opus")
                                && typeof event.path === "string" && event.path.startsWith(capture.takesDirectory + "/")
                                && typeof event.identity === "string" && /^(?:[0-9]+:){4}[0-9]+$/.test(event.identity)
                                && Number.isFinite(event.seconds) && event.seconds >= 0)
                            capture.voiceOGraphRecorded(capture.capturedVoiceOGraphBlank,
                                Object.freeze({kind:"voice-o-graph-opus", codec:"opus", format:"ogg",
                                    path:event.path, uri:event.take, identity:event.identity, seconds:event.seconds}));
                    } else if (!event.format || event.format === "wav") {
                        capture.lastTake = event.take;
                        capture.refreshTakes();
                    }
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
            if (capture.phase !== "idle" && capture.phase !== "cancelling" && code !== 0)
                capture.errorText = "RECORDING NOT SAVED";
            capture.phase = "idle";
            capture.capturedSerial = "";
            capture.captureKind = "";
            capture.capturedVoiceOGraphBlank = null;
        }
    }
}
