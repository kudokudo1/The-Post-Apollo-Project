import QtQuick
import QtQuick.Window
import QtTest
import Quickshell
import "services/github" as Git
import "widgets" as Views
ShellRoot {
    Git.GitHubAttentionProvider{id:owner;repositories:["fixture/first","fixture/second"]}
    Window{id:w;width:650;height:500;visible:true
        property int step:0
        property int stage:0
        property int ticks:0
        Views.HospitalGitHubAttentionView{id:view;anchors.fill:parent;attentionProvider:owner}
        TestEvent{id:pointer}
        function find(p,name,seen=[]){if(!p||seen.includes(p))return null;seen.push(p);if(p.objectName===name)return p;for(const c of p.children??[]){const hit=find(c,name,seen);if(hit)return hit;}return null;}
        function check(v,msg){if(!v)throw Error(msg)}
        Timer{interval:120;repeat:true;running:true
            onTriggered:try{
                if(++w.ticks>100)throw Error("timeout");
                const b=w.find(view,"hospitalAttentionRefresh");
                if(w.stage===0){
                    w.check(b&&pointer.mouseClick(b,b.width/2,b.height/2,Qt.LeftButton,Qt.NoModifier,0),"real pointer");
                    w.check(owner.busy&&owner.refreshLifecycle.phase==="running","exact receipt admitted");
                    w.check(!owner.refresh(),"duplicate refused");w.stage=1;return;
                }
                if(owner.busy)return;
                const expected=w.step===0?"failure":"success";
                w.check(owner.refreshLifecycle.phase===expected&&owner.repositoryStates.length===2,"actual batch response "+owner.lastError);
                const art=w.find(b,"repeatLoadingOuroborosArtwork");
                w.check(art&&art.filledTailCount===(w.step===0?3:6)&&art.phase===expected,"actual cap partial failure or complete");
                if(++w.step===2){console.info("HOSPITAL_ATTENTION_LIFECYCLE_PASS");Qt.exit(0);return;}w.stage=0;
            }catch(e){console.error("HOSPITAL_ATTENTION_LIFECYCLE_FAIL",String(e),e.stack);Qt.exit(1);}
        }
    }
}
