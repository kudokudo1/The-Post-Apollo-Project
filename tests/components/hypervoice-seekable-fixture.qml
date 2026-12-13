import QtQuick
import Quickshell
import "services/speech" as Speech
ShellRoot {
    id: fixture
    property int phase: 0
    property int ticks: 0
    property real pausedAt: 0
    property bool retired: false
    property bool completed: false
    Speech.HyperVoiceService {
        id: speech
        onSpeechRetired: clean => { if (!clean) fixture.fail("unclean retirement"); else fixture.retired=true; }
        onSpeechCompleted: fixture.completed=true
        onSpeechFailed: reason => fixture.fail(reason)
    }
    function fail(reason) { console.error("SEEKABLE_QML_FAIL "+reason); Qt.exit(1); }
    function check(ok,reason) { if (!ok) throw Error(reason); }
    Timer {
        interval: 100; repeat: true; running: true
        onTriggered: {
            try {
                if (++fixture.ticks>350) throw Error("deadline");
                switch(fixture.phase) {
                case 0:
                    check(speech.speakSeekable("Cherry reads a local test passage. ".repeat(20)), "start");
                    check(!speech.speak("competing reader") && !speech.speakSeekable("competing playback"), "exclusive process");
                    break;
                case 1:
                    if (!speech.playbackReady || speech.playbackPosition<0.2) return;
                    check(speech.requestPlayback("PAUSE"), "pause request");
                    break;
                case 2:
                    if (!speech.playbackReady || !speech.playbackPaused) return;
                    check(speech.busy && !speech.engineSelectionReady && !speech.speak("no overlap"), "pause retains custody");
                    fixture.pausedAt=speech.playbackPosition;
                    break;
                case 3:
                    check(speech.playbackPaused && speech.playbackPosition===fixture.pausedAt, "paused position");
                    check(speech.requestPlayback("SEEK",8), "forward seek");
                    break;
                case 4:
                    if (!speech.playbackReady) return;
                    check(speech.playbackPaused, "seek preserves pause");
                    // mpv may complete an exact seek asynchronously. Resume then
                    // verify the observed player clock, not the requested value.
                    check(speech.requestPlayback("PLAY"), "resume");
                    break;
                case 5:
                    if (!speech.playbackReady || speech.playbackPaused || speech.playbackPosition<8) return;
                    check(speech.requestPlayback("SEEK",2), "backward seek");
                    break;
                case 6:
                    if (!speech.playbackReady || speech.playbackPosition>4) return;
                    check(speech.stop(), "stop");
                    break;
                case 7:
                    if (!fixture.retired) return;
                    check(!speech.workerOutstanding && !speech.busy && !speech.retirementUnknown
                        && !fixture.completed, "retired canceled original");
                    console.info("SEEKABLE_QML_PASS"); Qt.quit(); return;
                }
                fixture.phase++;
            } catch(e) { fixture.fail(e.message); }
        }
    }
}
