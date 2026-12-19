import QtQuick
import QtMultimedia
import "../components"

Item {
    id: recorder
    property bool panelOpen: false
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
    readonly property var playbackOutputs: recorderMediaDevices.audioOutputs
    readonly property var resolvedOutput: requestedOutputId
        ? findPlaybackOutput(requestedOutputId) : recorderMediaDevices.defaultAudioOutput
    readonly property bool outputRouteReady: !!String(resolvedOutput?.id || "")
    readonly property string appliedOutputId: String(takeAudio.device.id || "")
    readonly property var playbackOutputChoices: {
        const rows = [{ deviceId: "", label: "SYSTEM DEFAULT" }];
        for (const output of playbackOutputs) {
            const id = String(output.id || "");
            if (id) rows.push({ deviceId: id, label: String(output.description || id) });
        }
        return rows;
    }
    function findPlaybackOutput(id) {
        for (const output of playbackOutputs)
            if (String(output.id || "") === id) return output;
        return null;
    }
    function canSelectPlaybackOutput(id) {
        return panelOpen && typeof id === "string" && (id === "" || !!findPlaybackOutput(id));
    }
    onOutputRouteReadyChanged: if (!outputRouteReady && playing) player.pause()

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
    readonly property bool canTrashBrowserSelection: takeBrowserOpen && panelOpen
        && !recording && !captureBusy && !playing && !replayPaused && !scrubbing
        && !pendingPlayTake && !!browserSelection && browserSelection === String(take)
        && recordPort?.canTrashTake(browserSelection) === true
    onTakeBrowserOpenChanged: {
        browserSelection = "";
        pendingBrowserTrash = "";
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
            const next = recorder.savedTakes.includes(neighbor) ? neighbor : "";
            recorder.selectedTake = next;
            recorder.browserSelection = next;
        }
    }
    property var material: null
    property color capColor: Colors.black
    property real panelFaceHeight: height
    readonly property int keyRowEnd: 3 * controls.slotWidth
    property var recordPort: null
    readonly property bool recording: recordPort?.recording === true
    readonly property bool capturePaused: recordPort?.paused === true
    readonly property bool captureBusy: recordPort?.busy === true
    readonly property bool transportKeyPressed: {
        for (let i = 0; i < transportKeys.count; ++i)
            if (transportKeys.itemAt(i)?.pressed) return true;
        return false;
    }
    readonly property bool playing: player.playbackState === MediaPlayer.PlayingState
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
    property string take: selectedTake && savedTakes.includes(selectedTake) ? selectedTake : defaultTake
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
        : recordPort?.memoActive ? (recording ? "MIC MEMO" : "MIC / WAIT")
        : recording ? (capturePaused ? "TAKE PAUSED"
            : recordPort?.captureKind === "record-mic" ? "RECORDING MIC" : "RECORDING HI-FI")
        : hasTake && !outputRouteReady ? "OUTPUT UNAVAILABLE"
        : playing ? "PLAYING " + takeNumber
        : replayPaused ? takeNumber + " PAUSED"
        : recordPort?.recordSource === "px6" ? "PX-6 NO AUDIO"
        : hasTake ? takeNumber + " READY"
        : (recordPort?.statusText || "RECORDER / NO SOURCE")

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
        if (!panelOpen || recording || captureBusy || trashBusy || scrubbing || !savedTakes.includes(uri))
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

    function skipTarget(delta) {
        const next = takeIndex + delta;
        return panelOpen && !recording && !captureBusy && !trashBusy && !scrubbing && takeIndex >= 0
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
        source: recorder.hasTake ? recorder.take : ""
        audioOutput: recorder.outputRouteReady ? takeAudio : null
    }

    onPanelOpenChanged: if (!panelOpen) {
        pendingBrowserTrash = "";
        pendingPlayTake = "";
        if (playing || replayPaused) player.stop();
        if (recording || captureBusy) recordPort?.stopCapture();
    }

    function canAct(action) {
        if (!panelOpen || trashBusy) return false;
        if (scrubbing) return action === "stop";
        switch (action) {
        case "record": return !recording && !captureBusy && recordPort?.canRecord === true;
        case "play": return recording ? capturePaused : !captureBusy && outputRouteReady && hasTake && !playing;
        case "pause": return recording ? !capturePaused && recordPort?.canPause === true : playing;
        case "stop": return recording || captureBusy || playing || replayPaused || pendingPlayTake !== ""
            || canTrashBrowserSelection;
        default: return false;
        }
    }

    function issue(action) {
        if (!canAct(action)) return false;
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
            if (canTrashBrowserSelection) {
                const uri = browserSelection;
                pendingBrowserTrash = uri;
                if (recordPort.trashTake(uri)) return true;
                pendingBrowserTrash = "";
                return false;
            }
            endScrub(false, false);
            pendingPlayTake = "";
            if (recording || captureBusy) return recordPort.stopCapture();
            player.stop(); return true;
        default: return false;
        }
    }

    Row {
        id: controls
        objectName: "mediaDeckRecorderPianoRow"
        anchors.fill: parent
        spacing: 0
        readonly property int slotWidth: Math.floor(width / 4) + 2
        Repeater {
            id: transportKeys
            model: ["record", "play", "stop"]
            DeckButton {
                id: key
                required property string modelData
                readonly property string action: modelData === "play"
                    && (recorder.playing || (recorder.recording && !recorder.capturePaused))
                    ? "pause" : modelData
                objectName: "mediaDeckRecorderTransport_" + modelData
                width: controls.slotWidth
                height: controls.height
                accessibleLabel: modelData === "record" ? (recorder.recordPort?.recordSource === "mic"
                    ? "Record a microphone take" : "Record Hi-Fi playback")
                    : action === "pause" ? "Pause recorder"
                    : modelData === "play" ? "Play or resume recording"
                    : recorder.canTrashBrowserSelection ? "Move selected take to Trash" : "Stop recorder"
                available: recorder.canAct(action)
                enabled: available
                pinActivation: true
                activationContext: available ? Object.freeze({
                    command:action, port:recorder.recordPort, take:String(recorder.take),
                    recordSource: action === "record" ? recorder.recordPort?.recordSource : null,
                    recordSerial: action === "record" && recorder.recordPort?.recordSource === "hi-fi"
                        ? recorder.recordPort.sourceSerial : null,
                    recording:recorder.recording, paused:recorder.capturePaused,
                    replay:player.playbackState, browser:recorder.takeBrowserOpen,
                    browserSelection:recorder.browserSelection
                }) : null
                onContextTriggered: context => {
                    if (context && context === activationContext)
                        recorder.issue(context.command);
                }
                alternateFace: Component {
                    Item {
                        anchors.fill: parent
                        Canvas {
                            id: cap
                            objectName: "mediaDeckRecorderPianoCap"
                            anchors.fill: parent
                            readonly property bool cutCorner: key.modelData === "record"
                            readonly property bool sunk: key.pressed
                            readonly property bool lit: key.hovered
                            readonly property int topCut: sunk ? 8 : 5
                            readonly property int rightCut: 4
                            readonly property int shadowTailLength: 10
                            readonly property int leftEdgeInset: cutCorner ? 1 : 0
                            readonly property color housingInk: recorder.capColor
                            readonly property real faceHeight: recorder.panelFaceHeight
                            onHousingInkChanged: requestPaint()
                            onFaceHeightChanged: requestPaint()
                            onAvailableChanged: if (available) requestPaint()
                            onSunkChanged: requestPaint()
                            onLitChanged: requestPaint()
                            onWidthChanged: requestPaint()
                            onHeightChanged: requestPaint()
                            onPaint: {
                                const ctx = getContext("2d");
                                ctx.reset();
                                const w = width, h = height;
                                if (w < 7 || h < 12) return;
                                function face(top, left, right) {
                                    ctx.beginPath();
                                    ctx.moveTo(left, top);
                                    ctx.lineTo(w - right, top);
                                    ctx.lineTo(w - right, h);
                                    if (cutCorner) {
                                        ctx.lineTo(10 + left, h);
                                        ctx.lineTo(left, h - 10 - left);
                                    } else {
                                        ctx.lineTo(left, h);
                                    }
                                    ctx.closePath();
                                }
                                // Dark cut along the top and right of each
                                // inset key, not a tint on the plastic cap.
                                face(0, leftEdgeInset, 0);
                                const falloff = h - shadowTailLength;
                                const lighterTail = (falloff + 3) / h;
                                const well = ctx.createLinearGradient(0, 0, 0, h);
                                well.addColorStop(0, Qt.darker(housingInk, 1.22));
                                well.addColorStop(0.018, "#09050d");
                                well.addColorStop(falloff / h, "#0b0611");
                                // Open out to the underlying brushed housing,
                                // leaving a much lighter cast at the key tips.
                                well.addColorStop(lighterTail, "rgba(10,5,15,0.38)");
                                well.addColorStop(1, "rgba(10,5,15,0.10)");
                                ctx.fillStyle = well;
                                ctx.fill();

                                face(topCut, leftEdgeInset, rightCut);
                                ctx.save();
                                ctx.clip();
                                // Keep the original keys' vertical sheen
                                // and fine horizontal brush pattern. Only
                                // the underlying color comes from the body.
                                const metal = Qt.darker(housingInk, 1.16);
                                function shine(amount) {
                                    return Qt.tint(metal, Qt.rgba(0.66, 0.59, 0.72, amount));
                                }
                                const g = ctx.createLinearGradient(0, topCut, w * 0.30, h);
                                g.addColorStop(0, shine(sunk ? 0.05 : lit ? 0.18 : 0.13));
                                g.addColorStop(0.15, shine(sunk ? 0.02 : 0.07));
                                g.addColorStop(0.82, shine(sunk ? 0 : 0.03));
                                g.addColorStop(1, shine(sunk ? 0.02 : 0.09));
                                ctx.fillStyle = g;
                                ctx.fillRect(0, topCut, w, h - topCut);
                                // Light rolls down into the key rather than
                                // tracing a flat stroke along the outer cut.
                                const roll = ctx.createLinearGradient(0, topCut, 0, topCut + 11);
                                roll.addColorStop(0, "rgba(12,6,17,0.42)");
                                roll.addColorStop(0.17, Qt.rgba(0.83, 0.74, 0.89, sunk ? 0.16 : lit ? 0.47 : 0.35));
                                roll.addColorStop(0.40, Qt.rgba(0.74, 0.64, 0.82, sunk ? 0.07 : 0.13));
                                roll.addColorStop(0.72, "rgba(16,8,21,0.19)");
                                roll.addColorStop(1, "transparent");
                                ctx.fillStyle = roll;
                                ctx.fillRect(0, topCut, w - rightCut, 11);

                                for (let row = topCut + 2; row < h - 1; row += 2) {
                                    ctx.fillStyle = Qt.rgba(0.94, 0.92, 1, (row * 17 % 43) / 650);
                                    ctx.fillRect(1, row, w - rightCut - 1, 1);
                                }
                                if (sunk) {
                                    ctx.fillStyle = "rgba(0,0,0,0.24)";
                                    ctx.fillRect(0, topCut, w, h - topCut);
                                }
                                ctx.restore();
                                ctx.lineWidth = 1;
                                // Keep the top lip quiet; cut the right edge
                                // sharply with a bright chamfer against a dark wall.
                                const bevelInk = sunk ? "#544360" : lit ? "#a08cb0" : "#82718e";
                                const bevel = ctx.createLinearGradient(0, 0, 0, h);
                                bevel.addColorStop(0, bevelInk);
                                bevel.addColorStop(falloff/h, bevelInk);
                                bevel.addColorStop(lighterTail, Qt.alpha(bevelInk, 0.49));
                                bevel.addColorStop(1, Qt.alpha(bevelInk, 0.26));
                                ctx.strokeStyle = bevel;
                                ctx.beginPath();
                                ctx.moveTo(w - rightCut - 0.5, topCut + 0.5);
                                ctx.lineTo(w - rightCut - 0.5, h - 0.5);
                                ctx.stroke();
                                const wall = ctx.createLinearGradient(0, 0, 0, h);
                                wall.addColorStop(0, "#08040c");
                                wall.addColorStop(falloff/h, "#08040c");
                                wall.addColorStop(lighterTail, "rgba(8,4,12,0.43)");
                                wall.addColorStop(1, "rgba(8,4,12,0.15)");
                                ctx.strokeStyle = wall;
                                ctx.beginPath();
                                ctx.moveTo(w - rightCut + 0.5, topCut + 1);
                                ctx.lineTo(w - rightCut + 0.5, h - 0.5);
                                ctx.stroke();
                            }
                        }
                        MediaTransportGlyph {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: Math.round(parent.height * 0.21) + (key.pressed ? 3 : 0)
                            width: Math.min(parent.width - 5, 18)
                            height: width
                            symbol: key.action
                            ink: key.modelData === "record"
                                ? (recorder.recording ? Colors.red : "#ffc085") : "#c1b6ca"
                            opacity: key.available || recorder.recording ? 1 : 0.76
                        }
                    }
                }
            }
        }
        // Reserved width only: no extra key, focus target or input area.
        Item {
            objectName: "mediaDeckRecorderReservedKeySpace"
            width: Math.max(0, controls.width - 3 * controls.slotWidth)
            height: controls.height
        }
    }
}
