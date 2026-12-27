import QtQuick
import Quickshell
import "services/hospital"

ShellRoot {
    id: witness
    Component { id: serviceType; HospitalRoomLifecycleService {} }
    readonly property var scenarios: ["fixture-nonzero","fixture-crash","fixture-malformed",
        "fixture-wrong-room","fixture-wrong-action","fixture-preservation","fixture-terminal"]
    property int index: 0
    property int phase: 0
    property int ticks: 0
    property var service: null
    property int commits: 0
    property int refusals: 0
    function need(condition,message) { if(!condition)throw Error(message); }
    Timer {
        interval:50;running:true;repeat:true
        onTriggered: try {
            witness.need(++witness.ticks<240,"timeout scenario "+witness.index+" phase "+witness.phase);
            const original=witness.scenarios[witness.index];
            if(witness.phase===0) {
                witness.service=serviceType.createObject(witness,{roomId:original,active:true});
                witness.commits=0;witness.refusals=0;
                witness.service.committed.connect(()=>witness.commits++);
                witness.service.refused.connect(()=>witness.refusals++);
                witness.phase=1;return;
            }
            const service=witness.service;
            if(witness.phase===1) {
                if(!service.permissionReady)return;
                witness.need(service.execute("RESTORE"),"synthetic native request refused before start");
                service.roomId="fixture-changed-selection"; // before asynchronous response
                witness.phase=2;return;
            }
            if(witness.phase===2) {
                if(service.operating)return;
                if(original==="fixture-terminal") {
                    witness.need(witness.commits===1 && witness.refusals===0 && !service.unresolvedOutcome
                        && service.pendingAction==="" && service.pendingRoomId==="","valid receipt regressed");
                    service.active=false;service.destroy();
                    console.info("HOSPITAL_ORIGINAL_OUTCOME_HOLD_NATIVE_PASS");
                    Qt.exit(0);return;
                }
                witness.need(service.unresolvedOutcome && !service.permissionReady
                    && witness.commits===0 && witness.refusals===1,"uncertain result not held");
                witness.need(service.unresolvedAction==="RESTORE" && service.unresolvedRoomId===original
                    && service.pendingAction==="RESTORE" && service.pendingRoomId===original,"original context lost");
                service.nativeClientInstalled=true;
                witness.need(!service.execute("TRASH"),"different Room redispatch admitted");
                witness.need(!service.probeNativeClient(),"hold rearmed native action");
                service.active=false;service.roomId="fixture-refresh-selection";
                service.active=true;service.nativeClientInstalled=true;
                witness.need(service.refresh(),"read-only refresh refused");
                witness.phase=3;return;
            }
            if(witness.phase===3) {
                if(service.loading)return;
                witness.need(service.reviewReady && service.review.roomId==="fixture-refresh-selection"
                    && service.unresolvedOutcome && service.lastError===service.unknownHoldMessage,"refresh erased ambiguity");
                witness.need(!service.permissionReady && !service.execute("RESTORE")
                    && service.unresolvedRoomId===original && witness.commits===0,"retry after refresh admitted");
                service.active=false;service.destroy();
                witness.service=null;witness.index++;witness.phase=0;witness.ticks=0;
            }
        } catch(e) {console.error("HOSPITAL_ORIGINAL_OUTCOME_HOLD_NATIVE_FAIL",witness.index,witness.phase,e,e.stack);Qt.exit(1);}
    }
}
