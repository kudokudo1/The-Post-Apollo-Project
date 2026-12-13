import QtQuick
import QtQuick.Window
import Quickshell
import "widgets/hypervoice" as Audio
import "services/speech" as Speech

// Held integration witness: actual controls, coordinator and input consumer.
// The host below supplies synthetic grants, never real Forest authorization.
ShellRoot {
    id: fixture
    property var originalOwner: Object.freeze({id:"owner"})
    property var leaseA: Object.freeze({id:"A"})
    property var leaseB: Object.freeze({id:"B"})
    property var leaseC: Object.freeze({id:"C"})
    property var currentLease: leaseA
    property string currentMode: "TALK"
    property bool verified: false
    property bool lastAccepted: false
    property int submits: 0
    property var originalRequest: null
    property int inserts: 0
    property string composer: ""
    property string readText: "synthetic reader text"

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
        property int reads: 0
        signal speechCompleted()
        signal speechFailed(string reason)
        signal speechRetired(bool clean)
        function speak(text) { reads++; busy=true; warm=false; workerOutstanding=true; return true; }
        function endSession() { busy=true; warm=false; return true; }
        function retire() { busy=false; warm=false; workerOutstanding=false; speechRetired(true); }
    }
    Speech.HyperVoiceSession {
        id: session
        inputService: input
        speechService: player
    }
    Speech.HyperVoiceModeCoordinator {
        id: coordinator
        inputService: input
        speechService: player
        talkSession: session
        onSubmitRequested: (owner,request) => {
            if (owner===fixture.originalOwner) {
                fixture.submits++; fixture.originalRequest=request;
            }
        }
        onInsertRequested: (owner,lease,text) => {
            if (owner===fixture.originalOwner && lease===fixture.currentLease
                    && fixture.verified && fixture.currentMode==="TRANSCRIBE") {
                fixture.inserts++; fixture.composer+=text;
            }
        }
    }
    Window {
        width: 440; height: 200; visible: true
        Audio.CherryAudioModeControls {
            id: controls
            width: parent.width
            mode: fixture.currentMode
            viewLease: fixture.currentLease
            controlSnapshot: fixture.snapshot()
            onActionRequested: (lease,mode,action) => {
                fixture.lastAccepted=fixture.route(lease,mode,action);
            }
        }
    }
    function snapshot() {
        const actions=[];
        const owns=coordinator.current(originalOwner,currentLease,currentMode);
        if (verified && !coordinator.held && !coordinator.revoking) {
            if (!coordinator.occupied) {
                if (currentMode==="TALK") actions.push("START");
                if (currentMode==="TRANSCRIBE") actions.push("LISTEN");
                if (currentMode==="READ") actions.push("READ");
            } else if (owns && currentMode==="TALK") {
                if (session.phase==="LISTENING" && input.state==="LISTENING") actions.push("FINISH");
                actions.push("STOP","END");
            } else if (owns && currentMode==="TRANSCRIBE") {
                if (input.state==="LISTENING") actions.push("FINISH");
                if (coordinator.reviewedText && !input.busy) actions.push("INSERT");
                actions.push("CANCEL");
            } else if (owns && currentMode==="READ") actions.push("STOP");
        }
        return {lease:currentLease,mode:currentMode,verified:verified,
            status:coordinator.occupied?"OCCUPIED":"READY",allowed:actions};
    }
    function route(lease,mode,action) {
        if (!verified || lease!==currentLease || mode!==currentMode
                || snapshot().allowed.indexOf(action)<0) return false;
        if (!coordinator.occupied) {
            if (!coordinator.begin(originalOwner,lease,"fixture-session","CHERRY",mode,true)) return false;
            if (mode==="TALK") return action==="START";
        }
        return coordinator.command(originalOwner,lease,mode,action,readText,true);
    }
    function check(ok,msg) { if (!ok) throw Error(msg); }
    function gesture(action) {
        lastAccepted=false;
        check(controls.request(action,currentLease,currentMode) && lastAccepted,"gesture "+action);
    }
    Timer {
        interval:100; running:true; repeat:false
        onTriggered: {
            try {
                check(!controls.request("START",leaseA,"TALK"),"default held");
                verified=true;
                gesture("START");
                gesture("FINISH");
                broker.partial(input.epoch,"hello"); broker.finished(input.epoch);
                check(submits===0,"wait mic retirement");
                broker.retired(input.epoch);
                check(submits===1 && session.phase==="THINKING","one original submit");
                const req=originalRequest;
                const corr=Object.freeze({token:"fixture-original"});
                check(coordinator.accept(originalOwner,{type:"TURN_ACCEPTED",token:req.token,session:req.session,tree:req.tree,correlation:corr}),"original accepted");
                check(coordinator.revoke(originalOwner,leaseA),"detach A");
                currentMode="TRANSCRIBE"; currentLease=leaseB;
                check(!controls.request("LISTEN",leaseB,"TRANSCRIBE"),"pending original excludes input");
                check(coordinator.accept(originalOwner,{type:"TURN_RESULT",token:req.token,session:req.session,tree:req.tree,correlation:corr,settled:true,outcome:"COMMITTED",text:"reply",nextTurnAllowed:true}),"late settled original");
                check(!coordinator.occupied && player.reads===0,"no speech or restart after detach");
                gesture("LISTEN");
                gesture("FINISH");
                broker.partial(input.epoch,"draft"); broker.finished(input.epoch); broker.retired(input.epoch);
                check(coordinator.reviewedText==="draft" && submits===1,"review only");
                check(coordinator.edit(originalOwner,leaseB,"reviewed",true),"edit");
                gesture("INSERT");
                check(inserts===1 && composer==="reviewed" && submits===1,"insert not send");
                check(!controls.request("INSERT",leaseB,"TRANSCRIBE"),"no duplicate insert");
                check(coordinator.revoke(originalOwner,leaseB),"retire manual");
                currentMode="READ"; currentLease=leaseC;
                check(!controls.request("READ",leaseB,"READ"),"stale lease");
                gesture("READ");
                gesture("STOP");
                check(coordinator.revoke(originalOwner,leaseC),"retire reader");
                check(coordinator.occupied,"wait player");
                player.retire();
                check(!coordinator.occupied && player.reads===1 && submits===1,"all retired");
                console.log("CHERRY_AUDIO_INTEGRATION_PASS"); Qt.quit();
            } catch(e) { console.error("CHERRY_AUDIO_INTEGRATION_FAIL "+e.message); Qt.exit(1); }
        }
    }
}
