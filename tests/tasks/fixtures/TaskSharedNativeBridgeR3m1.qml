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
        snapshot=Object.assign({},snapshot,{state:"error",writable:false,error:reason})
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
        snapshot=Object.assign({},snapshot,{state:"saving",writable:false})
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
            if(!p || !Number.isSafeInteger(p.revision) || p.revision<0
                || !/^[0-9a-f]{64}$/.test(p.digest)
                || (awaiting!==0 && (p.revision!==revision+1 || p.digest===digest))
                || !p.snapshot || p.snapshot.writable!==false
                || !["ready","empty"].includes(p.snapshot.state)
                || !Array.isArray(p.snapshot.items) || !Array.isArray(p.snapshot.projects))
                throw Error("INVALID_SNAPSHOT")
            session=r.session;revision=p.revision;digest=p.digest
            awaiting=-1;deadline.stop()
            // The host provides an observation. Only this explicit synthetic
            // admission adapter adds UI write readiness, never the production store.
            snapshot=Object.assign({},p.snapshot,{writable:true})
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
