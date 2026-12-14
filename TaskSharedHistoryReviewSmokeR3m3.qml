//@ pragma DataDir $BASE/post-apollo-tasks-r3m3-history-smoke
//@ pragma StateDir $BASE/post-apollo-tasks-r3m3-history-smoke
//@ pragma CacheDir $BASE/post-apollo-tasks-r3m3-history-smoke
import QtQuick
import Quickshell
import "./tests/tasks/fixtures" as Fixture

ShellRoot {
    id:smoke
    readonly property bool armed:String(Quickshell.env("GITHUB_ACTIONS")||"")==="true"
        && String(Quickshell.env("POST_APOLLO_R3M3_DISPOSABLE_CI")||"")==="1"
    property var packet:null
    property int requests:0
    property int confirmations:0
    FloatingWindow {
        visible:smoke.armed
        implicitWidth:580;implicitHeight:420
        Fixture.TaskSharedHistoryReviewR3m3 {
            id:review
            width:parent.width
            available:smoke.armed
            onReviewRequested:function(method){
                smoke.requests++
                if(method!==smoke.packet.method || !review.accept(smoke.packet))smoke.fail("REVIEW")
            }
            onConfirmRequested:function(request){
                smoke.confirmations++
                console.log("R3M3_REQUEST "+JSON.stringify(request))
            }
        }
    }
    function fail(reason){console.error("R3M3_FAIL "+reason);Qt.quit()}
    Component.onCompleted:{
        Quickshell.watchFiles=false
        if(!armed){fail("NOT_ARMED");return}
        Qt.callLater(function(){
            try{
                packet=JSON.parse(String(Quickshell.env("POST_APOLLO_R3M3_PREVIEW")||""))
                review.currentRevision=packet.revision;review.currentDigest=packet.digest
                if(review.confirm() || !review.request(packet.method) || !review.canConfirm
                        || review.reviewed.changes.length===0){fail("INITIAL");return}
                review.currentRevision++
                if(review.canConfirm || review.confirm() || review.accept(packet)){fail("STALE");return}
                review.currentRevision=packet.revision
                if(!review.request(packet.method)){fail("REVIEW_AGAIN");return}
                review.reset()
                if(review.confirm()){fail("CANCEL");return}
                if(!review.request(packet.method) || !review.confirm() || review.confirm()
                        || requests!==3 || confirmations!==1){fail("CONFIRM");return}
                console.log("R3M3_NATIVE_PASS");Qt.quit()
            }catch(e){fail("EXCEPTION "+e)}
        })
    }
}
