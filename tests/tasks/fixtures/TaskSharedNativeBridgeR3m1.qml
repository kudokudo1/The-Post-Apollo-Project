import QtQuick
import Quickshell
import Quickshell.Io

// Fixture-only native adapter. No production singleton or launcher.
Scope {
    id: bridge
    property string fixturePath: ""
    readonly property bool armed: String(Quickshell.env("GITHUB_ACTIONS") || "")==="true"
        && String(Quickshell.env("POST_APOLLO_R3M1_DISPOSABLE_CI") || "")==="1"
    readonly property bool productionActivation: false
    property var snapshot: ({state:"loading",writable:false,items:[],projects:[],total:0,remaining:0})
    readonly property string storageState: snapshot.state
    property var folderReceipt: null
    property var imported: null
    property var reviewed: null
    property string pendingReviewMethod: ""
    signal reviewCompleted(var data)
    property int revision: -1
    property string digest: ""
    property string session: ""
    property int awaiting: -1
    property int nextId: 1
    property bool failed: false
    property bool started: false
    readonly property bool ready: !failed && awaiting===-1 && snapshot.writable===true
    function fail(reason) {
        if(failed)return
        failed=true;awaiting=-1;deadline.stop()
        reviewed=null;pendingReviewMethod=""
        snapshot=Object.assign({},snapshot,{state:"error",writable:false,error:reason})
        folderReceipt=null
        folderStore.completed(JSON.stringify({ok:false,error:reason}))
        if(host.running)host.running=false
    }
    function start() {
        if(started || failed)return false
        if(!armed || !/^\/[^\n]+\/tasks-r3l3-[A-Za-z0-9_-]+\/hierarchy-r3c2\.db$/.test(fixturePath)
                || fixturePath.includes("/../")){fail("FIXTURE_ONLY");return false}
        started=true;awaiting=0;deadline.restart()
        host.exec(["/usr/bin/python3","-B","-I",
            Quickshell.shellPath("tests/tasks/fixtures/TaskSharedProcessHostR3m1.py"),fixturePath])
        return true
    }
    function send(surface,method,args) {
        if(!ready || !host.running || nextId>=2147483647)return false
        const q={protocol:1,session:session,id:nextId,surface:surface,method:method,
                 revision:revision,digest:digest,args:args}
        const wire=JSON.stringify(q)
        if(wire.length>65536)return false
        awaiting=nextId++
        imported=null
        reviewed=null
        pendingReviewMethod=surface==="RECOVERY_REVIEW"?method:""
        snapshot=Object.assign({},snapshot,{state:pendingReviewMethod?"loading":"saving",writable:false})
        deadline.restart()
        host.write(wire+"\n")
        return true
    }
    function accept(line) {
        if(failed)return
        try {
            if(awaiting<0 || line.length>2097152)throw Error("UNEXPECTED_OUTPUT")
            const r=JSON.parse(line)
            if(r.protocol!==1 || r.id!==awaiting || typeof r.ok!=="boolean"
                || !/^[0-9a-f]{48}$/.test(r.session)
                || (awaiting!==0 && r.session!==session))throw Error("INVALID_REPLY")
            if(!r.ok){fail("WRITE_NOT_CONFIRMED");return}
            const p=r.packet
            const isReview=pendingReviewMethod!==""
            if(!p || !Number.isSafeInteger(p.revision) || p.revision<0
                || !/^[0-9a-f]{64}$/.test(p.digest)
                || (isReview && (p.revision!==revision || p.digest!==digest))
                || (!isReview && awaiting!==0 && (p.revision!==revision+1 || p.digest===digest))
                || !p.snapshot || p.snapshot.writable!==false
                || !["ready","empty"].includes(p.snapshot.state)
                || !Array.isArray(p.snapshot.items) || !Array.isArray(p.snapshot.projects)
                || !p.folder || p.folder.revision!==p.revision || p.folder.digest!==p.digest
                || p.folder.writeReady!==false || !p.folder.state || !Array.isArray(p.folder.state.nodes)
                || !Number.isInteger(p.folder.undo) || !Number.isInteger(p.folder.redo))
                throw Error("INVALID_SNAPSHOT")
            if(isReview && (!r.review || r.review.method!==pendingReviewMethod
                    || r.review.revision!==revision || r.review.digest!==digest
                    || r.review.scope!=="ALL_LOCAL_TASKS" || r.review.writeReady!==false
                    || !/^[0-9a-f]{64}$/.test(r.review.targetDigest)))throw Error("INVALID_REVIEW")
            if(!isReview && r.review!==undefined)throw Error("UNSOLICITED_REVIEW")
            session=r.session;revision=p.revision;digest=p.digest
            awaiting=-1;pendingReviewMethod="";deadline.stop()
            // The host provides an observation. Only this explicit synthetic
            // admission adapter adds UI write readiness, never the production store.
            folderReceipt=p.folder
            imported=r.imported || null
            snapshot=Object.assign({},p.snapshot,{writable:true})
            if(isReview) {
                reviewed=r.review
                reviewCompleted(reviewed)
            } else folderStore.completed(JSON.stringify({ok:true,snapshot:p.folder}))
        } catch(e){fail("INVALID_REPLY")}
    }
    function addTask(title){return send("HUB","addTask",{title:title})}
    function renameTask(id,title){return send("HUB","renameTask",{id:id,title:title})}
    function setTaskDone(id,done){return send("HUB","setTaskDone",{id:id,done:done})}
    function removeTask(id,confirmed){return send("HUB","removeTask",{id:id,confirmed:confirmed})}
    function createProject(name){return send("PROJECTS","createProject",{name:name})}
    function renameProject(id,name){return send("PROJECTS","renameProject",{id:id,name:name})}
    function deleteProject(id,confirmed){return send("PROJECTS","deleteProject",{id:id,confirmed:confirmed})}
    function assignTaskProject(taskId,projectId){return send("PROJECTS","assignTaskProject",{taskId:taskId,projectId:projectId})}
    function updateTaskDetails(id,priority,description,dueDate){
        return send("PLANNER","updateTaskDetails",{id:id,priority:priority,description:description,dueDate:dueDate})
    }
    function requestRecovery(method) {
        if(!["undoShared","redoShared"].includes(method))return false
        return send("RECOVERY_REVIEW",method,{})
    }
    function confirmRecovery(request) {
        const p=reviewed
        if(!ready || !p || !request || request.surface!=="RECOVERY"
                || request.method!==p.method || request.revision!==revision
                || request.digest!==digest || p.revision!==revision || p.digest!==digest
                || !request.args || request.args.confirmed!==true
                || request.args.targetDigest!==p.targetDigest)return false
        return send("RECOVERY",request.method,{confirmed:true,targetDigest:p.targetDigest})
    }
    function importNoteTasks(batch) {
        return send("NOTES","importNoteTasks",{batch:batch})
            ? {ok:true} : {ok:false,reason:"WRITE_NOT_ADMITTED"}
    }
    property QtObject folderStore: QtObject {
        signal completed(string wire)
        function requestSnapshot() {
            if(bridge.ready && bridge.folderReceipt)
                completed(JSON.stringify({ok:true,snapshot:bridge.folderReceipt}))
        }
        function requestEdit(revision,digest,wire) {
            if(!bridge.ready || revision!==bridge.revision || digest!==bridge.digest)return false
            try{return bridge.send("FOLDER","edit",{command:JSON.parse(wire)})}
            catch(e){return false}
        }
    }
    // Separate named facade for the Planner's add method preserves route attribution.
    property QtObject plannerStore: QtObject {
        function addTask(title){return bridge.send("PLANNER","addTask",{title:title})}
        function updateTaskDetails(id,priority,description,dueDate){return bridge.updateTaskDetails(id,priority,description,dueDate)}
    }
    Timer {id: deadline;interval:8000;repeat:false;onTriggered:bridge.fail("HOST_TIMEOUT")}
    Process {
        id: host
        stdinEnabled:true
        stdout: SplitParser {splitMarker:"\n";onRead:function(line){bridge.accept(line)}}
        stderr: StdioCollector {}
        onExited:function(code,exitStatus){bridge.fail("HOST_EXITED")}
    }
}
