import QtQuick
import Quickshell
import Quickshell.Io

// One flight; no polling, no retry. Join child exit and stdout completion.
Scope {
    id: gate
    property string dataDirectory: ""
    property bool busy: false
    property int serial: 0
    property string token: ""
    property string operation: ""
    property string frame: ""
    property string response: ""
    property bool exited: false
    property bool streamed: false
    property bool timedOut: false
    property int exitCode: -1
    signal completed(string operation,var data,string error)

    function request(op,expected,source) {
        if (busy || worker.running || serial>=2147483647 || dataDirectory==="") return false;
        token=String(++serial);
        operation=op;
        frame=JSON.stringify({id:token,op:op,expected:expected,source:source})+"\n";
        if (frame.length>8*1024*1024) {frame="";return false;}
        busy=true;exited=false;streamed=false;timedOut=false;response="";exitCode=-1;
        deadline.restart();
        worker.exec({command:["/usr/bin/python3","-I","-B",
            Quickshell.shellPath("scripts/notes/json_writer_authority.py"),dataDirectory]});
        return true;
    }
    function settle() {
        if (!busy || !exited || !streamed) return;
        deadline.stop();
        const op=operation;
        let data=null, error="RESULT_NOT_CONFIRMED";
        if (!timedOut && exitCode===0 && response.length<=8*1024*1024) {
            try {
                const r=JSON.parse(response);
                if (r && r.id===token && r.op===op && typeof r.ok==="boolean") {
                    if (r.ok===true && r.error==="" && r.data && typeof r.data.sourceHash==="string" &&
                            /^(ABSENT|[0-9a-f]{64})$/.test(r.data.sourceHash) &&
                            (op==="save" ? r.data.sourceHash!=="ABSENT" :
                             (r.data.source===null && r.data.sourceHash==="ABSENT") ||
                             (typeof r.data.source==="string" && r.data.sourceHash!=="ABSENT"))) {
                        data=r.data;error="";
                    } else if (r.ok===false && r.data===null && /^[A-Z0-9_]{1,80}$/.test(r.error)) error=r.error;
                }
            } catch(e) {}
        }
        frame="";response="";busy=false;operation="";
        completed(op,data,error);
    }
    Timer {
        id: deadline
        interval: 15000
        repeat: false
        onTriggered: {
            gate.timedOut=true;gate.frame="";
            if (worker.running) worker.running=false;
            // Do not start another child until both callbacks have drained.
        }
    }
    Process {
        id: worker
        stdinEnabled: true
        onStarted: {
            if (gate.timedOut) {worker.running=false;return;}
            worker.write(gate.frame);gate.frame="";
        }
        stdout: StdioCollector {
            onStreamFinished: {
                if (!gate.busy) return;
                gate.response=String(text||"");gate.streamed=true;gate.settle();
            }
        }
        stderr: StdioCollector {}
        onExited: function(code,status) {
            if (!gate.busy) return;
            gate.exitCode=Number(code);gate.exited=true;gate.settle();
        }
    }
}
