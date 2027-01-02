import QtQuick
import QtQuick.Window
import QtTest
import Quickshell
import "services/github" as GitHub
import "services/git" as Git
import "components" as PA
ShellRoot {
    GitHub.GitHubProjectsService {id: projects;owner:"fixture"}
    Git.GitChangesService {id: changes;repositoryPath:Qt.resolvedUrl(".").toString().replace("file://","")+"/fixture-repo"}
    Window {
        id:w; width:300;height:80;visible:true
        property int step:0
        property int phase:0
        property int ticks:0
        property string oldHeader:""
        readonly property var life:step===0?projects.projectsLifecycle:step<=2?projects.detailLifecycle:changes.hunkLifecycle
        PA.ActionButton{id:key; anchors.centerIn:parent; width:100;height:32;label:"REFRESH";repeatArtwork:true;repeatLifecycle:w.life
            available:w.step<=2?projects.operationAvailable:!changes.hunkBusy
            onClicked: {
                if(w.step===0)projects.refreshProjects();
                else if(w.step<=2)projects.refreshSelectedProject();
                else changes.loadHunks(w.step===4?"none.txt":"fixture.txt",w.step===4?"staged":"worktree");
            }
        }
        TestEvent{id:pointer}
        function check(v,msg){if(!v)throw Error(msg)}
        Timer{interval:140;repeat:true;running:true
            onTriggered:try {
                if(++w.ticks>120)throw Error("timeout "+w.step+" "+w.phase);
                if(w.phase===0){
                    w.check(pointer.mouseClick(key,key.width/2,key.height/2,Qt.LeftButton,Qt.NoModifier,0),"actual action pointer");
                    w.check(w.life.phase==="running","owner admitted exact operation");w.phase=1;return;
                }
                if(w.step===0){
                    if(projects.busy || projects.detailLifecycle.phase==="idle" || projects.detailLifecycle.phase==="running")return;
                    w.check(projects.projectsLifecycle.phase==="success"&&projects.detailLifecycle.phase==="success"&&projects.selectedNumber()===7&&projects.items.length===0,"real automatic selected map");
                }else{
                    if(w.life.busy)return;
                    let wanted=w.step===1?"failure":"success";
                    w.check(w.life.phase===wanted,"receipt "+w.step+" "+w.life.phase+" "+projects.lastError+" "+changes.lastError);
                    if(w.step===2)w.check(projects.projectView.number===7&&projects.items.length===0,"correct project");
                    if(w.step===3)w.check(changes.hunks.length===1&&changes.hunkHeader.includes("fixture.txt"),"actual isolated git hunk "+changes.hunkHeader+" path "+changes.repositoryPath);
                    if(w.step===4)w.check(changes.hunks.length===0,"valid empty staged diff");
                }
                if(++w.step===5){console.info("GIT_PROJECT_HUNK_LIFECYCLE_PASS");Qt.exit(0);return;}
                w.phase=0;
            }catch(e){console.error("GIT_PROJECT_HUNK_LIFECYCLE_FAIL",String(e),e.stack);Qt.exit(1);}
        }
    }
}
