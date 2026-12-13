import QtQuick
import QtQuick.Window
import Quickshell
import "../../services/speech" as Speech

ShellRoot {
    id: fixture
    property var request: null
    property int sends: 0
    property int cancels: 0
    Window { width:64; height:64; visible:true }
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
    // Load the real speech service, but never start a process in this test.
    Speech.HyperVoiceService { id: dormantSpeech }
    QtObject {
        id: player
        property bool busy: false
        property bool warm: false
        property bool workerOutstanding: false
        property bool retirementUnknown: false
        property int reads: 0
        signal speechCompleted()
        signal speechFailed(string reason)
        signal speechRetired(bool clean)
        function speak(text) { reads++; busy=true; warm=false; workerOutstanding=true; return true; }
        function endSession() { busy=true; warm=false; return true; }
        function complete() { busy=false; warm=true; speechCompleted(); }
        function retire(clean) { busy=false; warm=false; workerOutstanding=false; retirementUnknown=!clean; speechRetired(clean); }
    }
    Speech.HyperVoiceSession {
        id: session
        inputService: input
        speechService: player
        onSubmitRequested: request => { fixture.request=request; fixture.sends++; }
        onCancelTurnRequested: request => { fixture.cancels++; }
    }
    function check(ok,msg) { if (!ok) throw new Error(msg); }
    function transcript() {
        broker.partial(input.epoch,"hello");
        broker.finished(input.epoch);
        check(session.transcribing,"transcribing");
        const before=sends;
        check(sends===before && input.busy,"before retirement");
        broker.retired(input.epoch);
        check(sends===before+1 && session.phase==="THINKING","submit after release");
    }
    function committed(rearm) {
        const r=fixture.request;
        const c=Object.freeze({token:"original-"+r.token});
        session.forestEvent({type:"TURN_ACCEPTED",token:r.token,session:r.session,tree:r.tree,correlation:c});
        session.forestEvent({type:"TURN_RESULT",token:r.token,session:r.session,tree:r.tree,correlation:c,
            settled:true,outcome:"COMMITTED",text:"response",nextTurnAllowed:rearm});
        check(session.phase==="SPEAKING" && player.busy && !input.busy,"speech");
    }
    Timer {
        interval:50; running:true; repeat:false
        onTriggered: {
            console.log("HYPERVOICE_SESSION_STARTED");
            try {
                check(!session.start("forest","cherry",false),"held");
                check(session.start("forest","cherry",true),"start");
                for(let i=0;i<3;i++) {
                    transcript(); committed(i<2); player.complete();
                    check(session.phase===(i<2?"LISTENING":"PAUSED"),"successor admission");
                }
                check(player.reads===3 && sends===3 && !input.busy,"three turns");
                session.control("END",true);
                check(session.phase==="CLOSING","warm worker closing");
                player.retire(true);
                check(!session.active,"ended");
                check(session.start("forest","cherry",true),"restart");
                session.control("MUTE",true);
                broker.partial(input.epoch,"discard"); broker.finished(input.epoch); broker.retired(input.epoch);
                check(session.phase==="PAUSED" && sends===3,"mute");
                session.control("UNMUTE",true);
                transcript(); committed(true);
                player.speechFailed("startup timeout");
                check(session.phase==="SPEAKING" && !input.busy,"failure before exit");
                player.retire(true);
                check(session.phase==="PAUSED" && !input.busy,"failed speech no rearm");
                session.control("END",true);
                check(!session.active,"no worker end");
                // A lost visible audio lease must not synthesize a model STOP.
                check(session.start("forest","cherry",true),"detach listening start");
                const beforeDetachSends=sends;
                const beforeDetachCancels=cancels;
                const oldEpoch=input.epoch;
                check(session.detachAudio() && session.detaching && input.busy,"detach mic waits");
                check(!session.finishInput() && !session.control("RESUME",true),"detached controls fenced");
                broker.partial(oldEpoch,"discard");
                broker.finished(oldEpoch);
                broker.retired(oldEpoch);
                check(!session.active && sends===beforeDetachSends && cancels===beforeDetachCancels,"detached mic retired");
                check(session.start("forest","cherry",true),"detach thinking start");
                transcript();
                const original=fixture.request;
                const correlation=Object.freeze({token:"detach-original"});
                session.forestEvent({type:"TURN_ACCEPTED",token:original.token,session:original.session,tree:original.tree,correlation:correlation});
                const beforeReads=player.reads;
                check(session.detachAudio() && session.detaching && cancels===beforeDetachCancels,"original turn retained");
                check(!session.start("forest","cherry",true),"no replacement before settlement");
                session.forestEvent({type:"TURN_RESULT",token:original.token,session:original.session,tree:original.tree,correlation:correlation,
                    settled:false,outcome:"COMMITTED",text:"provisional",nextTurnAllowed:true});
                check(session.active && player.reads===beforeReads,"unsettled held");
                session.forestEvent({type:"TURN_RESULT",token:original.token,session:original.session,tree:original.tree,correlation:correlation,
                    settled:true,outcome:"COMMITTED",text:"response",nextTurnAllowed:true});
                check(!session.active && !input.busy && player.reads===beforeReads && cancels===beforeDetachCancels,"settled without speech or restart");
                check(session.start("forest","cherry",true),"detach playback start");
                transcript(); committed(true);
                check(session.detachAudio() && session.detaching && player.busy,"playback retirement pending");
                player.retire(true);
                check(!session.active && !input.busy,"playback detached");
                check(session.start("forest","cherry",true),"restart");
                transcript(); committed(true);
                session.control("STOP",true);
                player.retire(false);
                check(session.blocked && session.active && !input.busy,"uncertain retirement held");
                console.log("HYPERVOICE_SESSION_PASS");
                Qt.quit();
            } catch(e) { console.error("HYPERVOICE_SESSION_FAIL "+e.message); Qt.exit(1); }
        }
    }
}
