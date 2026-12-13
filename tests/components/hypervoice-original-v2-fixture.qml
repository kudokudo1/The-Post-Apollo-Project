import QtQuick
import QtQuick.Window
import Quickshell
import "../../services/speech" as Speech

// Held acceptance mapping only. No positive native settlement producer.
ShellRoot {
    id: fixture
    property var owner: Object.freeze({id:"original-owner"})
    property var foreign: Object.freeze({id:"foreign-owner"})
    property var lease: Object.freeze({id:"audio-view"})
    property string sessionId: "s_"+"1".repeat(32)
    property var request: null
    property var originalReceipt: null
    property int sends: 0
    property int cancels: 0
    property int reads: 0
    property int checks: 0
    Window { width:64; height:64; visible:true }
    QtObject {
        id: broker
        property bool ready:true
        signal partial(int id,string text)
        signal finished(int id)
        signal retired(int id)
        signal failed(int id)
        function acquire(id){return true;}
        function stop(id){return true;}
        function cancel(id){}
    }
    Speech.HyperVoiceInputService { id: input; microphoneHost:broker }
    QtObject {
        id: player
        property bool busy:false
        property bool warm:false
        property bool workerOutstanding:false
        property bool retirementUnknown:false
        signal speechCompleted()
        signal speechFailed(string reason)
        signal speechRetired(bool clean)
        function speak(text){fixture.reads++;return false;}
        function endSession(){return false;}
    }
    Speech.HyperVoiceSession { id: session; inputService:input; speechService:player }
    Speech.HyperVoiceModeCoordinator {
        id:modes
        inputService:input
        speechService:player
        talkSession:session
        onSubmitRequested:(o,r)=>{fixture.request=r;fixture.sends++;}
        onCancelRequested:(o,r)=>{fixture.cancels++;}
    }
    function check(ok,msg){if(!ok)throw Error(msg);}
    function verify(o,r,e){
        checks++;
        return o===owner && r===request && e===originalReceipt;
    }
    Timer {
        interval:50; running:true; repeat:false
        onTriggered:{
            try{
                check(modes.begin(owner,lease,sessionId,"CHERRY","TALK",true),"held capture");
                broker.partial(input.epoch,"held public prompt");
                broker.finished(input.epoch);broker.retired(input.epoch);
                check(sends===1 && session.phase==="THINKING" && !!request,"original audio effect");
                const correlation=Object.freeze({token:"2".repeat(32)});
                originalReceipt=Object.freeze({version:2,ownerId:"3".repeat(32),sessionId:sessionId,
                    epoch:1,correlation:correlation,operationId:"first-light-"+"4".repeat(32)});
                check(!modes.acceptOriginalV2(foreign,request,originalReceipt,verify)
                    && !modes.acceptOriginalV2(owner,Object.assign({},request),originalReceipt,verify)
                    && checks===0,"foreign owner and copied effect");
                check(!modes.acceptOriginalV2(owner,request,Object.freeze(Object.assign({},originalReceipt,{epoch:0})),verify)
                    && !modes.acceptOriginalV2(owner,request,Object.freeze(Object.assign({},originalReceipt,{text:"untrusted"})),verify)
                    && checks===0,"malformed envelopes refused");
                check(!modes.acceptOriginalV2(owner,request,Object.freeze(Object.assign({},originalReceipt)),verify)
                    && checks===1,"independent verifier rejects copied envelope");
                check(modes.revoke(owner,lease) && session.detaching && cancels===0,"detach retains original");
                check(modes.acceptOriginalV2(owner,request,originalReceipt,verify)
                    && session.machine.correlation===correlation && checks===2,"exact late accepted mapping");
                check(!modes.acceptOriginalV2(owner,request,originalReceipt,verify) && checks===2,"duplicate acceptance refused");
                const forged={type:"TURN_RESULT",token:request.token,session:request.session,tree:request.tree,
                    correlation:correlation,settled:true,outcome:"COMMITTED",text:"not authorized",nextTurnAllowed:true};
                check(!modes.accept(owner,forged) && modes.occupied && session.phase==="THINKING"
                    && !input.busy && reads===0,"no legacy settlement fallback");
                check(!modes.stopOriginal(owner,{token:correlation.token},"END",true)
                    && modes.stopOriginal(owner,correlation,"END",true) && cancels===1,"exact original explicit END");
                check(modes.occupied && sends===1 && reads===0 && !input.busy,"no fabricated settlement or restart");
                console.info("HYPERVOICE_V2_ACCEPTANCE_PASS");Qt.quit();
            }catch(e){console.error("HYPERVOICE_V2_ACCEPTANCE_FAIL "+e.message);Qt.exit(1);}
        }
    }
}
