//@ pragma DataDir $BASE/tasks-production-singleton-smoke
import QtQuick
import Quickshell
import qs.services.hub as Hub
import "./widgets/tasks" as Tasks

// Disposable installed-host qualification only. Never mounted by shell.qml.
ShellRoot {
    id: smoke
    readonly property string expected:String(Quickshell.env("POST_APOLLO_R3P7_EXPECT")||"")
    readonly property var store:Hub.ApolloHubTodoStore
    readonly property var bridge:store.sqliteProviderR3p4b
    property bool finished:false
    property int step:0
    property int initialRevision:-1

    function stop(reason){
        if(finished)return
        finished=true
        console.error("R3P7_NATIVE_FAIL "+reason)
        Qt.quit()
    }
    function pass(){
        if(finished)return
        finished=true
        console.log("R3P7_DATA_DIR|"+Quickshell.dataDir)
        console.log("R3P7_NATIVE_PASS "+expected)
        Qt.quit()
    }
    function find(item,name){
        if(!item)return null
        if(item.objectName===name)return item
        for(const child of item.children||[]){
            const found=find(child,name)
            if(found)return found
        }
        return null
    }
    FloatingWindow {
        visible:true
        implicitWidth:460
        implicitHeight:540
        Tasks.TaskProductionReviewPane {
            id:review
            anchors.fill:parent
            startupRoute:smoke.store.startupRouteR3p7
            provider:smoke.bridge
        }
    }
    Timer {
        interval:50;repeat:true;running:!smoke.finished
        onTriggered:{
            if(smoke.store.startupRouteR3p7==="CHECKING"){
                if(smoke.store.legacyAllowedR3p7 || smoke.store.snapshot.writable)
                    smoke.stop("PREMATURE_LEGACY")
                return
            }
            if(smoke.store.startupRouteR3p7!==smoke.expected){
                smoke.stop("WRONG_ROUTE "+smoke.store.startupRouteR3p7);return
            }
            if(smoke.expected==="LEGACY"){
                if(!smoke.store.legacyAllowedR3p7 || smoke.bridge!==null
                        || smoke.store.consumerStore!==smoke.store){
                    smoke.stop("LEGACY_ROUTE");return
                }
                if(smoke.store.storageState==="loading")return
                if(!smoke.store.snapshot.writable || smoke.store.storageState!=="empty"){
                    smoke.stop("LEGACY_LOAD");return
                }
                smoke.pass();return
            }
            if(smoke.store.legacyAllowedR3p7 || smoke.store.consumerStore===smoke.store){
                smoke.stop("LEGACY_FALLBACK");return
            }
            if(smoke.expected==="BLOCKED"){
                if(smoke.bridge!==null || smoke.store.snapshot.writable || review.canInspect || review.canConfirm
                        || smoke.store.consumerStore.addTask("MUST NOT WRITE")
                        || smoke.store.consumerStore.folderStoreFor("p1").admissionReady){
                    smoke.stop("BLOCKED_ADMISSION");return
                }
                smoke.pass();return
            }
            const bridge=smoke.bridge
            if(!bridge || smoke.store.consumerStore!==bridge){
                smoke.stop("PROVIDER_ROUTE");return
            }
            if(smoke.step===0){
                if(bridge.started || bridge.ready || smoke.store.snapshot.writable
                    || bridge.start() || Hub.ApolloHubTodoStore.addTask("MUST NOT WRITE")){
                    smoke.stop("UNREVIEWED_ADMISSION");return
                }
                const button=smoke.find(review,"productionInspect")
                if(!button){smoke.stop("INSPECT_BUTTON");return}
                // The visible production pane must inspect automatically.
                smoke.step=1
            }else if(smoke.step===1){
                if(bridge.productionReviewError!==""){smoke.stop("INSPECTION_REFUSED");return}
                if(!review.identity)return
                if(!review.readOnlyPreview || review.readOnlyPreview.writable !== false
                        || review.readOnlyPreview.total < 1 || review.readOnlyPreview.items.length < 1
                        || !review.autoInspectedThisOpen || bridge.started || bridge.ready || smoke.store.snapshot.writable){
                    smoke.stop("AUTO_INSPECTION_ADMISSION");return
                }
                const p=review.identity
                if(bridge.ready || smoke.store.snapshot.writable || !review.canConfirm
                    || bridge.confirmProductionReview(p,false)
                    || bridge.confirmProductionReview(Object.assign({},p,{revision:p.revision+1}),true)){
                    smoke.stop("REVIEW_GATE");return
                }
                const button=smoke.find(review,"productionConfirm")
                if(!button){smoke.stop("CONFIRM_BUTTON");return}
                smoke.initialRevision=p.revision
                smoke.step=2
                button.leftClicked(null)
            }else if(smoke.step===2){
                if(bridge.failed){smoke.stop("START_REFUSED");return}
                if(!bridge.ready)return
                if(!smoke.store.snapshot.writable || bridge.revision!==smoke.initialRevision){
                    smoke.stop("BASELINE");return
                }
                smoke.step=3
                if(!smoke.store.consumerStore.renameTask("t1","Native singleton edit")){
                    smoke.stop("WRITE_REFUSED");return
                }
            }else if(smoke.step===3){
                if(bridge.failed){smoke.stop("WRITE_FAILED");return}
                if(!bridge.ready)return
                if(bridge.revision!==smoke.initialRevision+1 || !smoke.store.snapshot.items.some(
                    t=>t.id==="t1" && t.title==="Native singleton edit")){
                    smoke.stop("READBACK");return
                }
                smoke.pass()
            }
        }
    }
    Timer {interval:30000;running:!smoke.finished;onTriggered:smoke.stop("TIMEOUT")}
    Component.onCompleted:{
        Quickshell.watchFiles=false
        const prefix=String(Quickshell.env("POST_APOLLO_R3P7_ROOT")||"")
        if(String(Quickshell.env("POST_APOLLO_R3P7_NATIVE_CI")||"")!=="1"
            || !prefix.startsWith("/tmp/tasks-production-ci-")
            || !Quickshell.dataDir.startsWith(prefix+"/")
            || !["LEGACY","BLOCKED","SQLITE"].includes(expected))
            stop("NOT_ARMED")
    }
}
