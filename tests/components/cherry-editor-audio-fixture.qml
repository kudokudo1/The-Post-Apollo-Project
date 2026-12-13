import QtQuick
import QtQuick.Window
import Quickshell
import "widgets/forest/ui2" as UI
import "widgets/forest/ui2/SharedConversationOwner.js" as SharedOwner
import "services/speech" as Speech

// Actual editor, coordinator and shared conversation owner. The held mount
// tracks its own issued leases; recipient and transport are fixture-only.
// No Runtime, physical audio, file read or inference.
ShellRoot {
    id: fixture
    property var owner: null
    property var leaseA: null
    property var leaseB: null
    property var currentLease: null
    property var observer: Object.freeze({id:"other-view"})
    property var observerSub: null
    property var host: null
    property var correlation: Object.freeze({token:"held-original"})
    property var originalRequest: null
    property int acknowledgements: 0
    property int withdrawals: 0
    property int stops: 0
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
        onSubmitRequested: (owner,request) => fixture.submitOriginal(owner,request)
    }
    Window {
        width: 480; height: 340; visible: true
        UI.CherryCompactSurface {
            id: cherry
            anchors.fill: parent
            inputReady: fixture.granted
            viewLease: fixture.currentLease
            allowedActions: ["MIC","READ","STOP_AUDIO","TALK"]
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
        // This fixture is the sole lease mutator. The production mount
        // still requires the owner-side independent audio verifier.
        return granted && !!lease && lease===currentLease && surface===cherry.surface
            && revision===cherry.currentRevision() && !!owner.client.read(lease.subscription,lease);
    }
    function mountOwner() {
        host={
            observe:function(e){return e===1;},
            submit:function(model,draft,epoch){
                if(model!=="fixture:local" || draft!=="spoken question" || epoch!==1) return null;
                fixture.sends++;
                return {accepted:true,correlation:fixture.correlation};
            },
            attach:function(c){fixture.acknowledgements++;return c===fixture.correlation;},
            stop:function(c){fixture.stops++;return c===fixture.correlation;},
            withdraw:function(c){fixture.withdrawals++;return c===fixture.correlation;}
        };
        const binding={ownerId:"held-owner",sessionId:"held-session",treeKey:"cherry",revision:1,model:"fixture:local"};
        owner=SharedOwner.createOwner(host,binding,
            function(v){return v===cherry || v===fixture.observer;},
            function(v){return v===cherry?cherry.chatRevision:0;});
        const sub=owner.client.subscribe(cherry);
        observerSub=owner.client.subscribe(observer);
        leaseA=owner.client.acquire(sub);
        check(!!leaseA && !!observerSub && owner.start(),"actual shared owner and lease");
        currentLease=leaseA;
        cherry.conversationClient.ownerClient=owner.client;
        cherry.conversationClient.subscription=sub;
        cherry.conversationClient.inputLease=leaseA;
    }
    function submitOriginal(source,request) {
        if(source!==owner || !valid(currentLease,"CHAT",cherry.chatRevision)) return;
        if(!owner.client.submit(currentLease,request.text,cherry.chatRevision)) return;
        originalRequest=request;
        check(acknowledgements===1 && coordinator.accept(owner,{type:"TURN_ACCEPTED",token:request.token,
            session:request.session,tree:request.tree,correlation:correlation}),"original accepted by shared owner");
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
                mountOwner();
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
                // TALK must submit through the actual owner, not an
                // independent conversation or the manual insertion path.
                gesture("TALK"); gesture("TALK");
                broker.partial(input.epoch,"spoken question"); broker.finished(input.epoch);
                check(sends===0,"no submit before microphone retirement");
                broker.retired(input.epoch);
                check(sends===1 && acknowledgements===1 && !!originalRequest,"one original owner submit");
                cherry.conversationClient.refresh();
                check(cherry.conversationClient.feed.messages.length===1
                    && cherry.conversationClient.feed.messages[0].body==="spoken question","shared projection");
                check(coordinator.leaveSurface(owner,leaseA,"CHAT"),"retire original audio view");
                leaseB=owner.client.transfer(leaseA,observerSub);
                check(!!leaseB && owner.client.detach(leaseA.subscription),"transfer and detach old view");
                currentLease=null; granted=false;
                check(!owner.client.submit(leaseA,"stale",cherry.chatRevision)
                    && withdrawals===0 && stops===0,"stale view cannot submit or end");
                check(owner.transport.receive(host,1,correlation,{sequence:1,status:"UNKNOWN_HOLD",text:"",
                    local_outcome:"ABORTED_LOCAL",provisional:false,native_admitted:false}),"held terminal projection");
                const terminal=owner.client.read(observerSub,leaseB);
                check(terminal && terminal.state.status==="UNKNOWN_HOLD" && !terminal.canSubmit
                    && coordinator.occupied && session.phase==="THINKING"
                    && player.lastRead==="say exactly this" && !input.busy,"projection is not settlement or rearm");
                console.info("CHERRY_EDITOR_AUDIO_PASS"); Qt.quit();
            } catch(e) { console.error("CHERRY_EDITOR_AUDIO_FAIL "+e.message); Qt.exit(1); }
        }
    }
}
