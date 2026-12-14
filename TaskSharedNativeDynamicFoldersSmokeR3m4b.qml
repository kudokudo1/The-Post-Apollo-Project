//@ pragma DataDir $BASE/post-apollo-tasks-r3m4b-folder-smoke
//@ pragma StateDir $BASE/post-apollo-tasks-r3m4b-folder-smoke
//@ pragma CacheDir $BASE/post-apollo-tasks-r3m4b-folder-smoke
import QtQuick
import Quickshell
import "./tests/tasks/fixtures" as Fixture
import "./widgets/tasks" as Tasks

ShellRoot {
    id:smoke
    property int step:0
    property bool finished:false
    property var removedHost:null
    Fixture.TaskSharedNativeBridgeR3m1 {
        id:bridge
        fixturePath:String(Quickshell.env("POST_APOLLO_R3M1_FIXTURE")||"")
    }
    FloatingWindow {
        visible:bridge.armed
        implicitWidth:700;implicitHeight:700
        Tasks.TaskProjectsPane {
            id:projects
            anchors.fill:parent
            todoStore:bridge
            todoSnapshot:bridge.snapshot
            folderPersistentHost:bridge.folderStoreFor(selectedProjectId)
        }
    }
    function locate(item) {
        if(item.objectName==="projectFolderDraft")return item
        for(const child of item.children || []){
            const found=locate(child)
            if(found)return found
        }
        return null
    }
    function stop(reason){
        if(finished)return
        finished=true
        console.error("R3M4B_NATIVE_FAIL "+reason);Qt.quit()
    }
    function has(editor,id){return !!editor.state.nodes.find(n=>n.id===id)}
    Timer {
        interval:50;repeat:true;running:bridge.armed&&!smoke.finished
        onTriggered:{
            if(bridge.failed){smoke.stop("HOST_FAILED");return}
            if(!bridge.ready)return
            const editor=smoke.locate(projects)
            if(!editor){smoke.stop("EDITOR_ABSENT");return}
            if(smoke.step===0){
                if(bridge.revision!==1 || editor.canEdit){smoke.stop("INITIAL");return}
                projects.chooseProject("p1");projects.folderDraftOpen=true
                smoke.step++
            } else if(smoke.step===1){
                if(!editor.canEdit || !editor.receipt)return
                if(editor.receipt.projectId!=="p1" || !smoke.has(editor,"b1")){smoke.stop("P1");return}
                smoke.step++
                if(!bridge.createProject("Destination")){smoke.stop("CREATE_PROJECT");return}
            } else if(smoke.step===2){
                if(bridge.revision!==2){smoke.stop("PROJECT_READBACK");return}
                // Switch before the queued edit can dispatch. It must not
                // be rerouted using the new selected project's identity.
                if(!editor.submit({action:"rename",id:"t1",title:"MUST NOT WRITE"})){
                    smoke.stop("DEFERRED_EDIT");return
                }
                projects.chooseProject("p3")
                smoke.step++
            } else if(smoke.step===3){
                if(!editor.canEdit || !editor.receipt)return
                if(bridge.revision!==2 || editor.receipt.projectId!=="p3" || editor.state.nodes.length!==0){
                    smoke.stop("CROSS_PROJECT_LEAK");return
                }
                smoke.removedHost=editor.persistentHost
                smoke.step++
                if(!editor.submit({action:"create",kind:"folder",parent:null,title:"Destination folder"})){
                    smoke.stop("CREATE_FOLDER");return
                }
            } else if(smoke.step===4){
                if(bridge.revision!==3 || !editor.canEdit || editor.receipt.projectId!=="p3" || !smoke.has(editor,"b3")){
                    smoke.stop("DESTINATION_READBACK");return
                }
                projects.chooseProject("p1");smoke.step++
            } else if(smoke.step===5){
                if(!editor.canEdit || !editor.receipt)return
                if(editor.receipt.projectId!=="p1" || smoke.has(editor,"b3")
                    || editor.state.nodes.find(n=>n.id==="t1").title!=="Task 1"){
                    smoke.stop("SOURCE_ISOLATION");return
                }
                smoke.step++
                if(!bridge.send("PROJECTS","transferSubtree",{id:"b1",projectId:"p3"})){
                    smoke.stop("TRANSFER");return
                }
            } else if(smoke.step===6){
                if(bridge.revision!==4 || smoke.has(editor,"b1")){smoke.stop("SOURCE_TRANSFER");return}
                projects.chooseProject("p3");smoke.step++
            } else if(smoke.step===7){
                if(!editor.canEdit || !editor.receipt)return
                if(editor.receipt.projectId!=="p3" || !smoke.has(editor,"b1") || !smoke.has(editor,"t3")
                    || !smoke.has(editor,"b3")){smoke.stop("DESTINATION_TRANSFER");return}
                smoke.step++
                if(!bridge.send("PROJECTS","deleteProjectToProject",{id:"p3",projectId:"p1",confirmed:true})){
                    smoke.stop("DELETE_PROJECT");return
                }
            } else if(smoke.step===8){
                if(bridge.revision!==5 || smoke.removedHost.admissionReady || editor.canEdit
                    || smoke.removedHost.requestEdit(bridge.revision,bridge.digest,JSON.stringify({action:"rename",id:"b3",title:"WRONG"}))){
                    smoke.stop("REMOVED_PROJECT_WRITABLE");return
                }
                projects.chooseProject("p1");smoke.step++
            } else if(smoke.step===9){
                if(!editor.canEdit || !editor.receipt)return
                if(editor.receipt.projectId!=="p1" || !smoke.has(editor,"b1") || !smoke.has(editor,"b3")){
                    smoke.stop("FINAL");return
                }
                smoke.finished=true;console.log("R3M4B_NATIVE_PASS");Qt.quit()
            }
        }
    }
    Timer {interval:30000;running:bridge.armed&&!smoke.finished;onTriggered:smoke.stop("TIMEOUT")}
    Component.onCompleted:{
        Quickshell.watchFiles=false
        if(!bridge.start())stop("NOT_ARMED")
    }
}
