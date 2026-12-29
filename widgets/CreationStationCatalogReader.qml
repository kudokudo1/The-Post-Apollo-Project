import QtQuick
import Quickshell
import Quickshell.Io

// One archive transport for both read-only browsing and explicit color
// preset publication. The Hologram revision-store owner alone writes data.
Item {
    id: reader
    property var snapshot: null
    property string state: "loading"
    property string notice: ""
    property var pending: null
    readonly property bool busy: pending!==null
    signal published(var result, var submitted)
    function read() { return submit({operation:"read"}); }
    function save(request) {
        if (!request || !["save","save-authoring"].includes(request.operation)) return false;
        return submit(request);
    }
    function submit(request) {
        if (busy || worker.running) return false;
        pending=JSON.parse(JSON.stringify(request));
        notice="";
        worker.running=true;
        return true;
    }
    Component.onCompleted: read()
    Process {
        id: worker
        command: ["/usr/bin/python3","-B",Quickshell.shellPath("scripts/hologram/creation_archive.py")]
        stdinEnabled: true
        onStarted: worker.write(JSON.stringify(reader.pending)+"\n")
        stdout: StdioCollector { id: reply }
        onExited: function(code) {
            const submitted=reader.pending;
            reader.pending=null;
            let result=null;
            try { result=JSON.parse(reply.text); } catch (error) {}
            if(code===0 && result?.ok===true && result.snapshot?.ok===true) {
                reader.snapshot=result.snapshot;
                reader.state="ready";
                if(["save","save-authoring"].includes(submitted?.operation)) {
                    reader.notice="SAVED // "+result.published.id+" R"+result.published.revision;
                    reader.published(result,submitted);
                }
                return;
            }
            if(submitted?.operation==="read") { reader.state="unavailable"; reader.snapshot=null; }
            // Never retry a write automatically; refresh separately before
            // choosing another explicit Save if an outcome was uncertain.
            reader.notice=result?.reason ?? "OUTCOME UNKNOWN // REFRESH";
        }
    }
}
