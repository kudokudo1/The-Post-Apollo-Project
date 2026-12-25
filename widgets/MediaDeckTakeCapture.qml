import QtQuick
import Quickshell
import Quickshell.Io
import "../components/Px7DiscStack.js" as DiscStack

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
    // PX-7's local capture permission only; never changes a PipeWire
    // microphone device's mute, default input, or another app's capture.
    property bool microphoneEnabled: true
    readonly property bool microphoneCaptureActive: (captureKind === "memo" || captureKind === "record-mic")
        && phase !== "idle"
    onMicrophoneEnabledChanged: if (!microphoneEnabled) stopMicrophoneCapture()
    // Only the seated media owner may supply this exact immutable blank receipt.
    property bool domeRecordMode: false
    property var domeRecordTop: null
    readonly property string domeBlockReason: domeRecordMode
        ? (seatedOggBlank?.disc===domeRecordTop || seatedEncodedBlank?.disc===domeRecordTop) ? "" : DiscStack.domeRecordBlock(domeRecordTop,seatedVoiceOGraphBlank) : ""
    // These are real receipts, not replaceable strings. Changing the
    // visible physical top interrupts a live typed session immediately.
    onDomeRecordTopChanged: if ((capturedVoiceOGraphBlank
            && capturedVoiceOGraphBlank.disc !== domeRecordTop) || (capturedOggBlank
            && capturedOggBlank.disc !== domeRecordTop) || (capturedEncodedBlank
            && capturedEncodedBlank.disc !== domeRecordTop)) interruptCapture()
    onDomeRecordModeChanged: if ((!domeRecordMode && capturedVoiceOGraphBlank) || (domeRecordMode && capturedDataPlayBlank)) interruptCapture()
    property var seatedVoiceOGraphBlank: null
    property var probedVoiceOGraphBlank: null
    property var probingVoiceOGraphBlank: null
    property var capturedVoiceOGraphBlank: null
    readonly property bool voiceOGraphEncodingAvailable: !!seatedVoiceOGraphBlank
        && probedVoiceOGraphBlank === seatedVoiceOGraphBlank
    readonly property bool canVoiceOGraphRecord: captureSourceReady && domeRecordMode && !domeBlockReason
        && !specialMediaConflict && !seatedMiniDiscBlank && voiceOGraphEncodingAvailable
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
    property var seatedOggBlank: null
    property var probedOggBlank: null
    property var probingOggBlank: null
    property var capturedOggBlank: null
    readonly property bool canOggRecord: captureSourceReady && !specialMediaConflict
        && !!seatedOggBlank && seatedOggBlank.disc===domeRecordTop && !seatedMiniDiscBlank
        && !seatedVoiceOGraphBlank && probedOggBlank===seatedOggBlank
    signal oggRecorded(var blank,var receipt)
    function probeOggEncoder() {
        if (!panelOpen || oggProbe.running || seatedOggBlank?.kind!=="blank-ogg-vorbis") return;
        probingOggBlank=seatedOggBlank;
        oggProbe.exec(["/usr/bin/python3","-B",Quickshell.shellPath("scripts/audio/hifi_record_take.py"),
            "--vorbis-capability","--directory",takesDirectory]);
    }
    onSeatedOggBlankChanged: {
        probedOggBlank=null;
        if (capturedOggBlank && capturedOggBlank!==seatedOggBlank) interruptCapture();
        probeOggEncoder();
    }
    Process {
        id:oggProbe
        stdout:StdioCollector { id:oggProbeReply }
        onExited: code=> {
            const exact=capture.probingOggBlank;
            capture.probingOggBlank=null;
            let event=null;
            try { if (!code) event=JSON.parse(oggProbeReply.text); } catch (_) {}
            if (capture.panelOpen && exact && exact===capture.seatedOggBlank
                    && event?.state==="vorbis-capability" && event.available===true) capture.probedOggBlank=exact;
            if (exact!==capture.seatedOggBlank) Qt.callLater(capture.probeOggEncoder);
        }
    }
    property var seatedEncodedBlank: null
    property var probedEncodedBlank: null
    property var probingEncodedBlank: null
    property var capturedEncodedBlank: null
    readonly property bool canEncodedRecord: captureSourceReady && !specialMediaConflict
        && !!seatedEncodedBlank && seatedEncodedBlank.disc===domeRecordTop && !seatedMiniDiscBlank
        && !seatedVoiceOGraphBlank && !seatedOggBlank && probedEncodedBlank===seatedEncodedBlank
    signal encodedRecorded(var blank,var receipt)
    function probeEncodedEncoder() {
        const exact=seatedEncodedBlank;
        if (!panelOpen || encodedProbe.running || exact?.kind!=="blank-encoded-disc"
                || !validEncodedMode(exact)) return;
        probingEncodedBlank=exact;
        encodedProbe.exec(["/usr/bin/python3","-B",Quickshell.shellPath("scripts/audio/hifi_record_take.py"),
            "--"+exact.mode+"-capability","--directory",takesDirectory]);
    }
    onSeatedEncodedBlankChanged: {
        probedEncodedBlank=null;
        if (capturedEncodedBlank && capturedEncodedBlank!==seatedEncodedBlank) interruptCapture();
        probeEncodedEncoder();
    }
    Process {
        id: encodedProbe
        stdout:StdioCollector { id:encodedProbeReply }
        onExited: code=> {
            const exact=capture.probingEncodedBlank;
            capture.probingEncodedBlank=null;
            let event=null;
            try { if (!code) event=JSON.parse(encodedProbeReply.text); } catch (_) {}
            if (capture.panelOpen && exact && exact===capture.seatedEncodedBlank
                    && event?.state===exact.mode+"-capability" && event.available===true) capture.probedEncodedBlank=exact;
            if (exact!==capture.seatedEncodedBlank) Qt.callLater(capture.probeEncodedEncoder);
        }
    }
    property bool specialMediaConflict: false
    readonly property bool typedCaptureActive: !!capturedVoiceOGraphBlank || !!capturedMiniDiscBlank || !!capturedOggBlank || !!capturedEncodedBlank || !!capturedDataPlayBlank
    onSpecialMediaConflictChanged: if (specialMediaConflict && typedCaptureActive) interruptCapture()
    onRecordSourceChanged: if (typedCaptureActive) interruptCapture()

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
    property var seatedDataPlayBlank: null
    property var probedDataPlayBlank: null
    property var probingDataPlayBlank: null
    property var capturedDataPlayBlank: null
    readonly property bool canDataPlayRecord: captureSourceReady && !domeRecordMode && !exampleDiscSeated
        && !specialMediaConflict && !seatedVoiceOGraphBlank && !seatedMiniDiscBlank && !seatedOggBlank
        && !seatedEncodedBlank && !!seatedDataPlayBlank && probedDataPlayBlank===seatedDataPlayBlank
    signal dataPlayRecorded(var blank,var receipt)
    function probeDataPlayEncoder() {
        const exact=seatedDataPlayBlank;
        if (!panelOpen || dataPlayProbe.running || exact?.kind!=="blank-dataplay"
                || exact.id!=="px7-stock:blank-dataplay") return;
        probingDataPlayBlank=exact;
        dataPlayProbe.exec(["/usr/bin/python3","-B",Quickshell.shellPath("scripts/audio/hifi_record_take.py"),
            "--aac-capability","--directory",takesDirectory]);
    }
    onSeatedDataPlayBlankChanged: {
        probedDataPlayBlank=null;
        if (capturedDataPlayBlank && capturedDataPlayBlank!==seatedDataPlayBlank) interruptCapture();
        probeDataPlayEncoder();
    }
    Process {
        id:dataPlayProbe
        stdout: StdioCollector {id:dataPlayProbeReply}
        onExited: code=> {
            const exact=capture.probingDataPlayBlank;
            capture.probingDataPlayBlank=null;
            let event=null;
            try {if(!code)event=JSON.parse(dataPlayProbeReply.text);} catch (_) {}
            if (capture.panelOpen && exact && exact===capture.seatedDataPlayBlank
                    && event?.state==="aac-capability" && event.available===true) capture.probedDataPlayBlank=exact;
            if (exact!==capture.seatedDataPlayBlank) Qt.callLater(capture.probeDataPlayEncoder);
        }
    }
    property var seatedMiniDiscBlank: null
    property var probedMiniDiscBlank: null
    property var probingMiniDiscBlank: null
    property var capturedMiniDiscBlank: null
    readonly property bool miniDiscEncodingAvailable: !!seatedMiniDiscBlank
        && probedMiniDiscBlank === seatedMiniDiscBlank
    readonly property bool canMiniDiscRecord: captureSourceReady && !domeRecordMode && !exampleDiscSeated
        && !specialMediaConflict && !seatedVoiceOGraphBlank && !seatedDataPlayBlank && miniDiscEncodingAvailable
        && validMiniDiscBlank(seatedMiniDiscBlank)
    signal miniDiscRecorded(var blank, var receipt)

    function validMiniDiscBlank(blank) {
        return !!blank && blank.kind === "blank-minidisc"
            && typeof blank.id === "string" && !!blank.id;
    }

    function probeMiniDiscEncoder() {
        if (!panelOpen || miniDiscProbe.running || !validMiniDiscBlank(seatedMiniDiscBlank)) return;
        probingMiniDiscBlank = seatedMiniDiscBlank;
        miniDiscProbe.exec(["/usr/bin/python3", "-B", Quickshell.shellPath("scripts/audio/hifi_record_take.py"),
            "--atrac-capability", "--directory", takesDirectory]);
    }

    onSeatedMiniDiscBlankChanged: {
        probedMiniDiscBlank = null;
        if (capturedMiniDiscBlank && capturedMiniDiscBlank !== seatedMiniDiscBlank) interruptCapture();
        probeMiniDiscEncoder();
    }

    Process {
        id: miniDiscProbe
        stdout: StdioCollector { id: miniDiscProbeReply }
        onExited: code => {
            const exact = capture.probingMiniDiscBlank;
            capture.probingMiniDiscBlank = null;
            let event = null;
            try { if (!code) event = JSON.parse(miniDiscProbeReply.text); } catch (_) {}
            if (capture.panelOpen && exact && exact === capture.seatedMiniDiscBlank
                    && event?.state === "atrac-capability" && event.available === true)
                capture.probedMiniDiscBlank = exact;
            if (exact !== capture.seatedMiniDiscBlank) Qt.callLater(capture.probeMiniDiscEncoder);
        }
    }
    readonly property bool memoActive: captureKind === "memo" && phase !== "idle"
    readonly property bool captureIdle: panelOpen && !busy && !trashBusy && phase === "idle"
    readonly property bool canMemo: captureIdle && microphoneEnabled
    property string replayMeterTake: ""
    property int replayMeterPosition: 0
    // Only the open Disc well requests a trace. The existing meter remains
    // independent; artists don't start or duplicate a capture by opening it.
    property bool domeWaveformEnabled: false
    property string exactDomeReplay: ""
    property int domeEpoch: 0
    property var captureWaveform: []
    property var replayWaveform: []
    readonly property var domeWaveform: !domeWaveformEnabled ? []
        : phase === "recording" ? captureWaveform
        : exactDomeReplay && desiredReplay === exactDomeReplay ? replayWaveform : []
    function syncDomeCapture() {
        // The mic owner interprets any queued stdin during device discovery
        // as a released/cancelled gesture. Send telemetry control only after
        // the existing owner has confirmed that recording actually started.
        if (worker.running && (phase === "recording" || phase === "paused"))
            worker.write(domeWaveformEnabled ? "waveform " + domeEpoch + "\n" : "waveform off\n");
    }
    function readWaveform(event) {
        if (!domeWaveformEnabled || event.waveEpoch !== domeEpoch
                || !Array.isArray(event.waveform) || event.waveform.length < 1 || event.waveform.length > 32)
            return null;
        return event.waveform.every(pair => Array.isArray(pair) && pair.length === 2
            && Number.isInteger(pair[0]) && Number.isInteger(pair[1])
            && pair[0] >= -32768 && pair[1] <= 32767 && pair[0] <= pair[1])
            ? event.waveform : null;
    }
    onDomeWaveformEnabledChanged: {
        domeEpoch = (domeEpoch + 1) % 1000000000;
        captureWaveform = replayWaveform = [];
        lastMeterPosition = -1;
        syncDomeCapture();
    }
    onExactDomeReplayChanged: {
        replayWaveform = [];
        lastMeterPosition = -1;
    }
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
        replayWaveform = [];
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
                const identity = capture.domeWaveformEnabled && capture.exactDomeReplay === capture.activeReplay
                    ? capture.savedTakeIdentities?.[capture.activeReplay] : "";
                playbackMeter.write(identity && /^[0-9]+(?::[0-9]+){4}$/.test(identity)
                    ? "W " + capture.domeEpoch + " " + position + " " + identity + "\n" : position + "\n");
            }
        }
    }
    Timer {
        id: captureMeterExpiry
        interval: 420
        onTriggered: {
            capture.captureLeft = capture.captureRight = 0;
            capture.captureWaveform = [];
        }
    }
    Timer {
        id: replayMeterExpiry
        interval: 420
        onTriggered: {
            capture.replayLeft = capture.replayRight = 0;
            capture.replayWaveform = [];
        }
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
                if (capture.exactDomeReplay === capture.activeReplay
                        && Math.abs(event.position - capture.replayMeterPosition) <= 220)
                    capture.replayWaveform = capture.readWaveform(event) ?? [];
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
        captureWaveform = [];
        captureMeterExpiry.stop();
    }
    property string lastTake:""
    readonly property string takesDirectory: Quickshell.dataDir + "/hi-fi-takes"
    property var savedTakes: []
    property var savedTakeIdentities: ({})
    readonly property alias takeLabels: takeLabelStore
    MediaDeckTakeLabelStore {
        id: takeLabelStore
        active: capture.panelOpen
        takes: capture.savedTakes
        identities: capture.savedTakeIdentities
    }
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
    property bool exampleDiscSeated: false
    readonly property bool captureSourceReady: captureIdle && ((recordSource === "mic" && microphoneEnabled)
        || (recordSource === "px6" && !!patchTicket)
        || (recordSource === "hi-fi" && /^[1-9][0-9]{0,19}$/.test(sourceSerial)))
    readonly property bool canRecord: captureSourceReady && !domeRecordMode && !exampleDiscSeated
        && !seatedVoiceOGraphBlank && !seatedMiniDiscBlank && !seatedEncodedBlank && !seatedDataPlayBlank
    readonly property string statusText: errorText || (busy ? "VERIFYING / SAVING TAKE"
        : domeBlockReason ? domeBlockReason
        : seatedDataPlayBlank ? (canDataPlayRecord ? "DATAPLAY / AAC READY" : "DATAPLAY / AAC NOT READY")
        : seatedEncodedBlank ? (seatedEncodedBlank.label ?? seatedEncodedBlank.codec.toUpperCase()) + (canEncodedRecord ? " READY" : " NOT READY")
        : seatedOggBlank ? (canOggRecord ? "OGG / VORBIS READY" : "OGG / VORBIS NOT READY")
        : domeRecordMode && !voiceOGraphEncodingAvailable ? "VOICE-O-GRAPH / OPUS ENCODER NOT READY"
        : exampleDiscSeated ? "EXAMPLE DISC / NO RECORDING"
        : recordSource === "mic" ? (microphoneEnabled ? "RECORD FROM MICROPHONE" : "PX-7 MICROPHONE DISABLED")
        : recordSource === "px6" ? (patchTicket ? (JSON.parse(patchTicket)[3] === "mono" ? "RECORD PATCH IN / MONO" : "RECORD FROM PATCH IN") : "PATCH IN / NO VERIFIED SOURCE")
        : captureSourceReady ? "RECORD FROM HI-FI STREAM" : "NO VERIFIED HI-FI STREAM")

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
        return canRecord && startCaptureForBlank(null,"");
    }
    function startVoiceOGraphCapture(blank) {
        if (!canVoiceOGraphRecord || blank !== seatedVoiceOGraphBlank) return false;
        return startCaptureForBlank(blank,"opus");
    }
    function startOggCapture(blank) {
        if (!canOggRecord || blank!==seatedOggBlank) return false;
        return startCaptureForBlank(blank,"vorbis");
    }
    function validEncodedMode(blank) {
        return !!blank && (["flac","mp3"].includes(blank.mode) ? blank.codec===blank.mode && blank.format===blank.mode
            : ["data-cdr-wav","mini-cdr-wav"].includes(blank.mode) ? blank.codec==="pcm_s16le" && blank.format==="wav"
            : blank.mode==="aiff" ? blank.codec==="pcm_s16be" && blank.format==="aiff" && blank.extension===".aiff"
            : blank.mode==="alac" ? blank.codec==="alac" && blank.format==="m4a" && blank.extension===".alac.m4a"
            : blank.mode==="wma2" && blank.codec==="wmav2" && blank.format==="asf" && blank.extension===".wma");
    }
    function startEncodedCapture(blank) {
        if (!canEncodedRecord || blank!==seatedEncodedBlank || !validEncodedMode(blank)) return false;
        return startCaptureForBlank(blank,blank.mode);
    }
    function startDataPlayCapture(blank) {
        if (!canDataPlayRecord || blank!==seatedDataPlayBlank) return false;
        return startCaptureForBlank(blank,"aac");
    }
    function startMiniDiscCapture(blank) {
        if (!canMiniDiscRecord || blank !== seatedMiniDiscBlank) return false;
        return startCaptureForBlank(blank,"atrac1");
    }
    function startCaptureForBlank(blank, format) {
        if (!captureSourceReady || specialMediaConflict) return false;
        if (format==="opus") {
            if (!blank || !canVoiceOGraphRecord || blank!==seatedVoiceOGraphBlank
                    || !domeRecordMode || blank.disc!==domeRecordTop) return false;
        } else if (format==="vorbis") {
            if (!blank || !canOggRecord || blank!==seatedOggBlank || blank.disc!==domeRecordTop) return false;
        } else if (["flac","mp3","data-cdr-wav","mini-cdr-wav","aiff","alac","wma2"].includes(format)) {
            if (!blank || !canEncodedRecord || blank!==seatedEncodedBlank || blank.disc!==domeRecordTop
                    || blank.mode!==format || !validEncodedMode(blank)) return false;
        } else if (format==="aac") {
            if (!blank || !canDataPlayRecord || blank!==seatedDataPlayBlank || domeRecordMode) return false;
        } else if (format==="atrac1") {
            if (!blank || !canMiniDiscRecord || blank!==seatedMiniDiscBlank) return false;
        } else if (format!=="" || blank || !canRecord || domeRecordMode
                || seatedVoiceOGraphBlank || seatedMiniDiscBlank || seatedOggBlank || seatedEncodedBlank || seatedDataPlayBlank) return false;
        capturedVoiceOGraphBlank=format==="opus" ? blank : null;
        capturedMiniDiscBlank=format==="atrac1" ? blank : null;
        capturedOggBlank=format==="vorbis" ? blank : null;
        capturedEncodedBlank=["flac","mp3","data-cdr-wav","mini-cdr-wav","aiff","alac","wma2"].includes(format) ? blank : null;
        capturedDataPlayBlank=format==="aac" ? blank : null;
        const mic = recordSource === "mic";
        const patched = recordSource === "px6";
        capturedPatch = patched ? patchTicket : "";
        captureKind = mic ? "record-mic" : patched ? "patch" : "stream";
        capturedSerial = mic ? "" : sourceSerial;
        errorText = "";
        phase = "starting";
        const route = mic ? ["--mic-record"] : patched
            ? ["--record-patch", ...JSON.parse(capturedPatch).slice(1,3),
                "--channel-mode", JSON.parse(capturedPatch)[3] ?? "stereo"]
            : ["--serial", capturedSerial];
        worker.exec(["/usr/bin/python3", "-B", Quickshell.shellPath("scripts/audio/hifi_record_take.py")]
            .concat(route, ["--directory", takesDirectory], format ? ["--format",format] : []));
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
    function stopMicrophoneCapture() {
        if (!microphoneCaptureActive || phase === "stopping" || phase === "cancelling") return false;
        // A deliberate local disable is a genuine Stop, not a cancellation.
        // Typed media still has to pass its exact seated-blank owner checks.
        if (capturedVoiceOGraphBlank) return stopVoiceOGraphCapture(capturedVoiceOGraphBlank);
        if (capturedMiniDiscBlank) return stopMiniDiscCapture(capturedMiniDiscBlank);
        if (capturedOggBlank) return stopOggCapture(capturedOggBlank);
        if (capturedEncodedBlank) return stopEncodedCapture(capturedEncodedBlank);
        if (capturedDataPlayBlank) return stopDataPlayCapture(capturedDataPlayBlank);
        return finalizeCapture();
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
        // Legacy callers (including panel close) may not finalize typed media.
        return typedCaptureActive ? interruptCapture() : finalizeCapture();
    }
    function stopVoiceOGraphCapture(blank) {
        if (!domeRecordMode || !blank || blank.disc!==domeRecordTop) {
            if (blank && blank===capturedVoiceOGraphBlank) interruptCapture();
            return false;
        }
        return stopTypedCapture(blank,capturedVoiceOGraphBlank,seatedVoiceOGraphBlank);
    }
    function stopOggCapture(blank) {
        if (!blank || blank.disc!==domeRecordTop) {
            if (blank && blank===capturedOggBlank) interruptCapture();
            return false;
        }
        return stopTypedCapture(blank,capturedOggBlank,seatedOggBlank);
    }
    function stopEncodedCapture(blank) {
        if (!blank || blank.disc!==domeRecordTop) {
            if (blank && blank===capturedEncodedBlank) interruptCapture();
            return false;
        }
        return stopTypedCapture(blank,capturedEncodedBlank,seatedEncodedBlank);
    }
    function stopDataPlayCapture(blank) {
        if (domeRecordMode || !blank || blank!==seatedDataPlayBlank) {
            if (blank && blank===capturedDataPlayBlank) interruptCapture();
            return false;
        }
        return stopTypedCapture(blank,capturedDataPlayBlank,seatedDataPlayBlank);
    }
    function stopMiniDiscCapture(blank) {
        return stopTypedCapture(blank,capturedMiniDiscBlank,seatedMiniDiscBlank);
    }
    function stopTypedCapture(blank,captured,seated) {
        if (!panelOpen || specialMediaConflict || !blank || blank!==captured || blank!==seated)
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
        if (!typedCaptureActive) return finalizeCapture();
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
        if (panelOpen) { refreshTakes(); probeVoiceOGraphEncoder(); probeMiniDiscEncoder(); probeOggEncoder(); probeEncodedEncoder(); probeDataPlayEncoder(); }
        else { probedVoiceOGraphBlank = probedMiniDiscBlank = probedOggBlank = probedEncodedBlank = probedDataPlayBlank = null; interruptCapture(); }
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
                    capture.captureWaveform = capture.readWaveform(event) ?? [];
                    captureMeterExpiry.restart();
                }
                if ((event.state === "recording" || event.state === "paused") && capture.phase !== "stopping" && capture.phase !== "cancelling") {
                    capture.verifiedMicSerial = (capture.captureKind === "memo" || capture.captureKind === "record-mic")
                        && typeof event.micSerial === "string" && /^[1-9][0-9]{0,19}$/.test(event.micSerial)
                        ? event.micSerial : "";
                    capture.phase = event.state;
                    if (event.state === "recording" && capture.domeWaveformEnabled)
                        capture.syncDomeCapture();
                }
                if (event.state === "saved" && typeof event.take === "string" && event.take.startsWith("file:///")) {
                    if (capture.capturedVoiceOGraphBlank) {
                        if (capture.phase === "stopping" && capture.panelOpen && !capture.specialMediaConflict
                                && capture.capturedVoiceOGraphBlank === capture.seatedVoiceOGraphBlank
                                && capture.domeRecordMode && capture.capturedVoiceOGraphBlank.disc === capture.domeRecordTop
                                && event.format === "ogg" && event.codec === "opus" && event.take.endsWith(".opus")
                                && typeof event.path === "string" && event.path.startsWith(capture.takesDirectory + "/")
                                && typeof event.identity === "string" && /^(?:[0-9]+:){4}[0-9]+$/.test(event.identity)
                                && Number.isFinite(event.seconds) && event.seconds >= 0)
                            capture.voiceOGraphRecorded(capture.capturedVoiceOGraphBlank,
                                Object.freeze({kind:"voice-o-graph-opus", codec:"opus", format:"ogg",
                                    path:event.path, uri:event.take, identity:event.identity, seconds:event.seconds}));
                    } else if (capture.capturedOggBlank) {
                        if (capture.phase === "stopping" && capture.panelOpen && !capture.specialMediaConflict
                                && capture.capturedOggBlank===capture.seatedOggBlank && capture.capturedOggBlank.disc===capture.domeRecordTop
                                && event.format==="ogg" && event.codec==="vorbis" && event.take.endsWith(".ogg")
                                && typeof event.path==="string" && event.path.startsWith(capture.takesDirectory+"/")
                                && typeof event.identity==="string" && /^(?:[0-9]+:){4}[0-9]+$/.test(event.identity)
                                && Number.isFinite(event.seconds) && event.seconds>0)
                            capture.oggRecorded(capture.capturedOggBlank,Object.freeze({kind:"px7-ogg-vorbis",
                                codec:"vorbis",format:"ogg",path:event.path,uri:event.take,identity:event.identity,seconds:event.seconds}));
                    } else if (capture.capturedEncodedBlank) {
                        const exact=capture.capturedEncodedBlank;
                        if (capture.phase === "stopping" && capture.panelOpen && !capture.specialMediaConflict
                                && exact===capture.seatedEncodedBlank && exact.disc===capture.domeRecordTop
                                && capture.validEncodedMode(exact) && event.codec===exact.codec && event.format===exact.format
                                && event.take.endsWith(exact.extension)
                                && typeof event.path === "string" && event.path.startsWith(capture.takesDirectory+"/")
                                && typeof event.identity === "string" && /^(?:[0-9]+:){4}[0-9]+$/.test(event.identity)
                                && Number.isFinite(event.seconds) && event.seconds>0)
                            capture.encodedRecorded(exact,Object.freeze({kind:exact.receiptKind,
                                codec:exact.codec,format:exact.format,path:event.path,uri:event.take,identity:event.identity,seconds:event.seconds}));
                    } else if (capture.capturedDataPlayBlank) {
                        const exact=capture.capturedDataPlayBlank;
                        if (capture.phase === "stopping" && capture.panelOpen && !capture.specialMediaConflict
                                && !capture.domeRecordMode && exact===capture.seatedDataPlayBlank
                                && event.format==="m4a" && event.codec==="aac" && event.take.endsWith(".m4a")
                                && typeof event.path === "string" && event.path.startsWith(capture.takesDirectory+"/")
                                && typeof event.identity === "string" && /^(?:[0-9]+:){4}[0-9]+$/.test(event.identity)
                                && Number.isFinite(event.seconds) && event.seconds>0)
                            capture.dataPlayRecorded(exact,Object.freeze({kind:"dataplay-aac",codec:"aac",format:"m4a",
                                path:event.path,uri:event.take,identity:event.identity,seconds:event.seconds}));
                    } else if (capture.capturedMiniDiscBlank) {
                        if (capture.phase === "stopping" && capture.panelOpen && !capture.specialMediaConflict
                                && capture.capturedMiniDiscBlank === capture.seatedMiniDiscBlank
                                && event.format === "aea" && event.codec === "atrac1" && event.take.endsWith(".aea")
                                && typeof event.path === "string" && event.path.startsWith(capture.takesDirectory + "/")
                                && typeof event.identity === "string" && /^(?:[0-9]+:){4}[0-9]+$/.test(event.identity)
                                && Number.isFinite(event.seconds) && event.seconds >= 0)
                            capture.miniDiscRecorded(capture.capturedMiniDiscBlank,
                                Object.freeze({kind:"minidisc-atrac1", codec:"atrac1", format:"aea",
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
            capture.capturedMiniDiscBlank = null;
            capture.capturedOggBlank = null;
            capture.capturedEncodedBlank = null;
            capture.capturedDataPlayBlank = null;
        }
    }
}
