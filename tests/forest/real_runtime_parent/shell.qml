import QtQuick
import Quickshell
import "./widgets/forest/ui2/ConversationViewLease.js" as Lease
import "./widgets/forest/ui2/SharedConversationProjection.js" as Projection
import "./widgets/ForestLocalRequestOwner.js" as Request
import "./widgets/forest/ui2/SharedConversationOwner.js" as SharedOwner

ShellRoot {
    id: witness
    property bool sawHeld: false
    property bool sawV2Held: false
    property bool failed: false
    property int scenario: 0
    property int observedCount: 0
    property bool sawCancel: false
    property bool sawUnknown: false
    property var guard: null
    property var binding: null
    property var first: null
    property var second: null
    property var inputLease: null
    property var projection: null
    property var requestOwner: null
    property bool transferred: false
    property var idleOwner: null
    property var idleSubscription: null
    property var idleLease: null
    property var idleView: ({})
    function fail(reason) {
        if (failed) return;
        failed = true;
        console.error("CHERRY_RUNTIME_PROCESS_FAIL " + reason);
        if (host.controller && !host.exitSeen) host.end();
        else Qt.quit();
    }
    // Force the completion-won STOP race without depending on provider
    // scheduling. Use the actual owner, projection and deferred QML rearm.
    function checkDevelopmentStopRace() {
        const cases=[];
        for(const intent of ["LATE_STOP", "ACK_STOP", "NORMAL"]){
            const calls=[], correlation={}, view={};
            const h={observe:function(e){calls.push(e);return true;},
                submit:function(){return {accepted:true,correlation:correlation};},
                attach:function(){return true;},stop:function(){return "PENDING";},
                withdraw:function(){return true;},end:function(){calls.push("END");return true;}};
            const o=SharedOwner.createOwner(h,{ownerId:"development-test",sessionId:intent,
                treeKey:"CHERRY",revision:0,model:"Cherry:Tree"},
                v=>v===view,v=>0,true);
            const sub=o.client.subscribe(view), lease=o.client.acquire(sub);
            if(!lease||!o.start()||!o.client.submit(lease,"Prompt",0)){
                witness.fail("development race setup");return;
            }
            const generating={sequence:1,status:"DEVELOPMENT_GENERATING",text:"Re",
                local_outcome:"UNKNOWN_HOLD",provisional:true,native_admitted:false};
            const complete={sequence:2,status:"DEVELOPMENT_COMPLETE",text:"Reply",
                local_outcome:"DEVELOPMENT_EPHEMERAL",provisional:false,native_admitted:false};
            if(!o.transport.receive(h,1,correlation,generating)){
                witness.fail("development generating");return;
            }
            if(intent!=="NORMAL"){
                if(!o.client.stop(lease)){witness.fail("development stop gesture");return;}
                if(o.transport.stopFinished(h,1,correlation,intent==="ACK_STOP")!==(intent==="ACK_STOP")){
                    witness.fail("development stop acknowledgement");return;
                }
            }
            if(!o.transport.receive(h,1,correlation,complete)){
                witness.fail("development completion wins");return;
            }
            cases.push({intent:intent,owner:o,sub:sub,lease:lease,calls:calls});
        }
        // Run after all scheduled continuation callbacks (if any).
        Qt.callLater(function(){
            for(const c of cases){
                const r=c.owner.client.read(c.sub,c.lease);
                if(!r||r.rows.length!==2||r.rows[1].body!=="Reply"||r.canStop){
                    witness.fail("development completed projection");return;
                }
                if(c.intent==="NORMAL"){
                    if(!r.canSubmit||c.calls.join(",")!=="1,2"){
                        witness.fail("normal development continuation");return;
                    }
                }else if(r.canSubmit||r.state.status!=="DEVELOPMENT_COMPLETE"||c.calls.join(",")!=="1"){
                    witness.fail("stop race incorrectly rearmed");return;
                }
            }
            console.info("CHERRY_DEV_STOP_COMPLETION_PASS exact completed reply retained; no successor after STOP");
            Qt.quit();
        });
    }
    ForestRuntimeProcess {
        id: host
        privateDirectory: Quickshell.shellPath("private")
        onReadyChanged: {
            if (!ready || witness.failed) return;
            if (!runtimeIdentity || runtimeIdentity.protocol !== 1
                    || !/^[0-9a-f]{32}$/.test(runtimeIdentity.ownerId)
                    || runtimeIdentity.sessionId !== null
                    || runtimeIdentity.admission !== "HOLD"
                    || runtimeIdentity.nextTurnAllowed !== false) {
                witness.fail("identity"); return;
            }
            // Fixed fixture binding solely to exercise UI lease mechanics.
            // The actual held child has no canonical native session ID.
            witness.binding = {ownerId:runtimeIdentity.ownerId,
                sessionId:"held-fixture-only",treeKey:"cherry",revision:0,
                model:"granite3.3:2b"};
            witness.guard = Lease.createViewLeaseGuard(witness.binding);
            witness.first = witness.guard.subscribe({},witness.binding,true);
            witness.second = witness.guard.subscribe({},witness.binding,true);
            witness.inputLease = witness.guard.acquireInput(witness.first,witness.binding);
            witness.projection = Projection.createProjection();
            witness.requestOwner = Request.createLocalRequestOwner();
            if (!witness.inputLease || !witness.second
                    || !witness.requestOwner.observe(host,1,witness.binding.model,witness.projection))
                witness.fail("shared owner observe queue");
        }
        onObserved: function(epoch,result) {
            const owner = witness.requestOwner, b = witness.binding, g = witness.guard;
            if (epoch !== 1 || result !== true || ++witness.observedCount !== 1
                    || !owner.observed(host,epoch,result)
                    || !g.permitsInput(witness.inputLease,b)) {
                witness.fail("observe or input lease"); return;
            }
            // Real asynchronous submit crosses the actual QML Process.
            // Returning false here is normal while acceptance is pending.
            if (owner.submit(b.model,"Reply with READY.",epoch) !== false
                    || owner.state().status !== "SUBMITTING"
                    || !owner.state().canStop || owner.state().canSubmit) {
                witness.fail("pending submit"); return;
            }
            const old = witness.inputLease;
            witness.inputLease = g.transferInput(old,witness.second,b);
            if (!witness.inputLease || !g.detach(witness.first)
                    || g.detach(witness.first) || g.permitsInput(old,b)
                    || !g.permitsInput(witness.inputLease,b)
                    || !g.permitsObservation(witness.second,b)
                    || owner.state().epoch !== epoch
                    || owner.state().status !== "SUBMITTING"
                    || owner.submit(b.model,"Reply with READY.",epoch) !== false) {
                witness.fail("pending transfer"); return;
            }
            witness.transferred = true;
        }
        onSubmissionFinished: function(epoch,result) {
            const owner = witness.requestOwner;
            if (epoch !== 1 || result !== "HELD" || witness.sawHeld
                    || !witness.transferred || !owner
                    || owner.submissionFinished(host,epoch,result) !== false
                    || owner.state().status !== "HELD" || owner.state().canSubmit
                    || owner.state().canStop || witness.projection.snapshot().rows.length !== 0
                    || !witness.guard.permitsInput(witness.inputLease,witness.binding)) {
                witness.fail("original held result after transfer"); return;
            }
            witness.sawHeld = true;
        }
        onAttachmentFinished: witness.fail("unexpected attachment")
        onSnapshotReceived: witness.fail("unexpected snapshot")
        onCancellationFinished: witness.fail("unexpected cancel")
        onStopFinished: witness.fail("unexpected stop")
        onFault: witness.fail("fault")
        onFinished: {
            if (!witness.failed && witness.sawHeld && witness.transferred && witness.observedCount === 1
                    && reaped && !ready && outcome === "CLOSED"
                    && controller.state().phase === "REAPED"
                    && retirementReceipt !== null && retirementReceipt.epoch === 1
                    && retirementReceipt.ownerId === runtimeIdentity.ownerId
                    && retirementReceipt.correlation === null
                    && retirementReceipt.submission === "HELD"
                    && retirementReceipt.closeOutcome === "UNKNOWN_HOLD"
                    && retirementReceipt.nextTurnAllowed === false && !start()) {
                witness.guard.close();
                witness.requestOwner.withdraw();
                console.info("CHERRY_SHARED_REAL_HELD_PASS original epoch retained across input transfer");
                // Second independent lifetime begins only after the first is
                // verified reaped; this is not an automatic product restart.
                if (!idleHost.start()) witness.fail("idle start");
            } else {
                if (!witness.failed) witness.fail("exit evidence");
                Qt.quit();
            }
        }
    }
    ForestRuntimeProcess {
        id: idleHost
        privateDirectory: Quickshell.shellPath("private")
        onReadyChanged: {
            if (ready && !witness.failed) {
                if (!runtimeIdentity || runtimeIdentity.ownerId === host.runtimeIdentity.ownerId
                        || runtimeIdentity.sessionId !== null) {
                    witness.fail("idle identity"); return;
                }
                const b={ownerId:runtimeIdentity.ownerId,sessionId:"held-idle-fixture",
                    treeKey:"cherry",revision:0,model:"granite3.3:2b"};
                witness.idleOwner=SharedOwner.createOwner(idleHost,b,
                    function(v){return v===witness.idleView;},function(v){return 0;});
                const c=witness.idleOwner.client;
                witness.idleSubscription=c.subscribe(witness.idleView);
                witness.idleLease=c.acquire(witness.idleSubscription);
                if (!witness.idleLease || !witness.idleOwner.start())
                    witness.fail("idle shared observe");
            }
        }
        onObserved: function(epoch,result) {
            const o=witness.idleOwner, c=o.client;
            if (epoch!==1 || !o.transport.observed(idleHost,epoch,result)
                    || !c.read(witness.idleSubscription,witness.idleLease).canSubmit
                    || !c.end(witness.idleLease) || ready || !ending || !end()
                    || observe(2)!=="REFUSED" || c.read(witness.idleSubscription,witness.idleLease)!==null
                    || c.submit(witness.idleLease,"Reply with READY.",0)) {
                witness.fail("idle shared end");
            }
        }
        onFault: witness.fail("idle end fault")
        onSubmissionFinished: witness.fail("idle submission")
        onFinished: {
            if (!witness.failed && reaped && !ready && outcome === "CLOSED"
                    && retirementReceipt !== null
                    && retirementReceipt.ownerId === runtimeIdentity.ownerId
                    && retirementReceipt.epoch === 1
                    && retirementReceipt.submission === null
                    && retirementReceipt.correlation === null
                    && retirementReceipt.closeOutcome === "UNKNOWN_HOLD"
                    && retirementReceipt.nextTurnAllowed === false && !start()) {
                console.info("CHERRY_SHARED_OWNER_END_PASS original unsent owner reaped");
                if (v2Host.start(3) || v2Host.outcome !== "NEW" || !v2Host.start(2))
                    witness.fail("v2 explicit start");
            } else {
                if (!witness.failed) witness.fail("idle end evidence");
                Qt.quit();
            }
        }
    }
    // Third lifetime only after both original v1 children reaped. This
    // explicitly held test scene is not a production v2 caller or restart.
    ForestRuntimeProcess {
        id: v2Host
        privateDirectory: Quickshell.shellPath("private")
        onReadyChanged: {
            if (!ready || witness.failed) return;
            if (!runtimeIdentity || runtimeIdentity.protocol !== 2
                    || runtimeIdentity.ownerId === host.runtimeIdentity.ownerId
                    || runtimeIdentity.ownerId === idleHost.runtimeIdentity.ownerId
                    || runtimeIdentity.sessionId !== null
                    || runtimeIdentity.admission !== "HOLD"
                    || runtimeIdentity.nextTurnAllowed !== false
                    || start(1)
                    || observe(1) !== "PENDING") {
                witness.fail("v2 identity or downgrade");
            }
        }
        onObserved: function(epoch,result) {
            if (epoch !== 1 || result !== true
                    || submit("granite3.3:2b","different",epoch) !== "REFUSED"
                    || submit("granite3.3:2b","Reply with READY.",epoch) !== "PENDING") {
                witness.fail("v2 original submit");
            }
        }
        onSubmissionFinished: function(epoch,result) {
            if (epoch !== 1 || result !== "HELD" || witness.sawV2Held
                    || attach({token:"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"}) !== false
                    || submit("granite3.3:2b","Reply with READY.",epoch) !== "REFUSED") {
                witness.fail("v2 held result"); return;
            }
            witness.sawV2Held = true;
        }
        onAttachmentFinished: witness.fail("v2 unexpected attachment")
        onSnapshotReceived: witness.fail("v2 unexpected snapshot")
        onCancellationFinished: witness.fail("v2 unexpected cancel")
        onStopFinished: witness.fail("v2 unexpected stop")
        onFault: witness.fail("v2 fault")
        onFinished: {
            if (!witness.failed && witness.sawV2Held && reaped && !ready
                    && outcome === "CLOSED" && retirementReceipt !== null
                    && retirementReceipt.ownerId === runtimeIdentity.ownerId
                    && retirementReceipt.epoch === 1
                    && retirementReceipt.submission === "HELD"
                    && retirementReceipt.correlation === null
                    && retirementReceipt.closeOutcome === "UNKNOWN_HOLD"
                    && retirementReceipt.nextTurnAllowed === false && !start(2)) {
                console.info("CHERRY_RUNTIME_V2_HELD_PASS original process and no successor");
                console.info("CHERRY_RUNTIME_PROCESS_PASS v1 held child, idle END, and explicit v2 reaped");
                witness.checkDevelopmentStopRace();
            } else {
                if (!witness.failed) witness.fail("v2 exit evidence");
                Qt.quit();
            }
        }
    }
    Timer { interval: 12000; running:true; onTriggered: { witness.fail("deadline"); Qt.quit(); } }
    Component.onCompleted: Qt.callLater(function() {
        if (!host.start()) witness.fail("start");
    })
}
