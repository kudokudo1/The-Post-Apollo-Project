import QtQuick
import QtTest
import Quickshell
import Quickshell.Io
import qs.services.publisher
import "widgets/publisher" as P

ShellRoot {
    id:h
    property int stage:0
    property int ticks:0
    property int sectionIndex:0
    readonly property var sections:["media","templates","access","queue","history"]
    readonly property var buttons:["publisherMediaRefresh","publisherTemplateRefresh","publisherAccessRefresh","publisherQueueRefresh","publisherHistoryRefresh"]
    TestEvent{id:pointer}
    PanelWindow {
        id:window
        screen:Quickshell.screens[0]
        implicitWidth:700;implicitHeight:740
        P.PublisherPane{id:pane;anchors.fill:parent;activeSection:"library"}
    }
    Process{id:fixtureWrite;property bool done:false;onExited: code=>{if(code!==0)h.check(false,"synthetic file operation");else done=true}}
    function find(i,n){if(!i)return null;if(i.objectName===n&&i.visible)return i;for(const c of i.children??[]){const r=find(c,n);if(r)return r;}return null}
    function get(n){return find(window.contentItem,n)}
    function click(i){return !!i&&pointer.mouseClick(i,i.width/2,i.height/2,Qt.LeftButton,Qt.NoModifier,0)}
    function check(ok,msg){if(!ok){console.error("PUBLISHER_READ_LIFECYCLE_FAIL",stage,msg);Qt.exit(1)}return ok}
    function syntheticFile(raw){
        fixtureWrite.done=false;
        const script="import os,pathlib,sys; assert os.environ.get('PA_PUBLISHER_READ_FIXTURE')=='isolated'; p=pathlib.Path(sys.argv[1]); root=pathlib.Path(os.environ['XDG_DATA_HOME']).resolve(); assert p.resolve().is_relative_to(root); p.parent.mkdir(parents=True,exist_ok=True); p.write_text(sys.argv[2]) if sys.argv[2] else p.unlink(missing_ok=True)";
        fixtureWrite.exec(["/usr/bin/python3","-B","-c",script,PublisherDraftStore.storagePath,raw])
    }
    Timer{interval:180;repeat:true;running:true;onTriggered:{
        if(++h.ticks>160){h.check(false,"timeout");return}
        const draftButton=get("publisherDraftRefresh");
        if(h.stage===0){if(!draftButton||!PublisherDraftStore.canReload)return;
            if(!h.check(h.click(draftButton)&&PublisherDraftStore.reloadPhase==="running"&&!PublisherDraftStore.reloadFromDisk(),"actual local read blocks duplicate"))return;h.stage++;return}
        if(h.stage===1){if(PublisherDraftStore.reloadPhase==="running")return;
            if(!h.check(draftButton.repeatLifecycle.phase==="success","missing local file is verified empty"))return;h.syntheticFile("{broken");h.stage++;return}
        if(h.stage===2){if(!fixtureWrite.done)return;if(!h.check(h.click(draftButton)&&PublisherDraftStore.reloadPhase==="running","exact corrupt read"))return;h.stage++;return}
        if(h.stage===3){if(PublisherDraftStore.reloadPhase==="running")return;if(!h.check(draftButton.repeatLifecycle.phase==="failure"&&PublisherDraftStore.storageState==="error","validated malformed storage failure"))return;h.syntheticFile("");h.stage++;return}
        if(h.stage===4){if(!fixtureWrite.done)return;if(!h.check(h.click(draftButton),"retry after repaired synthetic source"))return;h.stage++;return}
        if(h.stage===5){if(PublisherDraftStore.reloadPhase==="running")return;if(!h.check(draftButton.repeatLifecycle.phase==="success","retry readback success"))return;pane.activeSection=h.sections[0];h.stage++;return}
        const b=get(h.buttons[h.sectionIndex]);if(!b||!b.available)return;
        if(h.stage===6){if(!h.check(h.click(b)&&b.repeatLifecycle.phase==="running","actual section refresh "+h.sections[h.sectionIndex]))return;h.stage++;return}
        if(h.stage===7){if(b.repeatLifecycle.phase==="running")return;if(!h.check(b.repeatLifecycle.phase==="success","receipt "+h.sections[h.sectionIndex]))return;
            if(++h.sectionIndex===h.sections.length){console.info("PUBLISHER_READ_LIFECYCLE_PASS");Qt.quit();return;}
            pane.activeSection=h.sections[h.sectionIndex];h.stage=6;}
    }}
}
