import QtQuick
import QtQuick.Window
import Quickshell
import "widgets/forest/ui2" as UI
import "services/speech" as Speech

// Actual Cherry editor and actual coordinator. Synthetic mount authorization
// and inert audio endpoints, no Runtime, microphone, file read or inference.
ShellRoot {
    id: fixture
    property var owner: Object.freeze({id:"held-owner"})
    property var leaseA: Object.freeze({id:"A"})
    property var leaseB: Object.freeze({id:"B"})
    property var currentLease: leaseA
    property bool granted: false
    property bool lastAccepted: false
    property int sends: 0
    QtObject {
        id: broker
        property bool ready: true
        signal partial(int id,string text)
        signal finished(int id)
        signal retired(int id)
        signal failed(int id)
        function acquire(id) { return true; }
        function stop(id) { return true; }
        function cancel(id) {}
    }
    Speech.HyperVoiceInputService { id: input; microphoneHost: broker }
    QtObject {
        id: player
        property bool busy: false
        property bool warm: false
        property bool workerOutstanding: false
        property bool retirementUnknown: false
        property string lastRead: ""
        signal speechCompleted()
        signal speechFailed(string reason)
        signal speechRetired(bool clean)
        function speak(text) { lastRead=text; busy=true; workerOutstanding=true; return true; }
        function endSession() { busy=true; warm=false; return true; }
        function retire() { busy=false; warm=false; workerOutstanding=false; speechRetired(true); }
    }
    Speech.HyperVoiceSession { id: session; inputService: input; speechService: player }
    Speech.HyperVoiceModeCoordinator {
        id: coordinator
        inputService: input
        speechService: player
        talkSession: session
        onSubmitRequested: (owner,request) => fixture.sends++
    }
    Window {
        width: 480; height: 340; visible: true
        UI.CherryCompactSurface {
            id: cherry
            anchors.fill: parent
            inputReady: fixture.granted
            viewLease: fixture.currentLease
            allowedActions: ["MIC","READ","STOP_AUDIO"]
            onGestureRequested: (lease,surface,action,text,revision) => {
                fixture.lastAccepted=fixture.valid(lease,surface,revision)
                    && coordinator.routeSurface(fixture.owner,lease,"held-session",surface,action,text,true);
            }
            onSurfaceLeaving: (lease,surface) => {
                if(coordinator.occupied && !coordinator.revoking)
                    coordinator.leaveSurface(fixture.owner,lease,surface);
            }
        }
    }
    function valid(lease,surface,revision) {
        return granted && lease===currentLease && surface===cherry.surface
            && revision===cherry.currentRevision();
    }
    function insert(capture) {
        if (!capture || !valid(capture.lease,capture.surface,capture.revision)) return false;
        return coordinator.insertSurfaceTranscript(owner,capture.lease,"held-session",capture.surface,capture,
            function(c,text) {
                return fixture.valid(c.lease,c.surface,c.revision) && cherry.applyInput(c,text);
            },true);
    }
    function check(ok,msg) { if (!ok) throw Error(msg); }
    function gesture(action) {
        lastAccepted=false;
        check(cherry.request(action,currentLease,cherry.surface) && lastAccepted,"gesture "+action);
    }
    function captureSpeech(text) {
        gesture("MIC"); gesture("MIC");
        broker.partial(input.epoch,text); broker.finished(input.epoch);
        check(!coordinator.reviewedText,"before mic retirement");
        broker.retired(input.epoch);
        check(coordinator.reviewedText===text,"reviewable transcript after retirement");
    }
    Timer {
        interval: 100; running: true; repeat: false
        onTriggered: {
            try {
                check(!cherry.request("MIC",leaseA,"CHAT"),"held default");
                granted=true;
                check(cherry.edit("chat: "),"CHAT editor");
                const stale=cherry.captureInput(6,6);
                captureSpeech("hello");
                check(cherry.edit("new chat: "),"edit during review");
                check(!insert(stale) && coordinator.reviewedText==="hello","stale capture retained");
                const current=cherry.captureInput(10,10);
                check(insert(current) && cherry.chatDraft==="new chat: hello","actual CHAT insertion");
                check(!insert(current) && sends===0,"no duplicate or SEND");
                check(cherry.selectSurface("VOICE") && !coordinator.occupied,"surface retires idle manual lease");
                check(cherry.edit("say: "),"VOICE editor");
                captureSpeech("read me");
                const voiceCapture=cherry.captureInput(5,5);
                check(insert(voiceCapture) && cherry.voiceDraft==="say: read me","actual VOICE insertion");
                check(cherry.edit("say exactly this"),"review edit");
                gesture("READ");
                check(player.lastRead==="say exactly this" && sends===0,"read exact editor text only");
                check(cherry.selectSurface("CHAT") && coordinator.occupied,"switch waits speech retirement");
                check(!cherry.request("MIC",leaseB,"CHAT"),"foreign lease denied");
                player.retire();
                check(!coordinator.occupied && cherry.chatDraft==="new chat: hello"
                    && cherry.voiceDraft==="say exactly this" && sends===0,"drafts preserved without inference");
                console.info("CHERRY_EDITOR_AUDIO_PASS"); Qt.quit();
            } catch(e) { console.error("CHERRY_EDITOR_AUDIO_FAIL "+e.message); Qt.exit(1); }
        }
    }
}
