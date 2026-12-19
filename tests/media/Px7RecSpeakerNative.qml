import QtQuick
import Quickshell
import "../../widgets"

ShellRoot {
    id: root
    QtObject {
        id: shelf
        property var savedTakes: [Quickshell.env("PA_REPLAY_FIXTURE_WAV")]
    }
    MediaDeckPx6PrivateSpeakerMix { id: mix }
    MediaDeckReceiverReplayPatch {
        id: patch
        replay: player
        recorderInput: mix.exactRecorderInput
    }
    MediaDeckRecorderTransport {
        id: player
        panelOpen: true
        recordPort: shelf
        socketOutputRequired: patch.requiresSocket
        socketOutputId: patch.resolvedDeviceId
        socketPatchAttached: patch.attached
    }
    function check(ok, msg) { if (!ok) throw Error(msg); }
    Timer {
        running: true
        repeat: true
        interval: 160
        property int phase: 0
        property int ticks: 0
        property int hold: 0
        onTriggered: try {
            root.check(++ticks < 100, "timed out at " + phase + " " + JSON.stringify({
                ticket:mix.recInputTicket, output:mix.outputSerial, input:mix.exactRecorderInput,
                device:player.appliedOutputId, outputs:player.playbackOutputs.map(o => String(o.id))
            }));
            if (phase === 0) {
                if (!patch.ports["px6:rec-in"] || !mix.exactRecorderInput || !player.findPlaybackOutput(mix.exactRecorderInput.deviceId)) return;
                root.check(!patch.attachRecorderInput() && !patch.requiresSocket, "no patch with an open cable");
                root.check(!player.canSelectPlaybackOutput(mix.exactRecorderInput.deviceId),
                    "ordinary picker must not bypass the REC cable");
                root.check(player.chooseTakeFromBrowser(shelf.savedTakes[0]), "choose actual saved WAV");
                patch.recorderCableClosed = true;
                root.check(!patch.requiresSocket && !player.playing, "resting assembly is not consent");
                root.check(patch.attachRecorderInput(), "explicit drop on the verified REC path");
                phase++;
            } else if (phase === 1 && player.appliedOutputId === mix.exactRecorderInput.deviceId) {
                root.check(!player.playing && player.issue("play"), "attach never starts playback");
                phase++;
            } else if (phase === 2 && player.playing && player.takePosition > 400) {
                console.info("PX7_REC_SPEAKER_PLAYING");
                hold = 10;
                phase++;
            } else if (phase === 3 && --hold <= 0) {
                patch.recorderCableClosed = false;
                root.check(patch.unplugRecorderInput() && !player.outputRouteReady && !player.issue("play"),
                    "pulled cable does not fall back to speakers");
                phase++;
            } else if (phase === 4 && !player.playing) {
                console.info("PX7_REC_SPEAKER_UNPLUGGED");
                hold = 10;
                phase++;
            } else if (phase === 5 && --hold <= 0) {
                console.info("PX7_REC_SPEAKER_PASS");
                Qt.quit();
            }
        } catch (error) {
            console.error("PX7_REC_SPEAKER_FAIL", error);
            Qt.exit(1);
        }
    }
}
