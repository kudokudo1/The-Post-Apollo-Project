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
        spacing: 4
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
                        Rectangle {
                            anchors.fill: parent
                            radius: 2
                            color: recorder.material?.recess ?? Colors.dark
                        }
                        Rectangle {
                            id: cap
                            objectName: "mediaDeckRecorderPianoCap"
                            anchors { left: parent.left; right: parent.right
                                      leftMargin: 1; rightMargin: 1 }
                            y: key.pressed ? 4 : 0
                            height: Math.max(0, parent.height - y - 1)
                            radius: 2
                            border.width: 1
                            border.color: key.hovered ? "#e9d4ba" : "#97889a"
                            gradient: Gradient {
                                GradientStop { position: 0; color: key.available ? "#f4e9dc" : "#b8a8ab" }
                                GradientStop { position: 0.78; color: key.available ? "#daccbf" : "#9f8e96" }
                                GradientStop { position: 1; color: "#aa979b" }
                            }
                            Behavior on y { NumberAnimation { duration: 65 } }
                            Rectangle {
                                anchors { left: parent.left; right: parent.right; bottom: parent.bottom
                                          leftMargin: 2; rightMargin: 2; bottomMargin: 2 }
                                height: key.pressed ? 1 : 4
                                radius: 1
                                color: "#987f80"
                            }
                            MediaTransportGlyph {
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 11
                                width: Math.min(parent.width - 5, 24)
                                height: width
                                symbol: key.action
                                ink: key.modelData === "record"
                                    ? (recorder.recording ? Colors.red : "#6c2332") : "#2d1c2d"
                                opacity: key.available || recorder.recording ? 1 : 0.64
                            }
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
