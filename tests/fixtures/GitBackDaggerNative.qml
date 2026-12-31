import QtQuick
import QtTest
import Quickshell
import "widgets"
import qs.components
ShellRoot{
    id:h
    property int stage:0
    property int ticks:0
    property int returns:0
    TestEvent{id:pointer}
    GitW{id:git;screen:Quickshell.screens[0];menuOpen:true}
    QtObject {
        id:mockIssue
        property bool busy:true
        property string lastError:""
        property string phase:"READY"
        property string operation:""
        signal mutationFinished(bool mutationSucceeded,bool evidenceVerified,string operation,var evidence)
    }
    Window {
        id:issueWindow
        visible:false;width:620;height:400
        GitHubIssueControlView{
            id:issue;anchors.fill:parent;lifecycleService:mockIssue;externallyManagedTarget:true
            repositorySlug:"fixture/repository";issueNumber:7;issueTitle:"Fixture issue"
            onCloseRequested:h.returns++
        }
    }
    function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const c of i.children??[]){const r=find(c,n);if(r)return r;}return null;}
    function click(i){return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    function check(ok,msg){if(!ok){console.error("GIT_BACK_DAGGER_FAIL",stage,msg);Qt.exit(1)}return ok}
    function canonical(button){const glyph=find(button,"backDaggerGlyph"),art=find(button,"backDaggerArtwork");return glyph?.rotation===90&&art?.rotation===0&&button.contentGlowSource===art&&!button.destructive&&Qt.colorEqual(button.contentGlowColor,Colors.red)}
    Timer{interval:300;repeat:true;running:true;onTriggered:{
        if(++h.ticks>150){h.check(false,"timeout");return}
        if(h.stage===0){if(!git.firstOpenControlsFrame)return;git.openHistoryForPath("README.md");h.stage++;return;}
        if(h.stage===1){const back=find(git.contentItem,"gitNavigationBack");if(!back)return;if(!h.check(git.gitView==="history"&&git.gitNavigationStack.length===1&&h.canonical(back),"actual Git history navigation stack and canonical Back"))return;
            h.stage=10;back.grabToImage(img=>{img.saveToFile(Quickshell.env("PA_MANIFEST_OUT")+"/git-back.png");h.stage=11});return;}
        if(h.stage===11){if(!h.check(h.click(find(git.contentItem,"gitNavigationBack"))&&git.gitView==="control"&&!git.gitCanGoBack&&git.menuOpen,"actual Back returns control, does not close Git"))return;git.close();issueWindow.visible=true;h.stage=2;return;}
        if(h.stage===2){const back=find(issueWindow.contentItem,"gitHubIssueBack");if(!back)return;if(!h.check(h.canonical(back)&&!back.available,"actual Issue busy Back unavailable"))return;h.click(back);if(!h.check(h.returns===0,"actual disabled pointer cannot return"))return;mockIssue.busy=false;h.stage++;return;}
        if(h.stage===3){const back=find(issueWindow.contentItem,"gitHubIssueBack");if(!h.check(back.available&&h.click(back)&&h.returns===1,"actual Issue Back emits sole return callback"))return;console.info("GIT_BACK_DAGGER_PASS");Qt.quit();}
    }}
}
