import QtQuick
import QtQuick.Window
import QtTest
import Quickshell
import "services/github" as GitHub
import "widgets" as Views
import "components" as PA
ShellRoot {
    GitHub.GitHubService{id:owner;originUrl:"https://github.com/fixture/repo"}
    Window {
        id:w;width:600;height:510;visible:true
        property int step:0
        property int stage:0
        property int ticks:0
        readonly property var life:step<3?owner.refreshLifecycle:owner.inspectorLifecycle
        PA.ActionButton{id:key;x:0;y:0;width:100;height:30
            label:"REFRESH";repeatArtwork:true;repeatLifecycle:owner.refreshLifecycle
            available:owner.refreshAvailable;onClicked:owner.refresh()
        }
        Views.RunInspectorDrawer{id:drawer;y:34;width:w.width;height:w.height-34;visible:w.step>=3
            githubService:owner;runSummary:({databaseId:7,status:"completed",conclusion:"success"})
        }
        TestEvent{id:pointer}
        function find(p,name,seen=[]){if(!p||seen.includes(p))return null;seen.push(p);if(p.objectName===name)return p;for(const c of p.children??[]){const hit=find(c,name,seen);if(hit)return hit;}return null;}
        function check(v,msg){if(!v)throw Error(msg)}
        Timer{interval:120;repeat:true;running:true
            onTriggered:try{
                if(++w.ticks>120)throw Error("timeout "+w.step);
                if(w.stage===0){
                    const btn=w.step<3?key:w.find(drawer,"gitRunInspectorRefresh");
                    w.check(btn&&pointer.mouseClick(btn,btn.width/2,btn.height/2,Qt.LeftButton,Qt.NoModifier,0),"actual pointer");
                    w.check(w.life.phase==="running","admitted read");
                    if(w.step<3)owner.refresh();else owner.inspectRun("9");
                    w.stage=1;return;
                }
                if(w.life.busy)return;
                const expected=w.step===1||w.step===4?"failure":"success";
                w.check(w.life.phase===expected,"receipt "+w.step+" "+w.life.phase+" "+owner.lastError+" "+owner.inspectorError);
                if(w.step<3&&expected==="success")w.check(owner.available&&owner.workflowCount===0&&owner.runCount===0,"validated empty arrays");
                if(w.step>=3&&expected==="success")w.check(owner.inspectedRun.databaseId===7&&owner.inspectorLogText==="fixture log\n","exact run metadata + logs");
                if(w.step>=3){const art=w.find(drawer,"repeatLoadingOuroborosArtwork");w.check(art&&art.phase===expected,"mounted drawer state");}
                if(++w.step===6){console.info("GIT_WORKFLOW_INSPECTOR_LIFECYCLE_PASS");Qt.exit(0);return;}
                w.stage=0;
            }catch(e){console.error("GIT_WORKFLOW_INSPECTOR_LIFECYCLE_FAIL",String(e),e.stack);Qt.exit(1);}
        }
    }
}
