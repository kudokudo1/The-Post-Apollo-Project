import QtQuick
import Quickshell
import "../../widgets"

ShellRoot {
    id: root
    QtObject {
        id: shelf
        property var savedTakes: [Quickshell.env("PA_REPLAY_FIXTURE_WAV")]
    }
    MediaDeckReceiverReplayPatch {
        id: patch
        armed: true
        replay: player
    }
    MediaDeckRecorderTransport {
        id: player
        panelOpen: true
        recordPort: shelf
        socketOutputRequired: patch.requiresSocket
        socketOutputId: patch.deviceId
        socketPatchAttached: patch.slot >= 0
    }

    function check(ok, msg) { if (!ok) throw Error(msg); }
    Timer {
        running: true
        repeat: true
        interval: 200
        property int step: 0
        property int ticks: 0
        property int waitFrames: 0
        onTriggered: try {
            root.check(++ticks < 70, "fixture timed out at " + step);
            if (step === 0) {
                if (!patch.targetDevice(0) || !patch.targetDevice(1)) return;
                root.check(player.chooseTakeFromBrowser(shelf.savedTakes[0]), "choose actual WAV take");
                root.check(!patch.attach(2), "missing Receiver port must reject the drop");
                root.check(patch.attach(0), "1st compatible socket");
                step++;
            } else if (step === 1 && player.appliedOutputId === "post_apollo_receiver_in_1") {
                root.check(player.issue("play"), "start explicitly");
                step++;
            } else if (step === 2 && player.playing && player.takePosition > 400) {
                console.info("RECEIVER_WAV_FIRST");
                waitFrames = 7;
                step++;
            } else if (step === 3 && --waitFrames <= 0) {
                root.check(patch.attach(1), "2nd compatible socket");
                root.check(!patch.attach(2) && patch.slot === 1, "invalid drop preserves active socket");
                step++;
            } else if (step === 4 && player.appliedOutputId === "post_apollo_receiver_in_2" && !player.playing) {
                root.check(player.issue("play"), "repatch pauses until explicit play");
                step++;
            } else if (step === 5 && player.playing) {
                console.info("RECEIVER_WAV_SECOND");
                waitFrames = 7;
                step++;
            } else if (step === 6 && --waitFrames <= 0) {
                root.check(patch.unplug(), "explicit unpatch");
                root.check(!player.outputRouteReady && !player.issue("play"),
                    "unplugged route cannot fall through to System Default");
                step++;
            } else if (step === 7 && !player.playing) {
                console.info("RECEIVER_WAV_UNPLUGGED");
                waitFrames = 7;
                step++;
            } else if (step === 8 && --waitFrames <= 0) {
                console.info("RECEIVER_WAV_PASS");
                Qt.quit();
            }
        } catch (error) {
            console.error("RECEIVER_WAV_FAIL", error);
            Qt.exit(1);
        }
    }
}
