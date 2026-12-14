import QtQuick
import Quickshell
import Quickshell.Io
import "TaskSqliteSnapshotLifecycleM10z.js" as Lifecycle

// One-shot route decision. Until both child exit and stdout completion
// prove a positive LEGACY result, the legacy writer must remain closed.
// This component grants no production write authority and is not mounted yet.
Scope {
    id: gate
    required property string dataDirectory
    readonly property string route: state.route
    readonly property bool legacyAllowed: route === "LEGACY"
    readonly property bool productionSelected: route === "SQLITE"
    readonly property bool settled: route !== "CHECKING"
    QtObject {
        id: state
        property string route: "CHECKING"
        property var flight: Lifecycle.idle()
    }
    function settleProbe() {
        if(settled)return
        const result=Lifecycle.outcome(state.flight)
        if(result.kind==="idle" || result.kind==="waiting")return
        state.flight=Lifecycle.settle(state.flight)
        deadline.stop()
        if(result.kind==="response" && result.text.length<=256) {
            try {
                const value=JSON.parse(result.text)
                if(value && Object.keys(value).sort().join(",")==="format,route"
                    && value.format===1 && ["LEGACY","SQLITE","BLOCKED"].includes(value.route)) {
                    state.route=value.route
                    return
                }
            }catch(e){}
        }
        state.route="BLOCKED"
    }
    Component.onCompleted: {
        if(!dataDirectory || !dataDirectory.startsWith("/")){
            state.route="BLOCKED"
            return
        }
        state.flight=Lifecycle.begin(state.flight)
        deadline.start()
        probe.exec(["/usr/bin/python3","-B","-I",
            Quickshell.shellPath("services/projects/TaskProductionStartupProbe.py"),dataDirectory])
    }
    Timer {
        id: deadline
        interval: 5000
        repeat: false
        onTriggered: {
            state.flight=Lifecycle.cancel(state.flight)
            state.route="BLOCKED"
            if(probe.running)probe.running=false
        }
    }
    Process {
        id: probe
        stdout: StdioCollector {
            onStreamFinished: {
                state.flight=Lifecycle.onStreamFinished(state.flight,this.text)
                gate.settleProbe()
            }
        }
        stderr: StdioCollector {}
        onExited:function(code,exitStatus){
            state.flight=Lifecycle.onExit(state.flight,Number(code))
            gate.settleProbe()
        }
    }
}
