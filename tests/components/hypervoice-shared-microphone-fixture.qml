import QtQuick
import QtQuick.Window
import Quickshell
import "../../services/hospital" as Hospital
import "../../services/speech" as Speech

// Real QML services and real supervisor. The original worker is replaced
// only in the temporary CI config by a deterministic no-device process.
ShellRoot {
    id: fixture
    property int step: 0
    property int ticks: 0
    property int receptionText: 0
    property int receptionDone: 0
    property int intercomText: 0
    property int intercomDone: 0
    property int legacyText: 0
    property int deliveries: 0
    property int releases: 0
    property string delivered: ""
    property bool earlyDoneObserved: false
    property bool badFinish: false
    property bool badDelivery: false

    Window { width: 64; height: 64; visible: true }
    Hospital.HospitalLiveDictationService {
        id: engine
        safetyHold: false // fixture only, no real worker/device in config
        pilotLiveChunks: 6
        onLiveTextReady: text => { fixture.legacyText++; }
    }
    Hospital.HospitalSpeechInputService {
        id: reception
        liveStreaming: true
        liveEngine: engine
        otherVoiceBusy: intercom.busy || engine.busy
        onLiveTextReady: text => { fixture.receptionText++; }
        onTranscriptionFinished: submit => { fixture.receptionDone++; }
    }
    Hospital.HospitalSpeechInputService {
        id: intercom
        liveStreaming: true
        liveEngine: engine
        otherVoiceBusy: reception.busy || engine.busy
        onLiveTextReady: text => { fixture.intercomText++; }
        onTranscriptionFinished: submit => { fixture.intercomDone++; }
    }
    Speech.HyperVoiceInputService {
        id: input
        microphoneHost: engine.cherryMicrophoneBroker
        onTranscriptReady: text => {
            fixture.deliveries++;
            fixture.delivered = text;
            if (engine.busy || !engine.retirementSeen) fixture.badDelivery = true;
        }
        onInputRetired: fixture.releases++
    }
    Connections {
        target: engine.cherryMicrophoneBroker
        function onFinished(epoch) {
            if (!engine.busy || !engine.retirementSeen || !input.busy)
                fixture.badFinish = true;
        }
    }
    function check(ok, message) {
        if (!ok) throw new Error(message);
    }
    function advance() { step++; ticks = 0; }
    Timer {
        interval: 20
        running: true
        repeat: true
        onTriggered: {
            try {
                fixture.ticks++;
                fixture.check(fixture.ticks < 500, "timeout at step " + fixture.step
                    + " engine=" + engine.voiceState + " input=" + input.state
                    + " error=" + engine.lastError);
                switch (fixture.step) {
                case 0:
                    if (!engine.backendReady || !reception.backendReady || !intercom.backendReady) return;
                    console.log("SHARED_MIC_STARTED");
                    fixture.check(!input.listen(), "default disabled");
                    engine.cherryMicrophoneEnabled = true;
                    engine.safetyHold = true;
                    fixture.check(!input.listen(), "safety hold");
                    engine.safetyHold = false;
                    fixture.check(reception.startRecording(), "Reception start");
                    fixture.check(!input.listen() && !intercom.startRecording(), "Reception exclusive");
                    fixture.advance(); break;
                case 1:
                    if (fixture.receptionText !== 1) return;
                    fixture.check(fixture.intercomText === 0 && fixture.deliveries === 0, "Reception isolation");
                    fixture.check(reception.stopRecording(false), "Reception stop");
                    fixture.advance(); break;
                case 2:
                    if (fixture.receptionDone !== 1) return;
                    fixture.check(!engine.busy && engine.retirementSeen, "Reception retired");
                    fixture.check(input.listen(), "Cherry start");
                    fixture.check(!reception.startRecording() && !intercom.startRecording()
                        && !engine.startRecording() && !engine.cancel()
                        && !engine.stopRecording(false), "Cherry exclusive");
                    fixture.check(!engine.cherryMicrophoneBroker.stop(input.epoch + 1)
                        && !engine.cherryMicrophoneBroker.cancel(input.epoch + 1), "stale epoch");
                    fixture.advance(); break;
                case 3:
                    if (input.transcript !== "Synthetic phrase.") return;
                    fixture.check(fixture.legacyText === 1 && fixture.receptionText === 1
                        && fixture.intercomText === 0, "Cherry text stays private");
                    fixture.check(input.finish(), "Cherry finish");
                    fixture.advance(); break;
                case 4:
                    if (engine.doneSeen && engine.busy) {
                        fixture.earlyDoneObserved = true;
                        fixture.check(fixture.deliveries === 0 && input.busy
                            && !engine.cherryMicrophoneBroker.ready, "logical done not release");
                    }
                    if (fixture.releases !== 1) return;
                    fixture.check(fixture.earlyDoneObserved && fixture.deliveries === 1
                        && fixture.delivered === "Synthetic phrase." && !fixture.badFinish
                        && !fixture.badDelivery && !engine.busy, "exact retired transcript");
                    fixture.check(input.listen(), "second Cherry start");
                    fixture.advance(); break;
                case 5:
                    if (input.transcript !== "Synthetic phrase.") return;
                    input.capturePathSeated = false;
                    fixture.check(input.state === "STOPPING" && input.busy && engine.busy, "unplug holds custody");
                    input.capturePathSeated = true;
                    fixture.check(!input.available && engine.busy, "reseat cannot preempt release");
                    fixture.check(!reception.startRecording(), "cancel excludes Reception");
                    fixture.advance(); break;
                case 6:
                    if (fixture.releases !== 2) return;
                    fixture.check(fixture.deliveries === 1 && !engine.busy && input.epoch === 2,
                        "unplug discards and does not acquire a third session");
                    fixture.check(input.listen(), "third Cherry start");
                    fixture.advance(); break;
                case 7:
                    if (input.transcript !== "Synthetic phrase.") return;
                    engine.cherryMicrophoneEnabled = false;
                    fixture.check(engine.busy && !input.available, "revocation holds");
                    fixture.advance(); break;
                case 8:
                    if (fixture.releases !== 3) return;
                    fixture.check(fixture.deliveries === 1 && !engine.busy, "revocation discards");
                    fixture.check(intercom.startRecording() && !input.listen(), "Intercom after Cherry");
                    fixture.advance(); break;
                case 9:
                    if (fixture.intercomText !== 1) return;
                    fixture.check(fixture.receptionText === 1 && intercom.stopRecording(false), "Intercom isolation/stop");
                    fixture.advance(); break;
                case 10:
                    if (fixture.intercomDone !== 1) return;
                    fixture.check(!engine.busy && engine.retirementSeen, "Intercom retired");
                    engine.cherryMicrophoneEnabled = true;
                    fixture.check(input.listen(), "unknown case start");
                    fixture.advance(); break;
                case 11:
                    if (input.transcript !== "Synthetic phrase.") return;
                    fixture.check(input.finish(), "unknown case stop");
                    fixture.advance(); break;
                case 12:
                    if (!engine.retirementUnknown) return;
                    fixture.check(engine.busy && input.busy && fixture.releases === 3
                        && fixture.deliveries === 1 && !reception.startRecording()
                        && !intercom.startRecording() && !input.listen(), "unknown stays held");
                    console.log("SHARED_MIC_PASS");
                    Qt.quit(); break;
                }
            } catch (error) {
                console.error("SHARED_MIC_FAIL " + error.message);
                Qt.exit(1);
            }
        }
    }
}
