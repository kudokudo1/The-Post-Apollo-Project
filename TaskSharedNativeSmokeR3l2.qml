//@ pragma DataDir $BASE/post-apollo-tasks-r3l2-native-smoke
//@ pragma StateDir $BASE/post-apollo-tasks-r3l2-native-smoke
//@ pragma CacheDir $BASE/post-apollo-tasks-r3l2-native-smoke
import QtQuick
import Quickshell
import Quickshell.Io
import "./services/projects" as Projects
import "./services/projects/TaskSqliteSnapshotLifecycleM10z.js" as Lifecycle
import "./widgets/tasks" as Tasks
import "./widgets/hub" as Hub

ShellRoot {
    id: smoke
    readonly property bool armed: String(Quickshell.env("GITHUB_ACTIONS") || "")==="true"
        && String(Quickshell.env("POST_APOLLO_R3K_DISPOSABLE_CI") || "")==="1"
    readonly property string fixturePath: String(Quickshell.env("POST_APOLLO_R3K_FIXTURE") || "")
    property var packet: null
    property var expected: null
    property var flight: Lifecycle.idle()
    property int step: 0
    property bool finished: false
    readonly property string day: "2026-12-12"

    Projects.TaskProjectProcessBridgeR3k {
        id: transport
        fixturePath: smoke.armed ? smoke.fixturePath : ""
    }
    FloatingWindow {
        visible: smoke.armed
        implicitWidth: 1800
        implicitHeight: 650
        Row {
            anchors.fill: parent
            spacing: 4
            Tasks.TaskProjectFolderDraft {
                id: editor
                width: 350; height: parent.height
                persistentHost: smoke.armed ? transport : null
            }
            Tasks.TaskProjectsPane {
                id: projects
                width: 350; height: parent.height
                todoSnapshot: smoke.packet ? smoke.packet.snapshot : null
                todoStore: null
            }
            Tasks.TaskTodayPane {
                id: today
                width: 350; height: parent.height
                todoSnapshot: smoke.packet ? smoke.packet.snapshot : null
            }
            Tasks.TaskPlannerPane {
                id: planner
                width: 350; height: parent.height
                todoSnapshot: smoke.packet ? smoke.packet.snapshot : null
                todoStore: null
                schedulingAllowed: false
            }
            Hub.ApolloHubTodoMini {
                id: hub
                width: 350; height: parent.height
                todoSnapshot: smoke.packet ? smoke.packet.snapshot : null
                todoStore: null
            }
        }
    }
    function stop(reason) {
        if(finished)return
        finished=true
        console.error("R3L2_NATIVE_FAIL "+reason)
        Qt.quit()
    }
    function settle() {
        if(!expected || finished)return
        const outcome=Lifecycle.outcome(flight)
        if(outcome.kind==="waiting" || outcome.kind==="idle")return
        flight=Lifecycle.settle(flight)
        if(outcome.kind!=="response"){stop("PROBE_FAILED");return}
        try {
            const p=JSON.parse(outcome.text)
            if(p.revision!==expected.revision || p.digest!==expected.digest
                || !p.snapshot || p.snapshot.writable!==false
                || !Array.isArray(p.snapshot.items))throw Error("MISMATCH")
            packet=p
            expected=null
        } catch(e){stop("PROBE_MISMATCH")}
    }
    Process {
        id: reader
        stdout: StdioCollector {
            onStreamFinished: {
                smoke.flight=Lifecycle.onStreamFinished(smoke.flight,this.text)
                smoke.settle()
            }
        }
        stderr: StdioCollector {}
        onExited: function(code,exitStatus) {
            smoke.flight=Lifecycle.onExit(smoke.flight,Number(code))
            smoke.settle()
        }
    }
    function observe() {
        if(!editor.receipt || reader.running || expected)return
        expected={revision:editor.receipt.revision,digest:editor.receipt.digest}
        flight=Lifecycle.begin(flight)
        reader.exec(["/usr/bin/python3","-B","-I",
            Quickshell.shellPath("tests/tasks/fixtures/TaskSharedProjectionProbeR3l2.py"),fixturePath])
    }
    function find(rows) {return rows.find(t=>t.id==="t1")}
    Timer {
        interval: 50
        repeat: true
        running: smoke.armed && !smoke.finished
        onTriggered: {
            if(transport.failed || editor.message.startsWith("NOT CONFIRMED")){smoke.stop("EDITOR_FAILED");return}
            if(!editor.canEdit || editor.message!=="SAVED // TEST DATABASE" || !editor.receipt)return
            if(!smoke.packet || smoke.packet.revision!==editor.receipt.revision) {
                smoke.observe()
                return
            }
            if(smoke.packet.digest!==editor.receipt.digest){smoke.stop("REVISION_DIGEST");return}
            // Assign deterministic civil dates after the widgets' startup refresh.
            today.todayKey=smoke.day
            planner.todayKey=smoke.day
            planner.selectDate(smoke.day)
            const n=smoke.find(editor.state.nodes),p=smoke.find(projects.tasks)
            const t=smoke.find(today.projection.rows),a=smoke.find(planner.calendar.agenda),h=smoke.find(hub.entries)
            if(!n || !p || !t || !a || !h)return
            if(projects.writable || hub.writable || planner.schedulingAllowed || hub.total!==3){
                smoke.stop("READ_ONLY_OR_COUNT");return
            }
            const title=smoke.step===0?"Task 1":"Native shared title"
            const done=smoke.step===2
            if([n,p,t,a,h].some(x=>x.title!==title || x.done!==done)
                || hub.remaining!==(done?2:3)
                || today.projection.completedDueToday!==(done?1:0)
                || projects.projects[0].completed!==(done?1:0)
                || smoke.packet.revision!==smoke.step+1){
                smoke.stop("CONSUMER_DIVERGENCE");return
            }
            if(smoke.step===0) {
                smoke.step++
                if(!editor.submit({action:"rename",id:"t1",title:"Native shared title"}))smoke.stop("RENAME_REFUSED")
            } else if(smoke.step===1) {
                smoke.step++
                if(!editor.submit({action:"done",id:"t1"}))smoke.stop("DONE_REFUSED")
            } else {
                smoke.finished=true
                console.log("R3L2_NATIVE_PASS")
                Qt.quit()
            }
        }
    }
    Timer {
        interval: 25000
        running: smoke.armed && !smoke.finished
        onTriggered: smoke.stop("TIMEOUT")
    }
    Component.onCompleted: {
        Quickshell.watchFiles=false
        if(!armed)stop("NOT_ARMED")
    }
}
