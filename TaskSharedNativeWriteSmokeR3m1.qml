//@ pragma DataDir $BASE/post-apollo-tasks-r3m1-native-smoke
//@ pragma StateDir $BASE/post-apollo-tasks-r3m1-native-smoke
//@ pragma CacheDir $BASE/post-apollo-tasks-r3m1-native-smoke
import QtQuick
import Quickshell
import "./tests/tasks/fixtures" as Fixture
import "./widgets/tasks" as Tasks
import "./widgets/hub" as Hub

ShellRoot {
    id: smoke
    property int step:0
    property bool finished:false
    Fixture.TaskSharedNativeBridgeR3m1 {
        id: bridge
        fixturePath:String(Quickshell.env("POST_APOLLO_R3M1_FIXTURE") || "")
    }
    FloatingWindow {
        visible:bridge.armed
        implicitWidth:1900
        implicitHeight:650
        Row {
            anchors.fill:parent
            spacing:4
            Hub.ApolloHubTodoMini {
                id: hub
                width:300;height:parent.height
                todoStore:bridge
                todoSnapshot:bridge.snapshot
            }
            Tasks.TaskProjectsPane {
                id: projects
                width:300;height:parent.height
                todoStore:bridge
                todoSnapshot:bridge.snapshot
            }
            Tasks.TaskPlannerSchedulePane {
                id: schedule
                width:300;height:parent.height
                todoStore:bridge.plannerStore
                todoSnapshot:bridge.snapshot
                selectedDate:"2026-12-12"
            }
            Tasks.TaskProjectFolderDraft {
                id: folder
                width:300;height:parent.height
                persistentHost:bridge.folderStore
            }
            Tasks.TaskTodayPane {
                id: today
                width:300;height:parent.height
                todoSnapshot:bridge.snapshot
            }
            Tasks.TaskPlannerPane {
                id: planner
                width:300;height:parent.height
                todoSnapshot:bridge.snapshot
                schedulingAllowed:false
            }
        }
    }
    function stop(reason) {
        if(finished)return
        finished=true
        console.error("R3M1_NATIVE_FAIL "+reason)
        Qt.quit()
    }
    function find(rows,id){return rows.find(x=>x.id===id)}
    Timer {
        interval:50
        repeat:true
        running:bridge.armed && !smoke.finished
        onTriggered:{
            if(smoke.step===7 && bridge.failed) {
                if(bridge.snapshot.writable || bridge.snapshot.state!=="error" || bridge.revision!==7
                    || hub.pendingWriteKind!=="" || hub.writable || projects.writable || schedule.writable || folder.canEdit){
                    smoke.stop("FAILURE_UNLOCKED");return
                }
                smoke.finished=true
                console.log("R3M1_NATIVE_PASS")
                Qt.quit();return
            }
            if(bridge.failed){smoke.stop("HOST_FAILED");return}
            if(!bridge.ready)return
            today.todayKey="2026-12-12"
            planner.todayKey="2026-12-12"
            planner.selectDate("2026-12-12")
            if(smoke.step===0){
                if(bridge.revision!==1 || hub.total!==3 || !hub.writable){smoke.stop("INITIAL");return}
                smoke.step++
                if(!bridge.addTask("Native shared root") || bridge.addTask("Busy duplicate")){
                    smoke.stop("ADMISSION");return
                }
            } else if(smoke.step===1){
                const task=smoke.find(projects.tasks,"t5")
                if(bridge.revision!==2 || !task || task.projectId!==null || hub.total!==4){smoke.stop("CREATE");return}
                projects.chooseProject("p1")
                smoke.step++
                projects.setProject(task)
                if(!projects.pendingWrite){smoke.stop("ASSIGN_NOT_STARTED");return}
            } else if(smoke.step===2){
                const task=smoke.find(hub.entries,"t5")
                if(bridge.revision!==3 || !task || task.projectId!=="p1" || projects.pendingWrite || projects.feedback!=="SAVED"){
                    smoke.stop("ASSIGN");return
                }
                smoke.step++
                schedule.chooseTask(task)
                schedule.saveDate()
                if(!schedule.pendingWrite){smoke.stop("DATE_NOT_STARTED");return}
            } else if(smoke.step===3){
                const task=smoke.find(hub.entries,"t5")
                if(bridge.revision!==4 || !task || task.dueDate!=="2026-12-12"
                    || schedule.pendingWrite || schedule.feedback!=="SAVED // DATE CONFIRMED"
                    || !smoke.find(today.projection.rows,"t5") || !smoke.find(planner.calendar.agenda,"t5")){
                    smoke.stop("DATE");return
                }
                smoke.step++
                hub.toggleDone(task)
                if(hub.pendingWriteKind!=="done" || bridge.snapshot.state!=="saving" || bridge.ready){
                    smoke.stop("HUB_PENDING_NOT_RETAINED");return
                }
            } else if(smoke.step===4){
                const task=smoke.find(hub.entries,"t5")
                if(bridge.revision!==5 || !task || task.done!==true
                    || hub.pendingWriteKind!=="" || hub.remaining!==3
                    || today.projection.completedDueToday!==1){
                    smoke.stop("HUB_COMPLETION_NOT_CONFIRMED");return
                }
                if(!folder.canEdit || !folder.receipt || folder.receipt.revision!==5
                    || !smoke.find(folder.state.nodes,"t5")){smoke.stop("FOLDER_SNAPSHOT");return}
                smoke.step++
                if(!folder.submit({action:"move",id:"t5",target:"b2",zone:"inside"})){
                    smoke.stop("FOLDER_NOT_STARTED");return
                }
            } else if(smoke.step===5){
                const task=smoke.find(folder.state.nodes,"t5")
                if(bridge.revision!==6 || !task || task.parent!=="b2" || folder.busy
                    || folder.receipt.digest!==bridge.digest || hub.total!==4){
                    smoke.stop("FOLDER_READBACK");return
                }
                smoke.step++
                const receipt=bridge.importNoteTasks({ok:true,version:1,noteId:"n2",revision:1,
                    items:[{title:"Native imported task",done:false,occurrence:1}]})
                if(!receipt.ok || bridge.storageState!=="saving"){smoke.stop("NOTES_NOT_STARTED");return}
            } else if(smoke.step===6){
                const task=smoke.find(hub.entries,"t6")
                if(bridge.revision!==7 || !task || task.title!=="Native imported task"
                    || !bridge.imported || bridge.imported.added!==1 || bridge.imported.skipped!==0
                    || hub.total!==5 || folder.receipt.revision!==7
                    || smoke.find(folder.state.nodes,"t6")){
                    smoke.stop("NOTES_READBACK");return
                }
                // A derived group completion must refuse and lock all clients.
                smoke.step++
                hub.toggleDone(smoke.find(hub.entries,"t2"))
                if(hub.pendingWriteKind!=="done" || bridge.snapshot.state!=="saving" || bridge.ready){
                    smoke.stop("GROUP_NOT_STARTED");return
                }
            }
        }
    }
    Timer {interval:25000;running:bridge.armed && !smoke.finished;onTriggered:smoke.stop("TIMEOUT")}
    Component.onCompleted:{
        Quickshell.watchFiles=false
        if(!bridge.start())stop("NOT_ARMED")
    }
}
