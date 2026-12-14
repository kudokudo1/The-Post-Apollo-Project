//@ pragma DataDir $BASE/tasks-production-provider-smoke
import QtQuick
import Quickshell
import "./services/projects" as Projects

ShellRoot {
    id: smoke
    property int step: 0
    property bool finished: false
    property int initialRevision: -1
    function stop(reason) {
        if(finished)return
        finished=true
        console.error("R3P6D_NATIVE_FAIL "+reason)
        Qt.quit()
    }
    Projects.TaskSharedNativeBridgeR3p4 {
        id: bridge
        productionSelected: true
        productionDataDirectory: String(Quickshell.env("POST_APOLLO_R3P6D_DATA")||"")
    }
    FloatingWindow {
        visible: true
        implicitWidth: 320
        implicitHeight: 100
        Text { anchors.centerIn:parent; text:bridge.storageState }
    }
    Timer {
        interval: 50
        repeat: true
        running: !smoke.finished
        onTriggered: {
            if(smoke.step===0){
                if(bridge.productionReviewError!==""){smoke.stop("INSPECTION_REFUSED");return}
                if(!bridge.productionReview)return
                const p=bridge.productionReview.review.identity
                if(bridge.ready || bridge.snapshot.writable || bridge.confirmProductionReview(p,false)
                    || bridge.confirmProductionReview(Object.assign({},p,{revision:p.revision+1}),true)){
                    smoke.stop("UNREVIEWED_ADMISSION");return
                }
                smoke.initialRevision=p.revision
                smoke.step=1
                if(!bridge.confirmProductionReview(p,true)){smoke.stop("CONFIRM_REFUSED");return}
            }else if(smoke.step===1){
                if(bridge.failed){smoke.stop("START_REFUSED");return}
                if(!bridge.ready)return
                if(bridge.revision!==smoke.initialRevision || !bridge.snapshot.writable){
                    smoke.stop("BASELINE");return
                }
                smoke.step=2
                if(!bridge.renameTask("t1","Native installed provider edit")){
                    smoke.stop("WRITE_REFUSED");return
                }
                if(bridge.ready || bridge.snapshot.writable || bridge.renameTask("t1","Must not queue")){
                    smoke.stop("DOUBLE_WRITE");return
                }
            }else if(smoke.step===2){
                if(bridge.failed){smoke.stop("WRITE_FAILED");return}
                if(!bridge.ready)return
                if(bridge.revision!==smoke.initialRevision+1 ||
                    !bridge.snapshot.items.some(t=>t.id==="t1" && t.title==="Native installed provider edit")){
                    smoke.stop("READBACK");return
                }
                smoke.finished=true
                console.log("R3P6D_NATIVE_PASS")
                Qt.quit()
            }
        }
    }
    Timer {interval:30000;running:!smoke.finished;onTriggered:smoke.stop("TIMEOUT")}
    Component.onCompleted: {
        Quickshell.watchFiles=false
        if(String(Quickshell.env("POST_APOLLO_R3P6D_NATIVE_CI")||"")!=="1"
            || bridge.ready || bridge.snapshot.writable || bridge.start()
            || !bridge.inspectProduction())stop("NOT_ARMED")
    }
}
