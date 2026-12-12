import QtQuick
import Quickshell
import Quickshell.Io

// Explicit fixture injection only. Never automatically mounted by TasksW.
Scope {
    id: bridge
    property string fixturePath: ""
    readonly property bool productionActivation: false
    readonly property bool eligible: String(Quickshell.env("POST_APOLLO_R3K_DISPOSABLE_CI") || "") === "1"
    property string session: ""
    property int awaiting: -1
    property int nextId: 1
    property bool failed: false
    property bool started: false
    signal completed(string wire)

    function fail(code) {
        if(failed)return
        failed=true
        awaiting=-1
        session=""
        deadline.stop()
        completed(JSON.stringify({ok:false,error:code}))
        if(host.running)host.running=false
    }
    function requestSnapshot() {
        if(failed || awaiting!==-1)return
        if(!started) {
            if(!eligible || !/^\/[^\n]+\/tasks-r3k-[A-Za-z0-9_-]+\/hierarchy-r3c2\.db$/.test(fixturePath)
                    || fixturePath.includes("/../")){fail("FIXTURE_ONLY");return}
            started=true;awaiting=0;deadline.restart()
            host.exec(["/usr/bin/python3","-B","-I",
                Quickshell.shellPath("tests/tasks/fixtures/TaskProjectProcessHostR3k.py"),fixturePath])
        } else send("snapshot",{})
    }
    function requestEdit(revision,digest,wire) {
        try {
            return send("edit",{revision:revision,digest:digest,command:JSON.parse(wire)})
        } catch(e){return false}
    }
    function send(kind,fields) {
        if(failed || !host.running || !session || awaiting!==-1 || nextId>=2147483647)return false
        const q=Object.assign({protocol:1,session:session,id:nextId,kind:kind},fields)
        const wire=JSON.stringify(q)
        if(wire.length>8192)return false
        awaiting=nextId++
        deadline.restart()
        host.write(wire+"\n")
        return true
    }
    function accept(line) {
        if(failed)return
        try {
            if(awaiting<0 || line.length>65536)throw Error("UNEXPECTED_OUTPUT")
            const r=JSON.parse(line)
            if(r.protocol!==1 || r.id!==awaiting || typeof r.ok!=="boolean"
                    || !/^[0-9a-f]{48}$/.test(r.session)
                    || (awaiting!==0 && r.session!==session))throw Error("INVALID_REPLY")
            if(awaiting===0 && !r.ok)throw Error("START_FAILED")
            if(r.ok && (!r.snapshot || r.snapshot.writeReady!==false))throw Error("INVALID_SNAPSHOT")
            if(!r.ok && r.error!=="EDIT_NOT_CONFIRMED")throw Error("INVALID_REFUSAL")
            session=r.session;awaiting=-1;deadline.stop()
            completed(JSON.stringify({ok:r.ok,snapshot:r.snapshot,error:r.error}))
        } catch(e){fail("INVALID_HOST_REPLY")}
    }
    Timer {
        id: deadline
        interval: 8000
        repeat: false
        onTriggered: bridge.fail("HOST_TIMEOUT")
    }
    Process {
        id: host
        stdinEnabled: true
        stdout: SplitParser {
            splitMarker: "\n"
            onRead: function(line){bridge.accept(line)}
        }
        stderr: StdioCollector {}
        onExited: function(code,exitStatus){bridge.fail("HOST_EXITED")}
    }
}
