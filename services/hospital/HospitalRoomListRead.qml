import QtQuick
import Quickshell
import Quickshell.Io
import qs.components

// The existing room owner supplies its existing fixed read command. This
// component settles its array receipt only after all three terminal events.
// No writer, permission grant, read retry or external action is owned here.
Scope {
    id: root
    readonly property alias lifecycle: life
    readonly property bool busy: life.busy
    readonly property bool available: !busy && !reader.running
    property string scope: ""
    property bool exitSeen: false
    property bool stdoutSeen: false
    property bool stderrSeen: false
    property int exitCode: -1
    property string output: ""
    property string error: ""
    property var validateRows: null
    signal settled(string scope, bool success, var rows, string error)
    RepeatOperationLifecycle { id: life }

    function read(room, command) {
        if (!room || !available) return false;
        const exact=life.begin(room);
        if (!exact) return false;
        scope=room;
        exitSeen=false; stdoutSeen=false; stderrSeen=false;
        exitCode=-1; output=""; error="";
        try{reader.exec(command);}
        catch(e){
            const detail="PX ROOM READ START // "+String(e);
            life.complete(exact,"failure");
            settled(exact.scope,false,[],detail);
            return false;
        }
        return true;
    }
    function finish() {
        const exact=life.ticket;
        if (!exact || !exitSeen || !stdoutSeen || !stderrSeen)return;
        let rows=[];
        let detail=String(error).trim();
        if (!detail && exitCode!==0) detail="PX ROOM READ EXIT "+exitCode;
        if (!detail) {
            try {
                rows=JSON.parse(String(output));
                if (!Array.isArray(rows))throw Error("EXPECTED ARRAY");
                if(typeof validateRows==="function")rows=validateRows(rows,exact.scope);
                if(!Array.isArray(rows))throw Error("VALIDATED ARRAY REQUIRED");
            }catch(e){detail="PX ROOM READ RESPONSE // "+String(e);}
        }
        life.complete(exact,detail?"failure":"success");
        settled(exact.scope,!detail,detail?[]:rows,detail);
    }
    Process {
        id: reader
        stdout: StdioCollector{onStreamFinished:{root.output=text;root.stdoutSeen=true;root.finish();}}
        stderr: StdioCollector{onStreamFinished:{root.error=text;root.stderrSeen=true;root.finish();}}
        onExited:function(code,status){root.exitCode=Number(status)===0?Number(code):-1; root.exitSeen=true;root.finish();}
    }
}
