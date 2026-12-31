import QtQuick
import Quickshell
import Quickshell.Io

// One historical checkpoint in memory at a time. A pinned receipt prevents
// racing edits from changing what an already-started export means.
Item{
    id:root
    property var pending:null
    property bool ready:false
    readonly property bool busy:pending!==null
    signal received(var result)
    signal refused(string reason)
    function request(receipt,index){
        if(busy||receipt?.version!==2||!receipt.sessionId||!Number.isSafeInteger(index)||index<0||index>=receipt.frameCount)return false;
        idle.stop();pending={operation:"timelapse-frame",receipt:receipt,index:index};
        if(worker.running&&ready)send();else worker.running=true;
        return true;
    }
    function send(){if(!pending)return;deadline.restart();worker.write(JSON.stringify(pending)+"\n");}
    function retire(){pending=null;deadline.stop();idle.stop();ready=false;worker.running=false;}
    function response(line){
        if(!pending)return;
        deadline.stop();pending=null;let reply=null;try{reply=JSON.parse(line);}catch(e){}
        if(reply?.ok&&reply.record?.frames?.length===1&&typeof reply.headSha256==="string"&&typeof reply.previousSha256==="string")received(reply);
        else refused(reply?.reason??"TIMELAPSE FRAME READ REFUSED");
        if(!pending)idle.restart();
    }
    Timer{id:idle;interval:5000;repeat:false;onTriggered:if(!root.pending)root.retire()}
    Timer{id:deadline;interval:20000;repeat:false;onTriggered:{root.retire();root.refused("TIMELAPSE FRAME READ TIMED OUT");}}
    Process{
        id:worker
        command:["/usr/bin/python3","-B",Quickshell.shellPath("scripts/soul/canvas_archive.py"),"--timelapse-stream"]
        stdinEnabled:true
        onStarted:{root.ready=true;root.send();}
        stdout:SplitParser{onRead:line=>root.response(line)}
        onExited:code=>{root.ready=false;if(root.pending){root.pending=null;deadline.stop();root.refused("TIMELAPSE FRAME READER EXITED");}}
    }
}
