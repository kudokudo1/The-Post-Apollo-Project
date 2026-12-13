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
    Speech.HyperVoiceViewBinding {
        id: binding
        audioSession: session
    }
    property int inserts: 0
    property string inserted: ""
    Speech.HyperVoiceManualModes {
        id: manual
        inputService: input
        speechService: player
        talkSession: session
        onInsertRequested: (owner,lease,text) => { fixture.inserts++; fixture.inserted=text; }
    }
    Speech.HyperVoiceModeCoordinator {
        id: modes
        inputService: input
        speechService: player
        talkSession: session
    }
    function check(ok,msg) { if (!ok) throw new Error(msg); }
    function transcript() {
        const before=sends;
        broker.partial(input.epoch,"hello");
        broker.finished(input.epoch);
        check(session.transcribing,"transcribing");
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
                check(!session.forestEvent({type:"TURN_ACCEPTED",token:original.token,session:original.session,tree:original.tree,correlation:correlation}),"duplicate accepted receipt not acknowledged");
                check(!session.forestEvent({type:"TURN_RESULT",token:original.token,session:original.session,tree:original.tree,correlation:{token:"detach-original"},settled:true,outcome:"COMMITTED",text:"copied correlation"}),"copied original correlation not acknowledged");
                check(!session.forestEvent({type:"TURN_RESULT",token:original.token,session:original.session,tree:original.tree,correlation:correlation,settled:false,outcome:"COMMITTED",text:"unsettled"}),"unsettled original not acknowledged");
                check(session.detachAudio() && session.detaching && cancels===beforeDetachCancels,"original turn retained");
                check(!session.start("forest","cherry",true),"no replacement before settlement");
                session.forestEvent({type:"TURN_RESULT",token:original.token,session:original.session,tree:original.tree,correlation:correlation,
                    settled:false,outcome:"COMMITTED",text:"provisional",nextTurnAllowed:true});
                check(session.active && player.reads===beforeReads,"unsettled held");
                check(session.forestEvent({type:"TURN_RESULT",token:original.token,session:original.session,tree:original.tree,correlation:correlation,
                    settled:true,outcome:"COMMITTED",text:"response",nextTurnAllowed:true}),"exact settled original acknowledged");
                check(!session.active && !input.busy && player.reads===beforeReads && cancels===beforeDetachCancels,"settled without speech or restart");
                check(session.start("forest","cherry",true),"detach playback start");
                transcript(); committed(true);
                check(session.detachAudio() && session.detaching && player.busy,"playback retirement pending");
                player.retire(true);
                check(!session.active && !input.busy,"playback detached");
                const ownerA=Object.freeze({id:"A"});
                const ownerB=Object.freeze({id:"B"});
                const leaseA=Object.freeze({id:"view-A"});
                const leaseB=Object.freeze({id:"view-B"});
                check(!binding.begin(ownerA,leaseA,"forest","CHERRY",false),"no grant");
                check(!binding.begin(ownerA,leaseA,"forest","MAPLE",true),"wrong Tree");
                check(binding.begin(ownerA,leaseA,"forest","CHERRY",true),"view A begins");
                transcript();
                const turnA=fixture.request;
                const corrA=Object.freeze({token:"view-A-original"});
                check(binding.accept(ownerA,{type:"TURN_ACCEPTED",token:turnA.token,session:turnA.session,tree:turnA.tree,correlation:corrA}),"accept original");
                const beforeViewCancels=cancels;
                check(binding.revoke(ownerA,leaseA) && !binding.attached && binding.occupied,"lease revoked first");
                check(!binding.command(ownerA,leaseA,"STOP",true),"old STOP refused");
                check(!binding.begin(ownerB,leaseB,"forest","CHERRY",true),"no overlap");
                const resultA={type:"TURN_RESULT",token:turnA.token,session:turnA.session,tree:turnA.tree,correlation:corrA,settled:true,outcome:"COMMITTED",text:"old reply",nextTurnAllowed:true};
                check(!binding.accept(ownerB,resultA),"foreign receipt refused");
                check(binding.accept(ownerA,resultA) && !binding.occupied && cancels===beforeViewCancels,"original settles after revoke");
                check(binding.begin(ownerB,leaseB,"forest","CHERRY",true),"explicit view B begins");
                transcript();
                check(!binding.accept(ownerA,resultA),"stale owner refused");
                check(!binding.accept(ownerB,resultA),"stale token refused");
                check(!binding.command(ownerB,leaseA,"END",true),"stale lease refused");
                check(binding.command(ownerB,leaseB,"STOP",true) && cancels===beforeViewCancels+1,"current STOP once");
                check(binding.command(ownerB,leaseB,"END",true) && cancels===beforeViewCancels+1,"END upgrade no duplicate");
                const turnB=fixture.request;
                check(binding.accept(ownerB,{type:"TURN_RESULT",token:turnB.token,session:turnB.session,tree:turnB.tree,settled:true,outcome:"CANCELED"}),"original cancellation settled");
                check(!binding.occupied && !session.active,"view B retired");
                check(!manual.acquire(ownerA,leaseA,"TRANSCRIBE",false),"manual held");
                check(manual.acquire(ownerA,leaseA,"TRANSCRIBE",true),"manual lease");
                const priorSends=sends;
                check(manual.command(ownerA,leaseA,"LISTEN","",true),"manual listen");
                broker.partial(input.epoch,"dictated"); broker.finished(input.epoch);
                check(!manual.reviewedText && !manual.command(ownerA,leaseA,"INSERT","",true),"retirement first");
                broker.retired(input.epoch);
                check(manual.reviewedText==="dictated" && sends===priorSends,"no auto send");
                check(manual.edit(ownerA,leaseA,"reviewed",true),"editable");
                check(!manual.command(ownerB,leaseB,"INSERT","",true),"wrong lease");
                check(manual.command(ownerA,leaseA,"INSERT","",true) && inserts===1 && inserted==="reviewed","insert once");
                check(!manual.command(ownerA,leaseA,"INSERT","",true),"no duplicate");
                check(manual.command(ownerA,leaseA,"LISTEN","",true),"next manual listen");
                check(manual.revoke(ownerA,leaseA) && manual.occupied,"wait mic retirement");
                check(!manual.acquire(ownerB,leaseB,"READ",true),"no competing read");
                broker.retired(input.epoch);
                check(!manual.occupied,"manual mic released");
                check(manual.acquire(ownerB,leaseB,"READ",true),"read lease");
                check(!manual.command(ownerA,leaseA,"READ","stale",true),"stale read");
                check(manual.command(ownerB,leaseB,"READ","read this",true),"read existing player");
                player.complete();
                check(manual.revoke(ownerB,leaseB) && manual.occupied,"warm release pending");
                player.retire(true);
                check(!manual.occupied && sends===priorSends,"manual modes no model submit");
                check(modes.begin(ownerA,leaseA,"forest","CHERRY","TRANSCRIBE",true),"coordinator manual");
                check(!modes.begin(ownerB,leaseB,"forest","CHERRY","TALK",true),"idle manual excludes TALK");
                check(modes.command(ownerA,leaseA,"TRANSCRIBE","LISTEN","",true),"coordinator listen");
                check(modes.revoke(ownerA,leaseA),"coordinator revoke");
                check(!modes.begin(ownerB,leaseB,"forest","CHERRY","READ",true),"pending mic excludes READ");
                broker.retired(input.epoch);
                check(!modes.occupied,"coordinator released");
                check(modes.begin(ownerB,leaseB,"forest","CHERRY","TALK",true),"fresh TALK");
                check(!modes.begin(ownerA,leaseA,"forest","CHERRY","READ",true),"TALK excludes READ");
                transcript();
                const modeTurn=fixture.request;
                const modeCorr=Object.freeze({token:"mode-original"});
                check(modes.accept(ownerB,{type:"TURN_ACCEPTED",token:modeTurn.token,session:modeTurn.session,tree:modeTurn.tree,correlation:modeCorr}),"mode original");
                check(modes.revoke(ownerB,leaseB),"detach original");
                const modeCancels=cancels;
                check(!modes.command(ownerB,leaseB,"TALK","STOP","",true),"detached view denied");
                check(!modes.stopOriginal(ownerA,modeCorr,"STOP",true),"foreign owner denied");
                check(modes.stopOriginal(ownerB,modeCorr,"END",true) && cancels===modeCancels+1,"canonical END after detach");
                check(modes.accept(ownerB,{type:"TURN_RESULT",token:modeTurn.token,session:modeTurn.session,tree:modeTurn.tree,correlation:modeCorr,settled:true,outcome:"CANCELED"}),"original retirement");
                check(!modes.occupied,"coordinator TALK released");
                check(modes.begin(ownerA,leaseA,"forest","CHERRY","READ",true),"coordinator READ");
                check(modes.command(ownerA,leaseA,"READ","READ","text",true),"coordinator play");
                player.complete();
                check(modes.revoke(ownerA,leaseA),"coordinator warm revoke");
                check(!modes.begin(ownerB,leaseB,"forest","CHERRY","TALK",true),"warm worker excludes TALK");
                player.retire(true);
                check(!modes.occupied,"coordinator warm released");
                check(session.start("forest","cherry",true),"silent reply start");
                transcript();
                const silentRequest=fixture.request;
                const silentCorrelation=Object.freeze({token:"silent-original"});
                const silentReads=player.reads;
                session.forestEvent({type:"TURN_ACCEPTED",token:silentRequest.token,session:silentRequest.session,tree:silentRequest.tree,correlation:silentCorrelation});
                session.forestEvent({type:"TURN_RESULT",token:silentRequest.token,session:silentRequest.session,tree:silentRequest.tree,correlation:silentCorrelation,
                    settled:true,outcome:"COMMITTED",text:"silent reply",speakReply:false,nextTurnAllowed:false});
                check(session.phase==="PAUSED" && !input.busy && !player.busy && player.reads===silentReads,"silent reply without successor admission");
                session.control("END",true);
                check(!session.active,"silent session retirement");
                // A held owner can revoke independently of a stale view.
                // Revalidate immediately before every effect, including
                // automatic listening after playback.
                let permittedEffect=false;
                const verify=function(type,token,s,t) {
                    return permittedEffect && s==="forest" && t==="CHERRY";
                };
                const startEpoch=input.epoch, startSends=sends, startReads=player.reads, startCancels=cancels;
                check(!binding.begin(ownerA,leaseA,"forest","CHERRY",true,verify)
                    && !binding.occupied && input.epoch===startEpoch,"no initial capture without current authority");
                permittedEffect=true;
                check(binding.begin(ownerA,leaseA,"forest","CHERRY",true,verify),"verified capture");
                permittedEffect=false;
                broker.partial(input.epoch,"do not submit"); broker.finished(input.epoch); broker.retired(input.epoch);
                check(!binding.occupied && sends===startSends && cancels===startCancels,"revoked before submit: no dispatch or cancel");
                permittedEffect=true;
                check(binding.begin(ownerA,leaseA,"forest","CHERRY",true,verify),"verified turn");
                transcript();
                const guardedTurn=fixture.request;
                const guardedCorr=Object.freeze({token:"guarded-original"});
                check(binding.accept(ownerA,{type:"TURN_ACCEPTED",token:guardedTurn.token,session:guardedTurn.session,tree:guardedTurn.tree,correlation:guardedCorr}),"retain original");
                permittedEffect=false;
                check(binding.accept(ownerA,{type:"TURN_RESULT",token:guardedTurn.token,session:guardedTurn.session,tree:guardedTurn.tree,correlation:guardedCorr,
                    settled:true,outcome:"COMMITTED",text:"not for stale view",nextTurnAllowed:true})
                    && !binding.occupied && player.reads===startReads && cancels===startCancels,"original settled but revoked playback suppressed");
                permittedEffect=true;
                check(binding.begin(ownerA,leaseA,"forest","CHERRY",true,verify),"verified playback turn");
                transcript(); committed(true);
                const beforeRearm=input.epoch;
                permittedEffect=false;
                player.complete();
                check(session.phase==="CLOSING" && input.epoch===beforeRearm && !input.busy,"revoked before automatic listening");
                player.retire(true);
                check(!binding.occupied && cancels===startCancels && sends===startSends+2
                    && player.reads===startReads+1,"cleanup permitted after revoke");
                // Preference is checked at playback, not snapshotted when
                // capture starts. Held legacy results only; no v2 issuer.
                let speechPreference=true, preferenceChecks=0;
                const checkPreference=function(token,s,t) {
                    preferenceChecks++;
                    if(speechPreference==="throw") throw Error("unavailable");
                    return s==="forest" && t==="CHERRY" ? speechPreference : false;
                };
                const beforePreferenceReads=player.reads;
                for(const value of [false,undefined,"true","throw",true]) {
                    speechPreference=true;
                    check(binding.begin(ownerA,leaseA,"forest","CHERRY",true,
                        function(){return true;},checkPreference),"preference guarded capture");
                    transcript();
                    const turn=fixture.request, corr=Object.freeze({token:"preference-"+turn.token});
                    check(binding.accept(ownerA,{type:"TURN_ACCEPTED",token:turn.token,session:turn.session,tree:turn.tree,correlation:corr}),"held original accepted");
                    speechPreference=value;
                    check(binding.accept(ownerA,{type:"TURN_RESULT",token:turn.token,session:turn.session,tree:turn.tree,
                        correlation:corr,settled:true,outcome:"COMMITTED",text:"held test reply",nextTurnAllowed:false}),
                        "settled reply accepted independently of preference");
                    if(value===true) {
                        check(session.phase==="SPEAKING" && player.reads===beforePreferenceReads+1,"verified true speaks");
                        player.complete();
                    } else check(session.phase==="PAUSED" && player.reads===beforePreferenceReads && !player.busy
                        && !input.busy,"off invalid or unavailable preference suppresses playback");
                    check(binding.command(ownerA,leaseA,"END",true),"explicit retirement");
                    if(player.workerOutstanding) player.retire(true);
                    check(!binding.occupied,"preference test retired");
                }
                check(preferenceChecks===5,"preference rechecked once per effect");
                // Skipping speech is not an admission grant. Only an
                // independently authorized successor can rearm listening.
                check(binding.begin(ownerA,leaseA,"forest","CHERRY",true,
                    function(){return true;},function(){return false;}),"silent successor test");
                transcript();
                const silentNext=fixture.request, silentNextCorr=Object.freeze({token:"silent-next"});
                check(binding.accept(ownerA,{type:"TURN_ACCEPTED",token:silentNext.token,session:silentNext.session,tree:silentNext.tree,correlation:silentNextCorr}),"held original");
                check(binding.accept(ownerA,{type:"TURN_RESULT",token:silentNext.token,session:silentNext.session,tree:silentNext.tree,
                    correlation:silentNextCorr,settled:true,outcome:"COMMITTED",text:"held test reply",nextTurnAllowed:true})
                    && session.phase==="LISTENING" && input.busy && player.reads===beforePreferenceReads+1,
                    "silent successor requires existing readiness");
                check(binding.revoke(ownerA,leaseA),"retire silent capture");
                broker.retired(input.epoch);
                check(!binding.occupied,"silent successor retired");
                check(session.start("forest","cherry",true),"restart");
                check(!manual.acquire(ownerA,leaseA,"READ",true),"talk exclusive");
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
