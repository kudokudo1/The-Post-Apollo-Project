import QtQuick
import QtMultimedia
import "../components"

Item {
    id: recorder
    property bool panelOpen: false
    property var material: null
    property color capColor: material?.base ?? Colors.black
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
                            onSunkChanged: requestPaint()
                            onLitChanged: requestPaint()
                            onWidthChanged: requestPaint()
                            onHeightChanged: requestPaint()
                            onPaint: {
                                const ctx = getContext("2d");
                                ctx.reset();
                                const w = width, h = height;
                                const y = sunk ? 5 : 2;
                                function face(top, inset) {
                                    ctx.beginPath();
                                    ctx.moveTo(inset, top);
                                    ctx.lineTo(w - inset, top);
                                    ctx.lineTo(w - inset, h - inset);
                                    if (cutCorner) {
                                        ctx.lineTo(10 + inset, h - inset);
                                        ctx.lineTo(inset, h - 10 - inset);
                                    } else {
                                        ctx.lineTo(inset, h - inset);
                                    }
                                    ctx.closePath();
                                }
                                face(0, 0);
                                ctx.fillStyle = recorder.material?.recess ?? Colors.dark;
                                ctx.fill();
                                face(y, 0.5);
                                ctx.save();
                                ctx.clip();
                                const g = ctx.createLinearGradient(0, y, w * 0.30, h);
                                g.addColorStop(0, sunk ? "#61596e" : lit ? "#b7adbe" : "#9b92a5");
                                g.addColorStop(0.15, sunk ? "#484050" : "#7c7287");
                                g.addColorStop(0.82, sunk ? "#35303f" : "#60566d");
                                g.addColorStop(1, sunk ? "#41374a" : "#786e83");
                                ctx.fillStyle = g;
                                ctx.fillRect(0, y, w, h);
                                for (let row = y + 2; row < h - 1; row += 2) {
                                    ctx.fillStyle = Qt.rgba(0.94, 0.92, 1, (row * 17 % 43) / 650);
                                    ctx.fillRect(1, row, w - 2, 1);
                                }
                                ctx.restore();
                                ctx.strokeStyle = sunk ? "#53485d" : "#b1a8be";
                                ctx.lineWidth = 1;
                                ctx.beginPath();
                                ctx.moveTo(1, y + 0.5);
                                ctx.lineTo(w - 1, y + 0.5);
                                ctx.stroke();
                            }
                        }
                        MediaTransportGlyph {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: Math.round(parent.height * 0.19) + (key.pressed ? 3 : 0)
                            width: Math.min(parent.width - 5, 18)
                            height: width
                            symbol: key.action
                            ink: key.modelData === "record"
                                ? (recorder.recording ? Colors.red : "#ffc085") : "#211727"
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
