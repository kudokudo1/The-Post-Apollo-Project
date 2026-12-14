//@ pragma DataDir $BASE/post-apollo-tasks-r3m4c-readmission
//@ pragma StateDir $BASE/post-apollo-tasks-r3m4c-readmission
//@ pragma CacheDir $BASE/post-apollo-tasks-r3m4c-readmission
import QtQuick
import Quickshell
import "./tests/tasks/fixtures" as Fixture
import "./widgets/hub" as Hub

ShellRoot {
    id:smoke
    property int step:0
    property bool finished:false
    property string originalSession:""
    property var observation:null
    readonly property string phase:String(Quickshell.env("POST_APOLLO_R3M4C_PHASE")||"")
    readonly property bool committed:phase==="after_commit"
    Fixture.TaskSharedNativeBridgeR3m1 {
        id:bridge
        fixturePath:String(Quickshell.env("POST_APOLLO_R3M1_FIXTURE")||"")
        fixtureFaultPhase:smoke.phase
    }
    FloatingWindow {
        visible:bridge.armed
        implicitWidth:500;implicitHeight:450
        Hub.ApolloHubTodoMini {
            id:hub
            anchors.fill:parent
            todoStore:bridge
            todoSnapshot:bridge.snapshot
        }
    }
    function stop(reason){
        if(finished)return
        finished=true
        console.error("R3M4C_NATIVE_FAIL "+reason);Qt.quit()
    }
    function find(id){return hub.entries.find(t=>t.id===id)}
    Timer {
        interval:50;repeat:true;running:bridge.armed&&!smoke.finished
        onTriggered:{
            if(smoke.step===0){
                if(bridge.failed){smoke.stop("START");return}
                if(!bridge.ready)return
                smoke.originalSession=bridge.session
                if(bridge.revision!==1 || hub.total!==3 || smoke.find("t1").done){smoke.stop("INITIAL");return}
                smoke.step++
                hub.toggleDone(smoke.find("t1"))
                if(bridge.ready || hub.pendingWriteKind!=="done"){smoke.stop("NOT_PENDING");return}
            } else if(smoke.step===1){
                if(!bridge.reviewAvailable)return
                if(bridge.ready || hub.writable || hub.pendingWriteKind!=="" || bridge.revision!==1
                    || bridge.addTask("MUST NOT WRITE")){smoke.stop("FAILED_NOT_LOCKED");return}
                smoke.step++
                if(!bridge.inspectInterruption()){smoke.stop("INSPECT_NOT_STARTED");return}
            } else if(smoke.step===2){
                if(!bridge.interruptionReport || !bridge.reviewAvailable)return
                const p=bridge.interruptionReport
                const status=smoke.committed?"SUCCESSOR_OBSERVED_UNATTRIBUTED":"BASELINE_OBSERVED"
                const expectedRevision=smoke.committed?2:1
                if(p.status!==status || !p.observed || p.observed.revision!==expectedRevision
                    || p.savedAcknowledged || p.clearDraft || p.replayAuthorized || bridge.ready || hub.writable){
                    // No task content, paths, or full digests in diagnostics.
                    smoke.stop("REVIEW "+JSON.stringify({phase:smoke.phase,expectedStatus:status,
                        actualStatus:p.status,expectedRevision:expectedRevision,
                        observedRevision:p.observed?p.observed.revision:null,
                        savedAcknowledged:p.savedAcknowledged,clearDraft:p.clearDraft,
                        replayAuthorized:p.replayAuthorized,bridgeReady:bridge.ready,hubWritable:hub.writable}))
                    return
                }
                smoke.observation=p.observed
                const wrongIdentity=Object.assign({},p.observed,{digest:"0".repeat(64)})
                if(bridge.readmit(p.observed,false) || bridge.readmit(wrongIdentity,true)){
                    smoke.stop("BAD_CONFIRMATION");return
                }
                smoke.step++
                if(!bridge.readmit(p.observed,true)){smoke.stop("READMISSION");return}
            } else if(smoke.step===3){
                if(bridge.failed){smoke.stop("RESTART_FAILED");return}
                if(!bridge.ready)return
                if(bridge.session===smoke.originalSession || bridge.revision!==smoke.observation.revision
                    || bridge.digest!==smoke.observation.digest || hub.total!==3
                    || smoke.find("t1").done!==smoke.committed || hub.pendingWriteKind!==""){
                    smoke.stop("RESTART_STATE");return
                }
                smoke.step++
                if(!bridge.addTask("New explicit edit")){smoke.stop("NEW_EDIT");return}
            } else if(smoke.step===4){
                if(bridge.failed){smoke.stop("NEW_EDIT_FAILED");return}
                if(!bridge.ready)return
                if(bridge.revision!==smoke.observation.revision+1 || hub.total!==4
                    || smoke.find("t1").done!==smoke.committed || smoke.find("t5").title!=="New explicit edit"){
                    smoke.stop("REPLAY_OR_READBACK");return
                }
                smoke.finished=true;console.log("R3M4C_NATIVE_PASS");Qt.quit()
            }
        }
    }
    Timer {interval:30000;running:bridge.armed&&!smoke.finished;onTriggered:smoke.stop("TIMEOUT")}
    Component.onCompleted:{
        Quickshell.watchFiles=false
        if(!bridge.start())stop("NOT_ARMED")
    }
}
