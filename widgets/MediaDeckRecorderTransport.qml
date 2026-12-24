import QtQuick
import QtMultimedia
import Quickshell
import Quickshell.Io
import "../components"
import "../components/Px7DiscStack.js" as Px7DiscStack
import "../components/Px7EncodedDisc.js" as Px7EncodedDisc

Item {
    id: recorder
    property bool panelOpen: false
    property bool faceOpen: panelOpen
    onFaceOpenChanged: if (!faceOpen) {
        trashReceiptFlash = false;
        trashFlashReset.stop();
        pendingBrowserTrash = "";
        pendingPlayTake = "";
        endScrub(false, false);
        if (typedDiscMode) releaseVoicePlayback();
        else if (playing) player.pause();
    }
    // A narrow interface to this take player's AudioOutput, not a system sink.
    property int mixerGainPercent: 100
    property bool mixerMuted: false
    readonly property var mixerTicket: panelOpen ? recorder : null
    signal mixerGainRequested(int percent)
    signal mixerMuteRequested(bool muted)
    function requestMixerGain(percent, ticket) {
        if (!mixerTicket || ticket !== mixerTicket || !Number.isInteger(percent)
                || percent < 0 || percent > 100) return false;
        mixerGainRequested(percent);
        return true;
    }
    function requestMixerMute(ticket, previousMuted) {
        if (!mixerTicket || ticket !== mixerTicket || previousMuted !== mixerMuted) return false;
        mixerMuteRequested(!previousMuted);
        return true;
    }
    property string requestedOutputId: ""
    property bool socketOutputRequired: false
    property string socketOutputId: ""
    property bool socketPatchAttached: false
    readonly property var playbackOutputs: recorderMediaDevices.audioOutputs
    readonly property var resolvedOutput: socketOutputRequired
        ? (socketOutputId ? findPlaybackOutput(socketOutputId) : null)
        : requestedOutputId ? findPlaybackOutput(requestedOutputId) : recorderMediaDevices.defaultAudioOutput
    readonly property bool outputRouteReady: !!String(resolvedOutput?.id || "")
    readonly property string appliedOutputId: String(takeAudio.device.id || "")
    readonly property var playbackOutputChoices: {
        const rows = [{ deviceId: "", label: "SYSTEM DEFAULT" }];
        if (socketPatchAttached) rows.unshift({ deviceId: ":receiver-unplug", label: "UNPLUG PATCH / PAUSE" });
        for (const output of playbackOutputs) {
            const id = String(output.id || "");
            if (id && !internalPatchOutput(id))
                rows.push({ deviceId: id, label: String(output.description || id) });
        }
        return rows;
    }
    function findPlaybackOutput(id) {
        for (const output of playbackOutputs)
            if (String(output.id || "") === id) return output;
        return null;
    }
    function internalPatchOutput(id) {
        return id.startsWith("post_apollo_receiver_in_") || id === "post-apollo-px6-rec"
            || id === "pa-patch-fixture-px6-rec";
    }
    function canSelectPlaybackOutput(id) {
        return panelOpen && typeof id === "string" && !internalPatchOutput(id)
            && (id === "" || !!findPlaybackOutput(id));
    }
    function prepareSocketPatch() {
        if (!panelOpen || recording || captureBusy || scrubbing) return false;
        pendingPlayTake = "";
        if (playing) player.pause();
        return true;
    }
    onOutputRouteReadyChanged: if (!outputRouteReady) {
        if (typedDiscMode) releaseVoicePlayback();
        else if (playing) player.pause();
    }

    MediaDevices { id: recorderMediaDevices }
    AudioOutput {
        id: takeAudio
        objectName: "mediaDeckPx7TakeAudioOutput"
        muted: !recorder.outputRouteReady || recorder.mixerMuted
        volume: Math.max(0, Math.min(100, recorder.mixerGainPercent)) / 100
    }
    Binding {
        target: takeAudio
        property: "device"
        value: recorder.resolvedOutput
        when: recorder.outputRouteReady
        restoreMode: Binding.RestoreNone
    }
    property bool takeBrowserOpen: false
    property string browserSelection: ""
    property string pendingBrowserTrash: ""
    readonly property bool trashBusy: recordPort?.trashBusy === true
    readonly property bool canTrashBrowserSelection: takeBrowserOpen && panelOpen && faceOpen
        && !typedDiscMode && !specialMediaConflict && !recording && !captureBusy && !playing && !replayPaused && !scrubbing
        && !pendingPlayTake && !!browserSelection && browserSelection === String(take)
        && recordPort?.canTrashTake(browserSelection) === true
    readonly property string trashSelectionIdentity: canTrashBrowserSelection ? String(recordPort?.savedTakeIdentities?.[browserSelection] || "") : ""
    property bool trashReceiptFlash: false
    Timer { id: trashFlashReset; interval: 650; onTriggered: recorder.trashReceiptFlash = false }
    onTakeBrowserOpenChanged: {
        browserSelection = "";
        pendingBrowserTrash = "";
        trashReceiptFlash = false;
        trashFlashReset.stop();
    }
    onTrashBusyChanged: if (!trashBusy) pendingBrowserTrash = ""
    onRecordPortChanged: {
        browserSelection = "";
        pendingBrowserTrash = "";
    }
    Connections {
        target: recorder.recordPort
        ignoreUnknownSignals: true
        function onTakeTrashed(uri, neighbor) {
            if (!recorder.takeBrowserOpen || !recorder.panelOpen
                    || uri !== recorder.pendingBrowserTrash || uri !== recorder.browserSelection)
                return;
            recorder.pendingBrowserTrash = "";
            if (recorder.faceOpen) {
                recorder.trashReceiptFlash = true;
                trashFlashReset.restart();
            }
            const next = recorder.savedTakes.includes(neighbor) ? neighbor : "";
            recorder.selectedTake = next;
            recorder.browserSelection = next;
        }
    }
    property var material: null
    property color capColor: Colors.black
    property real panelFaceHeight: height
    property var pianoOwner: null
    readonly property int pianoPlaybackState: player.playbackState
    readonly property int keyRowEnd: 3 * (Math.floor(width / 4) + 2)
    property var recordPort: null
    property var physicalTop: null
    // Physical custody takes priority even for a blank or stale WAV.
    // Do not substitute a browsed/default take when one disc covers another.
    readonly property string physicalWav: Px7DiscStack.wavForTop(physicalTop,savedTakes,recordPort?.savedTakeIdentities)
    onPhysicalTopChanged: {
        pendingPlayTake = "";
        pendingBrowserTrash = "";
        browserSelection = "";
    }
    property bool voiceDiscMode: false
    property bool oggDiscMode: false
    property bool encodedDiscMode: false
    property var encodedRecordClaim: null
    property var encodedPlaybackReceipt: null
    readonly property bool typedDiscMode: voiceDiscMode || oggDiscMode || encodedDiscMode
    property var oggRecordClaim: null
    property var oggPlaybackReceipt: null
    readonly property var typedRecordClaim: encodedDiscMode ? encodedRecordClaim : oggDiscMode ? oggRecordClaim : voiceRecordClaim
    readonly property var typedPlaybackReceipt: encodedDiscMode ? encodedPlaybackReceipt : oggDiscMode ? oggPlaybackReceipt : voicePlaybackReceipt
    readonly property string typedDiscLabel: encodedDiscMode ? (Px7EncodedDisc.profileForKind(physicalTop?.kind)?.label ?? "DISC")
        : oggDiscMode ? "OGG / VORBIS" : "VOICE-O-GRAPH / OPUS"
    readonly property bool typedCanRecord: encodedDiscMode ? recordPort?.canEncodedRecord===true
        : oggDiscMode ? recordPort?.canOggRecord===true : recordPort?.canVoiceOGraphRecord===true
    property bool specialMediaConflict: false
    property var voiceRecordClaim: null
    property var voicePlaybackReceipt: null
    property var voiceLeaseOwner: null
    property string voiceLeaseUri: ""
    property string voiceStatus: ""
    readonly property bool voicePlayPending: voicePlayLease.running && !voiceLeaseUri
    readonly property bool voiceLeaseUsable: !!voiceLeaseUri && voiceLeaseOwner===typedPlaybackReceipt
    onTypedPlaybackReceiptChanged: releaseVoicePlayback()
    function releaseVoicePlayback() {
        if (!voiceLeaseOwner && !voicePlayLease.running && !voiceLeaseUri) return;
        player.stop();
        voiceLeaseOwner=null;
        voiceLeaseUri="";
        if (voicePlayLease.running) voicePlayLease.running=false;
    }
    function beginVoicePlayback() {
        const exact=typedPlaybackReceipt;
        if (!exact || !panelOpen || !faceOpen || !outputRouteReady || !recordPort?.takesDirectory)
            return false;
        if (voiceLeaseUsable && voicePlayLease.running) { player.play(); return true; }
        if (voicePlayLease.running) return false;
        voiceStatus="";
        voiceLeaseOwner=exact;
        voicePlayLease.exec(["/usr/bin/python3","-B", Quickshell.shellPath("scripts/audio/hifi_voice_replay_lease.py"),
            recordPort.takesDirectory,exact.path,exact.fileIdentity].concat(encodedDiscMode ? [exact.mode ?? exact.codec] : oggDiscMode ? ["vorbis"] : []));
        return true;
    }
    Process {
        id: voicePlayLease
        stdinEnabled: true
        stdout: SplitParser {
            onRead: line => {
                let proof=null;
                try { if (line.length < 4096) proof=JSON.parse(line); } catch (_) {}
                const exact=recorder.voiceLeaseOwner;
                if (!exact || exact!==recorder.typedPlaybackReceipt || !recorder.outputRouteReady
                        || !recorder.panelOpen || !recorder.faceOpen || proof?.kind!==exact.kind
                        || proof.codec!==exact.codec || proof.format!==exact.format || proof.identity!==exact.fileIdentity
                        || !/^file:\/\/\/proc\/[0-9]+\/fd\/[0-9]+$/.test(proof.leaseUri)) {
                    recorder.voiceStatus=recorder.typedDiscLabel+" RECORDING UNAVAILABLE";
                    recorder.releaseVoicePlayback();
                    return;
                }
                recorder.voiceLeaseUri=proof.leaseUri;
                Qt.callLater(function() {
                    if (recorder.voiceLeaseUsable && recorder.outputRouteReady && voicePlayLease.running)
                        player.play();
                });
            }
        }
        onExited: (code,status) => {
            if (recorder.voiceLeaseOwner) recorder.voiceStatus=recorder.typedDiscLabel+" RECORDING UNAVAILABLE";
            recorder.releaseVoicePlayback();
        }
    }

    readonly property var capturedVoiceClaim: recordPort?.capturedVoiceOGraphBlank ?? null
    readonly property var capturedOggClaim: recordPort?.capturedOggBlank ?? null
    readonly property var capturedEncodedClaim: recordPort?.capturedEncodedBlank ?? null
    readonly property var capturedTypedClaim: encodedDiscMode ? capturedEncodedClaim : oggDiscMode ? capturedOggClaim : capturedVoiceClaim

    readonly property bool recording: recordPort?.recording === true
    readonly property bool capturePaused: recordPort?.paused === true
    readonly property bool captureBusy: recordPort?.busy === true
    readonly property bool transportKeyPressed: (pianoOwner || localPianoLoader.item)?.transportKeyPressed === true
    readonly property bool playing: player.playbackState === MediaPlayer.PlayingState
    readonly property string playbackTake: typedDiscMode
        ? (voiceLeaseUsable ? typedPlaybackReceipt.ref : "") : String(player.source || "")
    // Pin the saved receipt when the owning player opens its file. Don't
    // switch the visible PCM proof to a newer replacement at the same URI.
    property string openedWaveIdentity: ""
    readonly property string exactWavePlayback: !typedDiscMode && playing && !scrubbing
        && openedWaveIdentity && playbackTake === String(take)
        && recordPort?.savedTakeIdentities?.[playbackTake] === openedWaveIdentity ? playbackTake : ""
    readonly property real takePlaybackRate: player.mediaStatus === MediaPlayer.StalledMedia
        || player.mediaStatus === MediaPlayer.LoadingMedia ? 0 : player.playbackRate
    readonly property bool replayPaused: player.playbackState === MediaPlayer.PausedState
    readonly property var savedTakes: recordPort?.savedTakes || []
    property string selectedTake: ""
    property string pendingPlayTake: ""
    readonly property string lastSaved: String(recordPort?.lastTake || "")
    readonly property string defaultTake: lastSaved
            && (savedTakes.length === 0 || !savedTakes.includes(lastSaved))
        ? lastSaved : (savedTakes[savedTakes.length - 1] || "")
    property string take: typedDiscMode ? "" : physicalTop ? physicalWav
        : selectedTake && savedTakes.includes(selectedTake) ? selectedTake : defaultTake
    readonly property bool hasTake: String(take).startsWith("file:///")
    readonly property int takeIndex: savedTakes.indexOf(String(take))
    readonly property string takeNumber: takeIndex >= 0 && savedTakes.length > 1
        ? "TAKE " + (takeIndex + 1) + "/" + savedTakes.length : "TAKE"
    readonly property bool canScrub: panelOpen && hasTake && player.seekable && player.duration > 0
        && !recording && !captureBusy && !pendingPlayTake
    readonly property int takePosition: player.position
    readonly property bool scrubbing: scrubSource !== ""
    property string scrubSource: ""
    property real scrubTime: 0
    property real scrubOrigin: 0
    property bool scrubResume: false
    property bool scrubDirty: false
    readonly property string headline: scrubbing ? clockText(scrubTime)
        : typedDiscMode && capturedTypedClaim ? "RECORDING " + (encodedDiscMode ? typedDiscLabel : oggDiscMode ? "VORBIS" : "OPUS")
        : typedDiscMode && typedRecordClaim ? (typedCanRecord ? typedDiscLabel+" READY" : recordPort?.statusText)
        : typedDiscMode ? (voiceStatus || (playing ? "PLAYING " + typedDiscLabel
            : replayPaused ? typedDiscLabel+" PAUSED" : typedPlaybackReceipt && !outputRouteReady ? typedDiscLabel+" / OUTPUT UNAVAILABLE"
            : typedPlaybackReceipt ? typedDiscLabel+" READY"
            : typedDiscLabel+" SEATED"))
        : recordPort?.memoActive ? (recording ? "MIC MEMO" : "MIC / WAIT")
        : recording ? (capturePaused ? "TAKE PAUSED"
            : recordPort?.captureKind === "record-mic" ? "RECORDING MIC"
            : recordPort?.captureKind === "patch" ? "RECORDING PATCH IN" : "RECORDING HI-FI")
        : hasTake && !outputRouteReady ? "OUTPUT UNAVAILABLE"
        : playing ? "PLAYING " + takeNumber
        : replayPaused ? takeNumber + " PAUSED"
        : recordPort?.domeBlockReason || (recordPort?.recordSource === "px6" ? recordPort.statusText
        : hasTake ? takeNumber + " READY"
        : (recordPort?.statusText || "RECORDER / NO SOURCE"))

    onLastSavedChanged: {
        selectedTake = "";
        pendingPlayTake = "";
    }

    function clockText(milliseconds) {
        const total = Math.max(0, Math.floor(milliseconds / 1000));
        const seconds = total % 60;
        return Math.floor(total / 60) + ":" + (seconds < 10 ? "0" : "") + seconds;
    }

    function beginScrub() {
        if (!canScrub || scrubbing) return false;
        scrubOrigin = player.position;
        scrubTime = scrubOrigin;
        scrubResume = playing;
        scrubDirty = false;
        scrubSource = String(take);
        if (playing) player.pause();
        return true;
    }
    function updateScrub(radians, radius, elapsed) {
        if (!scrubbing || !canScrub || scrubSource !== String(take)
                || !Number.isFinite(radians) || !Number.isFinite(radius)
                || !Number.isFinite(elapsed)) return false;
        const distance = Math.max(0, Math.min(1, radius));
        const angularSpeed = Math.abs(radians) / (Math.max(12, elapsed) / 1000);
        const boost = 1 + 0.75 * Math.max(0, Math.min(1, (angularSpeed - 0.9) / 5));
        const millisecondsPerTurn = (6500 + 51000 * Math.pow(distance, 1.25)) * boost;
        scrubTime = Math.max(0, Math.min(player.duration,
            scrubTime + Math.max(-Math.PI / 2, Math.min(Math.PI / 2, radians))
            / (2 * Math.PI) * millisecondsPerTurn));
        scrubDirty = true;
        if (!scrubTick.running) scrubTick.start();
        return true;
    }
    function glideScrub(time) {
        if (!scrubbing || !canScrub || scrubSource !== String(take) || !Number.isFinite(time))
            return false;
        scrubTime = Math.max(0, Math.min(player.duration, time));
        scrubDirty = true;
        if (!scrubTick.running) scrubTick.start();
        return true;
    }
    function endScrub(commit, restorePlayback) {
        if (!scrubbing) return false;
        const apply = canScrub && scrubSource === String(take);
        const resume = apply && restorePlayback && scrubResume;
        const time = commit ? scrubTime : scrubOrigin;
        scrubSource = "";
        scrubDirty = false;
        scrubTick.stop();
        if (apply) {
            player.position = Math.round(time);
            if (resume && outputRouteReady) player.play();
        }
        return apply;
    }
    onCanScrubChanged: if (!canScrub && scrubbing) endScrub(false, false)
    onTakeChanged: if (scrubbing && scrubSource !== String(take)) endScrub(false, false)

    Timer {
        id: scrubTick
        interval: 42
        repeat: false
        onTriggered: if (recorder.scrubDirty && recorder.scrubbing && recorder.canScrub
                        && recorder.scrubSource === String(recorder.take)) {
            recorder.scrubDirty = false;
            player.position = Math.round(recorder.scrubTime);
        }
    }

    function beginMemo() {
        if (!panelOpen || scrubbing || recordPort?.canMemo !== true) return false;
        pendingPlayTake = "";
        player.stop();
        return recordPort.startMemo();
    }
    function endMemo() { return recordPort?.stopMemo() === true; }

    readonly property bool canSeekKey: canScrub && !scrubbing
    function chooseTakeFromBrowser(uri) {
        if (physicalTop || !panelOpen || recording || captureBusy || trashBusy || scrubbing || !savedTakes.includes(uri))
            return false;
        if (String(take) !== uri) {
            pendingPlayTake = "";
            player.stop();
            selectedTake = uri;
        }
        browserSelection = uri;
        return true;
    }

    function takeCaption(uri) {
        const custom = recordPort?.takeLabels?.label(uri,recordPort?.savedTakeIdentities?.[uri]);
        if (custom) return custom;
        let basename;
        try { basename = decodeURIComponent(uri.slice(uri.lastIndexOf("/") + 1)); }
        catch (_) { return "Saved take"; }
        const hit = /^(?:PX-7 Memo|Hi-Fi Take) (\d{4})-(\d{2})-(\d{2}) (\d{2})(\d{2})\d{2} /.exec(basename);
        return hit ? (basename.startsWith("PX-7 Memo") ? "MIC" : "HI-FI")
            + "  " + hit[2] + "/" + hit[3] + " " + hit[4] + ":" + hit[5] : "Saved take";
    }

    function seekByKey(delta, expectedTake) {
        if (!canSeekKey || String(take) !== expectedTake) return false;
        player.position = Math.round(Math.max(0, Math.min(player.duration, player.position + delta)));
        return true;
    }

    function seekMountedTakeByWheel(receipt, delta) {
        if (!faceOpen || !receipt || receipt !== physicalTop || receipt.kind !== "take"
                || (!playing && !replayPaused) || !Number.isFinite(delta) || !delta
                || !openedWaveIdentity || openedWaveIdentity !== receipt.identity
                || playbackTake !== receipt.ref || physicalWav !== receipt.ref) return false;
        // Reuse the current source's seek-only path; never issue Play.
        return seekByKey(delta,receipt.ref);
    }

    function skipTarget(delta) {
        const next = takeIndex + delta;
        return !physicalTop && panelOpen && !recording && !captureBusy && !trashBusy && !scrubbing && takeIndex >= 0
            && next >= 0 && next < savedTakes.length ? savedTakes[next] : "";
    }

    function skipTake(delta, expected) {
        const target = skipTarget(delta);
        if (!target || target !== expected) return false;
        const keepPlaying = playing || pendingPlayTake !== "";
        pendingPlayTake = keepPlaying ? target : "";
        player.stop();
        selectedTake = target;
        if (keepPlaying) Qt.callLater(function() {
            if (recorder.panelOpen && !recorder.recording && !recorder.captureBusy
                    && recorder.pendingPlayTake === target && String(recorder.take) === target) {
                recorder.pendingPlayTake = "";
                if (recorder.outputRouteReady) player.play();
            }
        });
        return true;
    }

    // This is not MPD or Empress. Only this player's own saved take is
    // eligible, and its playback state never commands the deck player.
    MediaPlayer {
        id: player
        objectName: "mediaDeckRecorderTakePlayer"
        source: recorder.typedDiscMode
            ? (recorder.voiceLeaseUsable ? recorder.voiceLeaseUri : "")
            : recorder.hasTake ? recorder.take : ""
        onSourceChanged: recorder.openedWaveIdentity = !recorder.typedDiscMode
            ? (recorder.recordPort?.savedTakeIdentities?.[String(source)] ?? "") : ""
        audioOutput: recorder.outputRouteReady ? takeAudio : null
        onMediaStatusChanged: if (recorder.voiceLeaseUsable && mediaStatus===MediaPlayer.EndOfMedia)
            recorder.releaseVoicePlayback()
        onErrorOccurred: if (recorder.voiceLeaseUsable) {
            recorder.voiceStatus=recorder.typedDiscLabel+" RECORDING UNAVAILABLE";
            recorder.releaseVoicePlayback();
        }
    }

    onPanelOpenChanged: if (!panelOpen) {
        trashReceiptFlash = false;
        trashFlashReset.stop();
        pendingBrowserTrash = "";
        pendingPlayTake = "";
        if (playing || replayPaused) player.stop();
        if (capturedVoiceClaim || capturedOggClaim || capturedEncodedClaim) recordPort?.interruptCapture();
        else if (recording || captureBusy) recordPort?.stopCapture();
    }

    function canAct(action) {
        if (!panelOpen || !faceOpen || trashBusy || specialMediaConflict) return false;
        if (scrubbing) return action === "stop";
        if (typedDiscMode) {
            if (action==="record") return !!typedRecordClaim && !recording && !captureBusy
                && typedCanRecord;
            if (action==="play") return !!typedPlaybackReceipt && outputRouteReady && !voicePlayPending
                && !playing && !captureBusy;
            if (action==="pause") return playing;
            return action==="stop" && ((!!capturedTypedClaim && (recording || captureBusy))
                || playing || replayPaused || voicePlayPending);
        }
        switch (action) {
        case "record": return !recording && !captureBusy && recordPort?.canRecord === true;
        case "play": return recording ? capturePaused : !captureBusy && outputRouteReady && hasTake && !playing;
        case "pause": return recording ? !capturePaused && recordPort?.canPause === true : playing;
        case "stop": return recording || captureBusy || playing || replayPaused || pendingPlayTake !== "";
        default: return false;
        }
    }

    function issueBrowserTrash(uri, identity) {
        // Exact saved take, exact identity, same owner; only the modifier
        // command may enter this path. Ordinary STOP never invokes Trash.
        if (!canTrashBrowserSelection || uri !== browserSelection || !identity || identity !== trashSelectionIdentity)
            return false;
        pendingBrowserTrash = uri;
        if (recordPort.trashTake(uri)) return true;
        pendingBrowserTrash = "";
        return false;
    }

    function issue(action) {
        if (!canAct(action)) return false;
        if (typedDiscMode) {
            if (action==="record") {
                pendingPlayTake="";
                pendingBrowserTrash="";
                browserSelection="";
                player.stop();
                return encodedDiscMode ? recordPort.startEncodedCapture(encodedRecordClaim)
                    : oggDiscMode ? recordPort.startOggCapture(oggRecordClaim) : recordPort.startVoiceOGraphCapture(voiceRecordClaim);
            }
            if (action==="play") return beginVoicePlayback();
            if (action==="pause") { player.pause(); return true; }
            if (action!=="stop") return false;
            if (capturedTypedClaim) return encodedDiscMode
                ? capturedEncodedClaim===encodedRecordClaim && recordPort.stopEncodedCapture(capturedEncodedClaim) : oggDiscMode
                ? capturedOggClaim===oggRecordClaim && recordPort.stopOggCapture(capturedOggClaim)
                : capturedVoiceClaim===voiceRecordClaim && recordPort.stopVoiceOGraphCapture(capturedVoiceClaim);
            releaseVoicePlayback();
            return true;
        }
        switch (action) {
        case "record":
            pendingPlayTake = "";
            player.stop();
            return recordPort.startCapture();
        case "play":
            if (recording) return recordPort.resumeCapture();
            player.play(); return true;
        case "pause":
            if (recording) return recordPort.pauseCapture();
            player.pause(); return true;
        case "stop":
             endScrub(false, false);
            pendingPlayTake = "";
            if (recording || captureBusy) return recordPort.stopCapture();
            player.stop(); return true;
        default: return false;
        }
    }

    Loader {
        id: localPianoLoader
        anchors.fill: parent
        active: !recorder.pianoOwner
        sourceComponent: MediaDeckRecorderPianoRow {
            transport: recorder
            capColor: recorder.capColor
            panelFaceHeight: recorder.panelFaceHeight
        }
    }
}
