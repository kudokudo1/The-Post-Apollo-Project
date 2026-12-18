import QtQuick
import QtMultimedia
import "../components"

Item {
    id: recorder
    property bool panelOpen: false
    property var material: null
    property color capColor: Colors.black
    property real panelFaceHeight: height
    property var recordPort: null
    readonly property bool recording: recordPort?.recording === true
    readonly property bool capturePaused: recordPort?.paused === true
    readonly property bool captureBusy: recordPort?.busy === true
    readonly property bool playing: player.playbackState === MediaPlayer.PlayingState
    readonly property bool replayPaused: player.playbackState === MediaPlayer.PausedState
    property url take: recordPort?.lastTake ?? ""
    readonly property bool hasTake: String(take).startsWith("file:///")
    readonly property string headline: recording ? (capturePaused ? "TAKE PAUSED" : "RECORDING")
        : playing ? "PLAYING LAST TAKE"
        : replayPaused ? "PLAYBACK PAUSED"
        : hasTake ? "LAST TAKE READY"
        : (recordPort?.statusText || "RECORDER / NO SOURCE")

    // This is not MPD or Empress. Only this player's own saved take is
    // eligible, and its playback state never commands the deck player.
    MediaPlayer {
        id: player
        objectName: "mediaDeckRecorderTakePlayer"
        source: recorder.hasTake ? recorder.take : ""
        audioOutput: AudioOutput {}
    }

    onPanelOpenChanged: if (!panelOpen) {
        if (playing || replayPaused) player.stop();
        if (recording || captureBusy) recordPort?.stopCapture();
    }

    function canAct(action) {
        if (!panelOpen) return false;
        switch (action) {
        case "record": return !recording && !captureBusy && recordPort?.canRecord === true;
        case "play": return recording ? capturePaused : !captureBusy && hasTake && !playing;
        case "pause": return recording ? !capturePaused && recordPort?.canPause === true : playing;
        case "stop": return recording || captureBusy || playing || replayPaused;
        default: return false;
        }
    }

    function issue(action) {
        if (!canAct(action)) return false;
        switch (action) {
        case "record":
            player.stop();
            return recordPort.startCapture();
        case "play":
            if (recording) return recordPort.resumeCapture();
            player.play(); return true;
        case "pause":
            if (recording) return recordPort.pauseCapture();
            player.pause(); return true;
        case "stop":
            if (recording || captureBusy) return recordPort.stopCapture();
            player.stop(); return true;
        default: return false;
        }
    }

    Row {
        id: controls
        objectName: "mediaDeckRecorderPianoRow"
        anchors.fill: parent
        spacing: 2
        readonly property int slotWidth: Math.floor((width - 3 * spacing) / 4)
        Repeater {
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
                accessibleLabel: modelData === "record" ? "Record a new take"
                    : action === "pause" ? "Pause recorder"
                    : modelData === "play" ? "Play or resume recording" : "Stop recorder"
                available: recorder.canAct(action)
                enabled: available
                pinActivation: true
                activationContext: available ? Object.freeze({
                    command:action, port:recorder.recordPort, take:String(recorder.take),
                    recording:recorder.recording, paused:recorder.capturePaused,
                    replay:player.playbackState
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
                            readonly property int rightCut: 3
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
                                face(0, 0, 0);
                                const well = ctx.createLinearGradient(0, 0, 0, 8);
                                well.addColorStop(0, Qt.darker(housingInk, 1.22));
                                well.addColorStop(0.18, "#09050d");
                                well.addColorStop(1, "#0e0714");
                                ctx.fillStyle = well;
                                ctx.fill();

                                face(topCut, 0, rightCut);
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
                                for (let row = topCut + 2; row < h - 1; row += 2) {
                                    ctx.fillStyle = Qt.rgba(0.94, 0.92, 1, (row * 17 % 43) / 650);
                                    ctx.fillRect(1, row, w - rightCut - 1, 1);
                                }
                                if (sunk) {
                                    ctx.fillStyle = "rgba(0,0,0,0.24)";
                                    ctx.fillRect(0, topCut, w, h - topCut);
                                }
                                ctx.restore();
                                ctx.strokeStyle = sunk ? "#3e3045" : lit ? "#74647e" : "#53465e";
                                ctx.lineWidth = 1;
                                ctx.beginPath();
                                ctx.moveTo(cutCorner ? 0 : 0.5, topCut + 0.5);
                                ctx.lineTo(w - rightCut - 0.5, topCut + 0.5);
                                ctx.lineTo(w - rightCut - 0.5, h - 0.5);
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
            width: controls.slotWidth
            height: controls.height
        }
    }
}
