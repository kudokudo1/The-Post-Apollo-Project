import QtQuick
import QtQuick.Window
import QtTest
import Quickshell
import "services/github" as Git
import "components" as PA
ShellRoot {
    Git.GitHubMergeQueueProvider {id: queue}
    Git.GitHubPullRequestReviewThreadProvider {id: thread}
    Window {
        id:w; width:340;height:100;visible:true
        property int step:0
        property int stage:0
        property int ticks:0
        readonly property var outcomes:["success","failure","failure","success","failure","success"]
        readonly property var owner:step%2===0?queue:thread
        PA.ActionButton {id:key; anchors.centerIn:parent; width:100; height:32
            label:"REFRESH";repeatArtwork:true;repeatLifecycle:w.owner.refreshLifecycle
            available:w.owner.refreshAvailable
            onClicked: { if(w.owner===queue)queue.refresh("fixture/repo","main");else thread.refresh("fixture/repo",7); }
        }
        TestEvent{id:pointer}
        function check(v,msg){if(!v)throw Error(msg)}
        Timer {interval:120;repeat:true;running:true
            onTriggered:try {
                if(++w.ticks>100)throw Error("timeout");
                if(w.stage===0) {
                    w.check(pointer.mouseClick(key,key.width/2,key.height/2,Qt.LeftButton,Qt.NoModifier,0),"pointer");
                    w.check(w.owner.busy&&w.owner.refreshLifecycle.phase==="running","admitted exact request");
                    w.check(!(w.owner===queue?queue.refresh("fixture/repo","main"):thread.refresh("fixture/repo",7)),"duplicate refused");
                    w.stage=1;return;
                }
                if(w.owner.busy)return;
                let expected=w.outcomes[w.step];
                w.check(w.owner.refreshLifecycle.phase===expected,"settlement "+w.step+" got "+w.owner.refreshLifecycle.phase+" "+w.owner.lastError);
                if(expected==="success")w.check(!w.owner.lastError,"verified result");
                else w.check(w.owner.lastError.length>0,"failure evidence");
                if(++w.step===w.outcomes.length){console.info("GIT_PR_READ_LIFECYCLE_PASS");Qt.exit(0);return;}
                w.stage=0;
            }catch(e){console.error("GIT_PR_READ_LIFECYCLE_FAIL",String(e),e.stack);Qt.exit(1);}
        }
    }
}
