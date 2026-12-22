import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: store
    readonly property bool busy: !!pending || worker.running
    property var pending: null
    property var rows: []
    property string notice: ""
    signal completed(var request, bool ok)
    function request(action, row = null, expected = null) {
        if (busy || !Quickshell.dataDir) return false;
        pending = action === "load" ? {action} : {action,row,expected};
        worker.running = true;
        return true;
    }
    Process {
        id: worker
        command: ["/usr/bin/python3","-B",Quickshell.shellPath("scripts/media/desktop_gear_store.py")]
        clearEnvironment: true
        environment: ({POST_APOLLO_QS_DATA_DIR:Quickshell.dataDir,HOME:null,XDG_STATE_HOME:null})
        stdinEnabled: true
        onStarted: if (store.pending) write(JSON.stringify(store.pending)+"\n")
        stdout: StdioCollector { id: reply }
        onExited: code => {
            const before=store.pending;
            store.pending=null;
            let result=null;
            try { result=JSON.parse(reply.text); } catch (_) {}
            const ok=code===0 && result?.state==="ok" && Array.isArray(result.rows);
            if (ok) store.rows=result.rows;
            store.notice=ok ? "" : "DESKTOP GEAR WAS NOT CHANGED";
            if (before) store.completed(before,ok);
        }
    }
}
