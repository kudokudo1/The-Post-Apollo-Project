//@ pragma DataDir $BASE/post-apollo-tasks-r3m3b-recovery-smoke
//@ pragma StateDir $BASE/post-apollo-tasks-r3m3b-recovery-smoke
//@ pragma CacheDir $BASE/post-apollo-tasks-r3m3b-recovery-smoke
import QtQuick
import Quickshell
import "./tests/tasks/fixtures" as Fixture
import "./widgets/hub" as Hub

ShellRoot {
    id: smoke
    property int step:0
    property bool finished:false
    property var stale:null
    property QtObject noteSource: QtObject {
        readonly property bool pagedNotebook:false
        readonly property bool asyncNotebook:false
        readonly property bool attachmentBusy:false
        readonly property bool attachmentActivationReady:false
        readonly property bool attachmentRecoveryReady:false
        readonly property bool attachmentImportReady:false
        readonly property int maxBodyLength:65536
        readonly property var detail:({id:"n2",revision:1,title:"Saved checklist",
            body:"- [ ] Native imported task\n- [x] Native imported task",
            folderId:null,favorite:false,tags:[],links:[]})
        function getNote(id){return id==="n2"?detail:null}
    }
    Fixture.TaskSharedNativeBridgeR3m1 {
        id: bridge
        fixturePath:String(Quickshell.env("POST_APOLLO_R3M1_FIXTURE")||"")
        onReviewCompleted:function(data){
            Qt.callLater(function(){
                if(!smoke.finished && !review.accept(data))smoke.stop("REVIEW_REFUSED")
            })
        }
    }
    FloatingWindow {
        visible:bridge.armed
        implicitWidth:1450;implicitHeight:750
        Row {
            anchors.fill:parent;spacing:8
            Hub.ApolloHubNotesMini {
                id: notes
                width:650;height:parent.height
                fullNotebookMode:true
                notesStore:smoke.noteSource
                notesSnapshot:({state:"ready",writable:true,items:[],folders:[],total:1})
                todoStore:bridge
            }
            Hub.ApolloHubTodoMini {
                id: hub
                width:360;height:parent.height
                todoStore:bridge
                todoSnapshot:bridge.snapshot
            }
            Fixture.TaskSharedHistoryReviewR3m3 {
                id:review
                width:410
                currentRevision:bridge.revision
                currentDigest:bridge.digest
                available:bridge.ready
                onReviewRequested:function(method){
                    if(!bridge.requestRecovery(method))smoke.stop("REVIEW_NOT_STARTED")
                }
                onConfirmRequested:function(request){
                    if(!bridge.confirmRecovery(request))smoke.stop("RESTORE_NOT_STARTED")
                }
            }
        }
    }
    function stop(reason){
        if(finished)return
        finished=true
        console.error("R3M3B_NATIVE_FAIL "+reason);Qt.quit()
    }
    function find(id){return hub.entries.find(t=>t.id===id)}
    Timer {
        interval:50;repeat:true;running:bridge.armed&&!smoke.finished
        onTriggered:{
            if(bridge.failed){smoke.stop("HOST_FAILED");return}
            if(!bridge.ready)return
            if(smoke.step===0){
                if(bridge.revision!==1 || hub.total!==3){smoke.stop("INITIAL");return}
                notes.openNote({id:"n2"})
                if(!notes.editorOpen || notes.openedRevision!==1 || notes.draftDirty || !notes.taskTransferReady){
                    smoke.stop("NOTE_NOT_READY");return
                }
                // Invoke the real Notes CREATE TASKS handler, not the bridge directly.
                smoke.step++
                notes.createTasksFromNote()
                if(!notes.pendingTaskTransfer || notes.taskTransferFeedback!=="CREATING TASKS..."
                        || bridge.storageState!=="saving"){smoke.stop("NOTE_NOT_PENDING");return}
                notes.createTasksFromNote()
                if(bridge.nextId!==2){smoke.stop("DUPLICATE_ADMISSION");return}
            } else if(smoke.step===1){
                if(bridge.revision!==2 || hub.total!==5 || !smoke.find("t5") || !smoke.find("t6")
                        || smoke.find("t5").done || !smoke.find("t6").done || notes.pendingTaskTransfer!==null
                        || notes.taskTransferFeedback!=="TASKS CREATED" || notes.draftDirty){
                    smoke.stop("NOTE_READBACK");return
                }
                smoke.step++
                if(!review.request("undoShared")){smoke.stop("UNDO_REVIEW");return}
            } else if(smoke.step===2){
                if(!review.reviewed)return
                if(bridge.revision!==2 || hub.total!==5 || review.reviewed.before.tasks!==5
                        || review.reviewed.after.tasks!==3 || !review.canConfirm){
                    smoke.stop("UNDO_PREVIEW");return
                }
                smoke.step++
                if(!review.confirm() || review.confirm()){smoke.stop("UNDO_CONFIRM");return}
            } else if(smoke.step===3){
                if(bridge.revision!==3 || hub.total!==3 || smoke.find("t5") || review.canConfirm){
                    smoke.stop("UNDO_READBACK");return
                }
                smoke.step++
                if(!review.request("redoShared")){smoke.stop("REDO_REVIEW");return}
            } else if(smoke.step===4){
                if(!review.reviewed)return
                if(bridge.revision!==3 || review.reviewed.before.tasks!==3 || review.reviewed.after.tasks!==5){
                    smoke.stop("REDO_PREVIEW");return
                }
                smoke.step++
                if(!review.confirm()){smoke.stop("REDO_CONFIRM");return}
            } else if(smoke.step===5){
                if(bridge.revision!==4 || hub.total!==5 || !smoke.find("t6") || !smoke.find("t6").done){
                    smoke.stop("REDO_READBACK");return
                }
                smoke.step++
                if(!review.request("undoShared")){smoke.stop("STALE_REVIEW");return}
            } else if(smoke.step===6){
                if(!review.reviewed)return
                const p=review.reviewed
                smoke.stale={surface:"RECOVERY",method:p.method,revision:p.revision,digest:p.digest,
                            args:{confirmed:true,targetDigest:p.targetDigest}}
                smoke.step++
                if(!bridge.addTask("Competing native task") || bridge.confirmRecovery(smoke.stale)){
                    smoke.stop("BUSY_REVIEW");return
                }
            } else if(smoke.step===7){
                if(bridge.revision!==5 || hub.total!==6 || review.canConfirm || bridge.confirmRecovery(smoke.stale)
                        || notes.draftDirty || notes.openedRevision!==1 || bridge.reviewed!==null){
                    smoke.stop("STALE_REVIEW_ACCEPTED");return
                }
                smoke.finished=true
                console.log("R3M3B_NATIVE_PASS")
                Qt.quit()
            }
        }
    }
    Timer {interval:30000;running:bridge.armed&&!smoke.finished;onTriggered:smoke.stop("TIMEOUT")}
    Component.onCompleted:{
        Quickshell.watchFiles=false
        if(!bridge.start())stop("NOT_ARMED")
    }
}
