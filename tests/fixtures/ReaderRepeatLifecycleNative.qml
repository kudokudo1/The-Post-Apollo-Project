import QtQuick
import QtQuick.Window
import QtTest
import Quickshell
import Quickshell.Io
import "widgets/hub"
import "widgets"
import "services/hub" as Hub
import "services/knowledge" as Knowledge
ShellRoot {
    id:root
    property int step:0
    property int ticks:0
    property var noteSerial:0
    property string oldId:""
    property int oldRevision:0
    property string indexToken:""
    property bool fixtureMutationDone:false
    property int taskStarted:0
    readonly property var notes:Hub.ApolloHubNotesStore
    readonly property var todo:Hub.ApolloHubTodoStore
    readonly property var reader:Knowledge.KnowledgeExecution
    TestEvent{id:pointer}
    Connections{target:root.todo;function onReloadLifecycleChanged(){if(root.todo.reloadLifecycle.phase==="running")root.taskStarted++;}}
    Hub.NotesRecordEditorAdapter{id:records}
    Window {
        visible:true;width:650;height:710
        ApolloHubNotesMini{id:notesMini;anchors.fill:parent;visible:root.step<8;fullNotebookMode:true;notesStore:root.notes;notesSnapshot:root.notes.snapshot}
        PrismKnowledgeReader{id:prism;anchors.fill:parent;visible:root.step>=8&&root.step<15;rules:true}
        ApolloHubTodoMini{id:todoMini;anchors.fill:parent;visible:root.step>=15&&root.step<20;todoStore:root.todo.consumerStore;todoSnapshot:todoMini.todoStore?.snapshot??null;taskScrollbarEnabled:true}
        ApolloHubNotesMini{id:pagedMini;anchors.fill:parent;visible:root.step>=20;fullNotebookMode:true;notesStore:records;notesSnapshot:records.snapshot}
    }
    Process {
        id: mutate
        onExited:(code,status)=>{if(code!==0){root.check(false,"fixture-only corruption failed");return;}root.fixtureMutationDone=true;}
    }
    function corrupt(path) {
        const base=Quickshell.env("PA_REPEAT_FIXTURE_ROOT");
        if (!path.startsWith(base+"/")){check(false,"fixture path containment");return;}
        fixtureMutationDone=false;
        mutate.exec({command:["/usr/bin/python3","-I","-B","-c","import pathlib,sys; pathlib.Path(sys.argv[1]).write_text('{broken fixture JSON')",path]});
    }
    function find(item,name){if(!item)return null;if(item.objectName===name&&item.visible)return item;for(const c of item.children??[]){const a=find(c,name);if(a)return a;}return null;}
    function check(ok,msg){if(!ok){console.error("READER_REPEAT_FAIL",step,msg,notes.reloadLifecycle.phase,prism.indexLifecycle.phase,todo.startupRouteR3p7);Qt.callLater(()=>Qt.exit(1));}return ok;}
    function click(item){if(!item||!item.visible)return false;pointer.mouseClick(item,item.width/2,item.height/2,Qt.LeftButton,Qt.NoModifier,0);return true;}
    function artPhase(button,phase,count){const a=find(button,"repeatLoadingOuroborosArtwork")||find(button,"loadingOuroborosArtwork");return !!a&&a.phase===phase&&a.filledTailCount===count;}
    Timer {interval:70;repeat:true;running:true;onTriggered:{
        if(++root.ticks>450){root.check(false,"timeout");return;}
        const list=root.find(notesMini,"notesListReload"), editor=root.find(notesMini,"notesEditorReload"), index=root.find(prism,"prismKnowledgeIndexRefresh"), task=root.find(todoMini,"todoReload");
        if(root.step===0){
            if(!list?.available)return;
            if(!root.check(notes.reloadLifecycle.phase==="idle"&&root.click(list),"initial actual Notes reload click"))return;
            if(!root.check(notes.reloadLifecycle.phase==="running"&&notes.reloadLifecycle.progress===-1&&list.repeatLifecycle===notes.reloadLifecycle&&root.artPhase(list,"running",0),"admitted exact Notes load unknown progress"))return;
            root.noteSerial=notes.reloadLifecycle.request;root.click(list);
            if(!root.check(notes.reloadLifecycle.request===root.noteSerial,"busy repeat cannot redispatch"))return;
            root.step=1;return;
        }
        if(root.step===1){
            if(notes.reloadLifecycle.phase==="running")return;
            if(!root.check(notes.reloadLifecycle.phase==="success"&&notes.storageState==="empty"&&root.artPhase(list,"success",6),"real absent Notes read confirmed empty"))return;
            if(!root.check(notes.createNote("Fixture note","Synthetic body"),"real synthetic note seed"))return;
            root.step=2;return;
        }
        if(root.step===2){
            if(notes.storageState==="saving")return;
            if(!root.check(notes.storageState==="ready"&&notes.reloadLifecycle.request===root.noteSerial&&notes.reloadLifecycle.phase==="success","save never changes repeat receipt"))return;
            notesMini.openNote(notes.snapshot.items[0]);root.step=3;return;
        }
        if(root.step===3){
            if(!editor?.available||!notesMini.editorOpen)return;
            root.oldId=notesMini.openedId;root.oldRevision=notesMini.openedRevision;
            const title=root.find(notesMini,"notesTitleInput");
            if(!title)return;
            title.text="Unsaved fixture title";
            if(!root.check(notesMini.draftDirty&&root.click(editor),"actual editor reload with unsaved draft"))return;
            if(!root.check(notes.reloadLifecycle.phase==="running"&&notes.reloadLifecycle.request===root.noteSerial+1&&editor.repeatLifecycle===notes.reloadLifecycle,"editor uses same exact owner request"))return;
            root.step=4;return;
        }
        if(root.step===4){
            if(notes.reloadLifecycle.phase==="running")return;
            if(!root.check(notes.reloadLifecycle.phase==="success"&&notesMini.draftDirty&&notesMini.openedId===root.oldId&&notesMini.openedRevision===root.oldRevision,"validated read retains dirty draft identity and revision"))return;
            root.corrupt(notes.storagePath);root.step=5;return;
        }
        if(root.step===5){
            if(!root.fixtureMutationDone||!editor?.available)return;
            if(!root.check(root.click(editor)&&notes.reloadLifecycle.phase==="running","actual retry damaged synthetic source"))return;
            root.step=6;return;
        }
        if(root.step===6){
            if(notes.reloadLifecycle.phase==="running")return;
            if(!root.check(notes.reloadLifecycle.phase==="failure"&&notes.reloadLifecycle.progress===-1&&notesMini.draftDirty&&root.artPhase(editor,"failure",0),"failed exact Notes read is red unknown, draft retained"))return;
            console.info("READER_REPEAT_NOTES_NATIVE_PASS");
            if(!root.check(records.attach(Quickshell.env("PA_REPEAT_RECORD_FIXTURE")),"existing fixture-only paged Notes attach"))return;
            root.step=20;return;
        }
        if(root.step===20){
            if(records.busy)return;
            if(!root.check(records.reloadLifecycle.phase==="success"&&records.snapshot.writable&&records.snapshot.items.length>0,"actual paged Notes load verified"))return;
            pagedMini.openNote(records.snapshot.items[0]);root.step=21;return;
        }
        if(root.step===21){
            if(records.busy||!pagedMini.editorOpen)return;
            pagedMini.beginLinks();root.step=22;return;
        }
        if(root.step===22){
            if(records.busy)return;
            const refresh=root.find(pagedMini,"notesRelationsRefresh");
            if(!root.check(refresh?.available&&records.relationLifecycle.phase==="success","initial exact paged relationship read"))return;
            const old=records.relationLifecycle.request;
            if(!root.check(root.click(refresh)&&records.relationLifecycle.phase==="running"&&records.relationLifecycle.request>old&&refresh.repeatLifecycle===records.relationLifecycle,"actual scoped relationships REFRESH"))return;
            root.step=23;return;
        }
        if(root.step===23){
            if(records.busy)return;
            if(!root.check(records.relationLifecycle.phase==="success"&&records.relationPage.ident===pagedMini.openedId,"actual validated relationship read succeeds"))return;
            console.info("READER_REPEAT_PAGED_RELATIONS_NATIVE_PASS");root.step=8;return;
        }
        if(root.step===8){
            if(!index?.enabled||!reader||reader.busy)return;
            if(!root.check(root.click(index)&&prism.indexLifecycle.phase==="running"&&index.loadingPhase==="running"&&root.artPhase(index,"running",0),"actual Syntagma index click"))return;
            root.indexToken=prism.requestId;
            // Nonmatching owner receipt must be inert.
            prism.settle("soul-reader",root.indexToken,{status:"READY"});
            if(!root.check(prism.indexLifecycle.phase==="running"&&prism.requestId===root.indexToken,"wrong reader ignored"))return;
            root.step=9;return;
        }
        if(root.step===9){
            if(reader.busy||prism.requestId)return;
            if(!root.check(prism.indexLifecycle.phase==="success"&&prism.indexLifecycle.request===root.indexToken&&prism.catalog.length>0&&root.artPhase(index,"success",6),"actual validated local catalog success"))return;
            if(!root.check(root.click(index)&&prism.indexLifecycle.phase==="running","actual retry resets index"))return;
            // Hide immediately while the real owner is still admitted.
            // Its existing deferred launch boundary must cancel and dispose.
            prism.visible=false;
            if(!root.check(prism.indexLifecycle.phase==="cancelled","hidden exact request cancelled"))return;
            root.step=11;return;
        }
        if(root.step===11){
            if(reader.busy)return;
            prism.visible=true;
            root.corrupt(Quickshell.shellPath("services/knowledge/manifest.json"));root.step=12;return;
        }
        if(root.step===12){
            if(!root.fixtureMutationDone||!index?.enabled)return;
            if(!root.check(root.click(index)&&prism.indexLifecycle.phase==="running","actual damaged manifest retry"))return;
            root.step=13;return;
        }
        if(root.step===13){
            if(reader.busy||prism.requestId)return;
            if(!root.check(prism.indexLifecycle.phase==="failure"&&prism.indexLifecycle.progress===-1&&root.artPhase(index,"failure",0),"real invalid/nonzero reader response failure"))return;
            console.info("READER_REPEAT_PRISM_NATIVE_PASS");prism.visible=false;root.step=15;return;
        }
        if(root.step===15){
            if(todo.startupRouteR3p7==="CHECKING"||!task)return;
            if(todo.startupRouteR3p7!=="LEGACY"){
                if(!root.check(!task.available,"protected unavailable Tasks route stays closed"))return;
                if(Quickshell.env("PA_REPEAT_REQUIRE_LEGACY")==="1"){root.check(false,"hosted fixture requires positive legacy startup");return;}
                console.info("READER_REPEAT_TASKS_PROTECTED_HOLD_PASS",todo.startupRouteR3p7);Qt.quit();return;
            }
            if(!task.available)return;
            const before=root.taskStarted;
            if(!root.check(root.click(task)&&root.taskStarted===before+1&&task.repeatLifecycle===todo.reloadLifecycle,"actual legacy Tasks exact read starts"))return;
            root.step=16;return;
        }
        if(root.step===16){
            if(todo.reloadLifecycle.phase==="running")return;
            if(!root.check(todo.reloadLifecycle.phase==="success"&&todo.storageState==="empty"&&root.artPhase(task,"success",6),"actual legacy read confirms empty"))return;
            root.corrupt(todo.storagePath);root.step=17;return;
        }
        if(root.step===17){
            if(!root.fixtureMutationDone||!task.available)return;
            const before=root.taskStarted;
            if(!root.check(root.click(task)&&root.taskStarted===before+1,"actual legacy retry begins"))return;
            root.step=18;return;
        }
        if(root.step===18){
            if(todo.reloadLifecycle.phase==="running")return;
            if(!root.check(todo.reloadLifecycle.phase==="failure"&&todo.reloadLifecycle.progress===-1&&root.artPhase(task,"failure",0),"actual legacy corrupted read failure"))return;
            console.info("READER_REPEAT_TASKS_LEGACY_NATIVE_PASS");Qt.quit();return;
        }
    }}
}
